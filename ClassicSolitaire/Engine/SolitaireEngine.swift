import Foundation

enum DrawEvent {
    case dealt(Int)
    case recycled
    case unavailable
}

struct SolitaireEngine {
    private(set) var state: GameState
    private(set) var initialState: GameState
    private(set) var undoHistory: [GameState] = []

    init(mode: DrawMode = .one) {
        let game = GameState.deal(mode: mode)
        state = game
        initialState = game
    }

    init(session: GameSession) {
        state = session.state
        initialState = session.initialState
        undoHistory = session.undoHistory
    }

    var canUndo: Bool { !undoHistory.isEmpty }

    mutating func newGame(mode: DrawMode) {
        let game = GameState.deal(mode: mode)
        state = game
        initialState = game
        undoHistory.removeAll(keepingCapacity: true)
    }

    mutating func restart() {
        state = initialState
        undoHistory.removeAll(keepingCapacity: true)
    }

    mutating func setElapsedSeconds(_ seconds: Int) {
        state.elapsedSeconds = max(0, seconds)
    }

    mutating func undo() -> Bool {
        guard let previous = undoHistory.popLast() else { return false }
        state = previous
        return true
    }

    mutating func draw() -> DrawEvent {
        if state.stock.isEmpty {
            guard !state.waste.isEmpty else { return .unavailable }
            undoHistory.append(state)
            state.stock = state.waste.reversed()
            state.waste.removeAll(keepingCapacity: true)
            state.moves += 1
            return .recycled
        }

        undoHistory.append(state)
        let count = min(state.drawMode.rawValue, state.stock.count)
        for _ in 0..<count {
            var card = state.stock.removeLast()
            card.isFaceUp = true
            state.waste.append(card)
        }
        state.moves += 1
        return .dealt(count)
    }

    func card(at location: CardLocation) -> PlayingCard? {
        switch location {
        case .waste:
            return state.waste.last
        case let .tableau(column, index):
            guard state.tableau.indices.contains(column), state.tableau[column].indices.contains(index) else { return nil }
            return state.tableau[column][index]
        case let .foundation(suit):
            guard let pile = state.foundations[safe: foundationIndex(for: suit)] else { return nil }
            return pile.last
        }
    }

    func canMove(_ source: CardLocation, to destination: CardDestination) -> Bool {
        guard let moving = cardsToMove(from: source), let first = moving.first else { return false }
        switch destination {
        case let .foundation(suit):
            guard moving.count == 1, first.suit == suit else { return false }
            let pile = state.foundations[foundationIndex(for: suit)]
            return pile.isEmpty ? first.rank == 1 : pile.last!.rank + 1 == first.rank
        case let .tableau(column):
            guard state.tableau.indices.contains(column) else { return false }
            if case let .tableau(sourceColumn, _) = source, sourceColumn == column { return false }
            guard let target = state.tableau[column].last else { return first.rank == 13 }
            return target.isFaceUp && target.rank == first.rank + 1 && target.suit.isRed != first.suit.isRed
        }
    }

    @discardableResult
    mutating func move(_ source: CardLocation, to destination: CardDestination) -> Bool {
        guard canMove(source, to: destination), let moving = cardsToMove(from: source) else { return false }
        undoHistory.append(state)

        switch source {
        case .waste:
            _ = state.waste.popLast()
        case let .foundation(suit):
            _ = state.foundations[foundationIndex(for: suit)].popLast()
        case let .tableau(column, index):
            state.tableau[column].removeSubrange(index..<state.tableau[column].count)
            if var exposed = state.tableau[column].popLast() {
                if !exposed.isFaceUp {
                    exposed.isFaceUp = true
                    state.score += 5
                }
                state.tableau[column].append(exposed)
            }
        }

        switch destination {
        case let .foundation(suit):
            state.foundations[foundationIndex(for: suit)].append(contentsOf: moving)
            if case .foundation = source {
                state.score += 0
            } else {
                state.score += 10
            }
        case let .tableau(column):
            state.tableau[column].append(contentsOf: moving)
            if case .foundation = source { state.score = max(0, state.score - 15) }
            else { state.score += 5 }
        }
        state.moves += 1
        return true
    }

    func legalDestinations(from source: CardLocation) -> [CardDestination] {
        var result: [CardDestination] = []
        for suit in CardSuit.allCases {
            let destination = CardDestination.foundation(suit)
            if canMove(source, to: destination) { result.append(destination) }
        }
        for column in 0..<state.tableau.count {
            let destination = CardDestination.tableau(column)
            if canMove(source, to: destination) { result.append(destination) }
        }
        return result
    }

    func bestHint() -> SolitaireHint? {
        let sources = availableSources()
        var choices: [(Int, SolitaireHint)] = []
        for source in sources {
            for destination in legalDestinations(from: source) {
                let revealsCard: Bool
                if case let .tableau(column, index) = source {
                    revealsCard = index > 0 && index == state.tableau[column].count - 1 && !state.tableau[column][index - 1].isFaceUp
                } else {
                    revealsCard = false
                }
                let isFoundation: Bool
                if case .foundation = destination { isFoundation = true } else { isFoundation = false }
                let priority = revealsCard ? 0 : (isFoundation ? 1 : 2)
                let message: String
                if revealsCard { message = "Move this card to reveal the hidden card beneath it." }
                else if isFoundation { message = "Build your foundations one suit at a time." }
                else { message = "Build a descending sequence with alternating colours." }
                choices.append((priority, SolitaireHint(source: source, destination: destination, message: message)))
            }
        }
        return choices.sorted { $0.0 < $1.0 }.first?.1
    }

    var noPossibleMoves: Bool {
        state.stock.isEmpty && state.waste.isEmpty && bestHint() == nil && !state.isWon
    }

    var canAutoComplete: Bool {
        guard state.faceDownCount == 0, state.stock.isEmpty else { return false }
        var simulation = self
        var steps = 0
        while !simulation.state.isWon && steps < 52 {
            let sources = simulation.availableSources().filter {
                if case .foundation = $0 { return false }
                return true
            }
            var didMove = false
            for source in sources {
                if let destination = CardSuit.allCases.map({ CardDestination.foundation($0) })
                    .first(where: { simulation.canMove(source, to: $0) }) {
                    didMove = simulation.move(source, to: destination)
                    if didMove { break }
                }
            }
            guard didMove else { return false }
            steps += 1
        }
        return simulation.state.isWon
    }

    mutating func autoComplete() -> Bool {
        guard canAutoComplete else { return false }
        var movedAny = false
        while !state.isWon {
            let sources = availableSources().filter {
                if case .foundation = $0 { return false }
                return true
            }
            var moved = false
            for source in sources {
                if let destination = CardSuit.allCases.map({ CardDestination.foundation($0) })
                    .first(where: { canMove(source, to: $0) }) {
                    moved = move(source, to: destination)
                    if moved { break }
                }
            }
            if !moved { return movedAny }
            movedAny = true
        }
        return movedAny
    }

    func session(elapsedSeconds: Int? = nil) -> GameSession {
        var savedState = state
        if let elapsedSeconds { savedState.elapsedSeconds = elapsedSeconds }
        return GameSession(state: savedState, initialState: initialState, undoHistory: undoHistory)
    }

    private func cardsToMove(from source: CardLocation) -> [PlayingCard]? {
        switch source {
        case .waste:
            guard let card = state.waste.last else { return nil }
            return [card]
        case let .foundation(suit):
            guard let card = state.foundations[safe: foundationIndex(for: suit)]?.last else { return nil }
            return [card]
        case let .tableau(column, index):
            guard state.tableau.indices.contains(column), state.tableau[column].indices.contains(index) else { return nil }
            let cards = Array(state.tableau[column][index...])
            guard cards.allSatisfy(\.isFaceUp), Self.isValidRun(cards) else { return nil }
            return cards
        }
    }

    private func availableSources() -> [CardLocation] {
        var result: [CardLocation] = []
        if !state.waste.isEmpty { result.append(.waste) }
        for (column, pile) in state.tableau.enumerated() {
            for index in pile.indices where pile[index].isFaceUp {
                result.append(.tableau(column: column, index: index))
            }
        }
        for suit in CardSuit.allCases where !state.foundations[foundationIndex(for: suit)].isEmpty {
            result.append(.foundation(suit: suit))
        }
        return result
    }

    private func foundationIndex(for suit: CardSuit) -> Int {
        CardSuit.allCases.firstIndex(of: suit) ?? 0
    }

    private static func isValidRun(_ cards: [PlayingCard]) -> Bool {
        guard !cards.isEmpty else { return false }
        for index in 1..<cards.count {
            let previous = cards[index - 1]
            let current = cards[index]
            if previous.rank != current.rank + 1 || previous.suit.isRed == current.suit.isRed { return false }
        }
        return true
    }
}

private extension Collection {
    subscript(safe index: Index) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
