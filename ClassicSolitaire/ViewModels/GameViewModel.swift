import Combine
import SwiftUI
import UIKit

struct ActiveSolitaireHint {
    let id: UUID
    let suggestion: SolitaireHint?
    let message: String
}

@MainActor
final class GameViewModel: ObservableObject {
    @Published private(set) var state: GameState
    @Published private(set) var hasActiveGame: Bool
    @Published private(set) var isPaused = true
    @Published private(set) var preferences: SolitairePreferences
    @Published private(set) var statistics: SolitaireStatistics
    @Published var selectedLocation: CardLocation?
    @Published private(set) var activeHint: ActiveSolitaireHint?
    @Published private(set) var invalidMoveCount = 0
    @Published private(set) var winRecorded = false
    @Published private(set) var lossRecorded = false

    let audio: AudioManager
    private let store: LocalStore
    private var engine: SolitaireEngine
    private var runStartedAt: Date?
    private var pausedElapsed: Int
    private var hintDismissTask: Task<Void, Never>?

    var currentHint: SolitaireHint? { activeHint?.suggestion }
    var isHintActive: Bool { activeHint != nil }

    var elapsedSeconds: Int {
        guard !isPaused, let runStartedAt else { return pausedElapsed }
        return pausedElapsed + max(0, Int(Date().timeIntervalSince(runStartedAt)))
    }

    var canUndo: Bool { engine.canUndo }
    var canAutoComplete: Bool { engine.canAutoComplete }
    var noPossibleMoves: Bool { engine.noPossibleMoves }

    init() {
        let store = LocalStore()
        let saved = store.load()
        let engine = saved.activeSession.map(SolitaireEngine.init(session:)) ?? SolitaireEngine(mode: saved.preferences.drawMode)
        self.store = store
        self.engine = engine
        self.audio = AudioManager()
        self.preferences = saved.preferences
        self.statistics = saved.statistics
        self.state = engine.state
        self.hasActiveGame = saved.activeSession != nil
        self.pausedElapsed = saved.activeSession?.state.elapsedSeconds ?? 0
        if saved.activeSession != nil { self.isPaused = true }
        audio.apply(musicEnabled: saved.preferences.musicEnabled, musicVolume: saved.preferences.musicVolume,
                    soundsEnabled: saved.preferences.soundsEnabled, soundVolume: saved.preferences.soundVolume)
    }

    func startNewGame(mode: DrawMode? = nil) {
        let chosenMode = mode ?? preferences.drawMode
        preferences.drawMode = chosenMode
        engine.newGame(mode: chosenMode)
        state = engine.state
        hasActiveGame = true
        isPaused = false
        pausedElapsed = 0
        runStartedAt = Date()
        selectedLocation = nil
        dismissHint()
        winRecorded = false
        lossRecorded = false
        statistics.gamesPlayed += 1
        save()
        audio.play(.deal)
        audio.playMusic()
    }

    func continueGame() {
        guard hasActiveGame else { return }
        isPaused = false
        runStartedAt = Date()
        audio.playMusic()
        save()
    }

    func setPaused(_ paused: Bool) {
        guard hasActiveGame, isPaused != paused else { return }
        if paused {
            dismissHint()
            pausedElapsed = elapsedSeconds
            runStartedAt = nil
            isPaused = true
            audio.pauseMusic()
        } else {
            runStartedAt = Date()
            isPaused = false
            audio.resumeMusic()
        }
        audio.play(.button)
        save()
    }

    func pauseForBackground() {
        guard hasActiveGame, !isPaused else { return }
        dismissHint()
        pausedElapsed = elapsedSeconds
        runStartedAt = nil
        isPaused = true
        save()
    }

    func persistClock() {
        guard hasActiveGame, !isPaused else { return }
        save()
    }

    func restartGame() {
        guard hasActiveGame else { return }
        engine.restart()
        state = engine.state
        pausedElapsed = 0
        runStartedAt = Date()
        isPaused = false
        selectedLocation = nil
        dismissHint()
        winRecorded = false
        lossRecorded = false
        save()
        audio.play(.deal)
    }

    func drawFromStock() {
        guard hasActiveGame, !isPaused else { return }
        engine.setElapsedSeconds(elapsedSeconds)
        switch engine.draw() {
        case .dealt: audio.play(.draw)
        case .recycled: audio.play(.move)
        case .unavailable: invalidMove()
        }
        selectedLocation = nil
        dismissHint()
        syncAndSave()
    }

    func tapCard(_ location: CardLocation, destination: CardDestination) {
        guard preferences.tapToMove, hasActiveGame, !isPaused, let card = engine.card(at: location), card.isFaceUp else { return }
        if selectedLocation == location {
            selectedLocation = nil
            dismissHint()
            return
        }
        if let selectedLocation {
            let faceDownBefore = state.faceDownCount
            engine.setElapsedSeconds(elapsedSeconds)
            guard engine.move(selectedLocation, to: destination) else {
                if location == .waste || isTableau(location) || isFoundation(location) { self.selectedLocation = location }
                else { invalidMove() }
                return
            }
            self.selectedLocation = nil
            dismissHint()
            playMoveSound(destination: destination, faceDownBefore: faceDownBefore)
            syncAndSave()
            return
        }
        if location == .waste || isTableau(location) || isFoundation(location) {
            dismissHint()
            selectedLocation = location
            haptic(.light)
        } else {
            invalidMove()
        }
    }

    func tapSource(_ location: CardLocation) {
        guard preferences.tapToMove, hasActiveGame, !isPaused, let card = engine.card(at: location), card.isFaceUp else { return }
        if selectedLocation == location {
            selectedLocation = nil
            dismissHint()
        } else {
            dismissHint()
            selectedLocation = location
            haptic(.light)
        }
    }

    func prepareForDirectDrag() {
        selectedLocation = nil
    }

    func tapEmpty(_ destination: CardDestination) {
        guard preferences.tapToMove, hasActiveGame, !isPaused else { return }
        guard let selectedLocation else { return }
        engine.setElapsedSeconds(elapsedSeconds)
        let faceDownBefore = state.faceDownCount
        if engine.move(selectedLocation, to: destination) {
            self.selectedLocation = nil
            dismissHint()
            playMoveSound(destination: destination, faceDownBefore: faceDownBefore)
            syncAndSave()
        } else {
            invalidMove()
        }
    }

    func drop(_ encodedLocation: String, to destination: CardDestination) -> Bool {
        let faceDownBefore = state.faceDownCount
        engine.setElapsedSeconds(elapsedSeconds)
        guard hasActiveGame, !isPaused, let source = CardLocation(encoded: encodedLocation), engine.move(source, to: destination) else {
            invalidMove()
            return false
        }
        selectedLocation = nil
        dismissHint()
        playMoveSound(destination: destination, faceDownBefore: faceDownBefore)
        syncAndSave()
        return true
    }

    func quickMove(_ source: CardLocation) {
        guard preferences.autoMove, hasActiveGame, !isPaused else { return }
        for suit in CardSuit.allCases {
            let destination = CardDestination.foundation(suit)
            engine.setElapsedSeconds(elapsedSeconds)
            if engine.move(source, to: destination) {
                selectedLocation = nil
                dismissHint()
                audio.play(.foundation)
                syncAndSave()
                return
            }
        }
        invalidMove()
    }

    func undo() {
        let wasDeadlocked = engine.noPossibleMoves
        guard hasActiveGame, (!isPaused || wasDeadlocked), engine.undo() else { return }
        pausedElapsed = engine.state.elapsedSeconds
        isPaused = false
        runStartedAt = Date()
        selectedLocation = nil
        dismissHint()
        audio.play(.move)
        haptic(.light)
        syncAndSave()
    }

    func showHint() {
        guard hasActiveGame, (!isPaused || noPossibleMoves) else { return }
        if activeHint != nil {
            dismissHint()
            return
        }

        let suggestion = engine.bestHint()
        let message = suggestion?.message ?? (state.stock.isEmpty && !state.waste.isEmpty
            ? "Recycle the waste pile to look through the deck again."
            : "No playable moves are available.")
        let requestID = UUID()
        activeHint = ActiveSolitaireHint(id: requestID, suggestion: suggestion, message: message)
        if suggestion != nil { haptic(.light) }

        hintDismissTask?.cancel()
        hintDismissTask = Task { [weak self] in
            do {
                try await Task.sleep(nanoseconds: 3_500_000_000)
            } catch {
                return
            }
            guard let self, self.activeHint?.id == requestID else { return }
            self.activeHint = nil
            self.hintDismissTask = nil
        }
    }

    func autoComplete() {
        guard hasActiveGame, !isPaused, engine.canAutoComplete else { return }
        engine.setElapsedSeconds(elapsedSeconds)
        guard engine.autoComplete() else { return }
        state = engine.state
        selectedLocation = nil
        dismissHint()
        audio.play(.foundation)
        syncAndSave()
    }

    private func dismissHint() {
        hintDismissTask?.cancel()
        hintDismissTask = nil
        activeHint = nil
    }

    func updatePreferences(_ value: SolitairePreferences) {
        preferences = value
        audio.apply(musicEnabled: value.musicEnabled, musicVolume: value.musicVolume,
                    soundsEnabled: value.soundsEnabled, soundVolume: value.soundVolume)
        save()
    }

    func updateDrawMode(_ mode: DrawMode) {
        var value = preferences
        value.drawMode = mode
        updatePreferences(value)
    }

    func legalDestinations(for source: CardLocation) -> [CardDestination] {
        engine.legalDestinations(from: source)
    }

    func playButtonSound() { audio.play(.button) }

    private func syncAndSave() {
        state = engine.state
        if engine.noPossibleMoves && !lossRecorded {
            lossRecorded = true
            statistics.currentStreak = 0
            pausedElapsed = elapsedSeconds
            runStartedAt = nil
            isPaused = true
        } else if !engine.noPossibleMoves {
            lossRecorded = false
        }
        if state.isWon { recordWin() }
        save()
    }

    private func playMoveSound(destination: CardDestination, faceDownBefore: Int) {
        if case .foundation = destination { audio.play(.foundation) }
        else if engine.state.faceDownCount < faceDownBefore { audio.play(.flip) }
        else { audio.play(.move) }
    }

    private func recordWin() {
        guard !winRecorded else { return }
        dismissHint()
        winRecorded = true
        statistics.gamesWon += 1
        statistics.totalWinningMoves += state.moves
        statistics.highestScore = max(statistics.highestScore, state.score)
        if statistics.bestTime == nil || elapsedSeconds < statistics.bestTime! { statistics.bestTime = elapsedSeconds }
        statistics.currentStreak += 1
        statistics.longestStreak = max(statistics.longestStreak, statistics.currentStreak)
        pausedElapsed = elapsedSeconds
        runStartedAt = nil
        isPaused = true
        hasActiveGame = false
        audio.play(.victory)
    }

    private func invalidMove() {
        invalidMoveCount += 1
        haptic(.rigid)
    }

    private func haptic(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        guard preferences.haptics else { return }
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }

    private func save() {
        var data = StoredAppData(preferences: preferences, statistics: statistics, activeSession: nil)
        if hasActiveGame && !state.isWon { data.activeSession = engine.session(elapsedSeconds: elapsedSeconds) }
        store.save(data)
    }

    private func isTableau(_ location: CardLocation) -> Bool {
        if case .tableau = location { return true }
        return false
    }

    private func isFoundation(_ location: CardLocation) -> Bool {
        if case .foundation = location { return true }
        return false
    }
}
