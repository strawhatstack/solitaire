import Combine
import SwiftUI

struct GameView: View {
    @ObservedObject var model: GameViewModel
    var onHome: () -> Void
    var onSettings: () -> Void
    @Namespace private var cardMovementNamespace
    @State private var dealt = false
    @State private var showNewGameOptions = false
    @State private var showInvalidMove = false
    @State private var activeDrag: CardDragState?
    @State private var dropTargetFrames: [CardDestination: CGRect] = [:]
    @State private var suppressTapUntil = Date.distantPast

    var body: some View {
        GeometryReader { geometry in
            let horizontalPadding = min(48, max(20, geometry.size.width * 0.04))
            let contentWidth = geometry.size.width - horizontalPadding * 2
            let slotWidth = contentWidth / 7
            let cardWidth = min(144, min(slotWidth - 1, geometry.size.height * 0.18))
            let cardHeight = cardWidth * 1.4
            let hintSectionHeight: CGFloat = model.activeHint == nil ? 0 : 48
            let chromeHeight = 226 + cardHeight + hintSectionHeight
            let tableauHeight = max(cardHeight + 8, geometry.size.height - chromeHeight)
            let longestColumn = max(1, model.state.tableau.map(\.count).max() ?? 7)
            let faceUpOffset = min(cardWidth * 0.28, max(8, (tableauHeight - cardHeight) / CGFloat(max(1, longestColumn - 1))))
            let faceDownOffset = min(cardWidth * 0.17, max(6, faceUpOffset * 0.72))

            ZStack {
                FeltBackground(theme: model.preferences.theme)

                VStack(spacing: 0) {
                    topBar
                        .frame(height: 54)

                    statisticsBar
                        .frame(height: 62)
                        .padding(.top, 8)

                    pileRow(width: cardWidth, namespace: cardMovementNamespace)
                        .frame(height: cardHeight)
                        .padding(.top, 12)
                        .zIndex(isDraggingTopRow ? 40 : 0)

                    if let activeHint = model.activeHint {
                        HintBanner(message: activeHint.message, isSuggestion: activeHint.suggestion != nil)
                            .id(activeHint.id)
                            .frame(height: 42)
                            .padding(.top, 6)
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }

                    HStack(spacing: 0) {
                        ForEach(0..<7, id: \.self) { column in
                            TableauColumnView(
                                model: model,
                                column: column,
                                width: cardWidth,
                                slotWidth: slotWidth,
                                faceDownOffset: faceDownOffset,
                                faceUpOffset: faceUpOffset,
                                dealt: dealt,
                                movementNamespace: cardMovementNamespace,
                                hitAreaHeight: tableauHeight,
                                activeDrag: activeDrag,
                                onDragChanged: updateDrag,
                                onDragEnded: finishDrag,
                                tapAllowed: cardTapAllowed
                            )
                        }
                    }
                    .frame(width: contentWidth, height: tableauHeight, alignment: .top)
                    .zIndex(isDraggingTopRow ? 0 : (activeDrag == nil ? 0 : 40))

                    controlBar
                        .frame(height: 72)
                        .padding(.top, 8)
                }
                .frame(maxWidth: 1320)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.horizontal, horizontalPadding)
                .padding(.top, 5)
                .padding(.bottom, 5)

                if model.isPaused && model.hasActiveGame && !model.noPossibleMoves {
                    pauseCover
                        .transition(.opacity)
                        .zIndex(10)
                }
                if model.noPossibleMoves && !model.state.isWon {
                    NoMovesOverlay(
                        canUndo: model.canUndo,
                        onUndo: { model.undo() },
                        onNewGame: { showNewGameOptions = true },
                        onHome: onHome
                    )
                    .transition(.opacity.combined(with: .scale(scale: 0.93)))
                    .zIndex(15)
                }
                if model.state.isWon {
                    VictoryScreen(
                        score: model.state.score,
                        moves: model.state.moves,
                        elapsedSeconds: model.elapsedSeconds,
                        onPlayAgain: { model.startNewGame() },
                        onHome: onHome
                    )
                    .transition(.opacity.combined(with: .scale(scale: 0.92)))
                    .zIndex(20)
                }
                if showInvalidMove {
                    Text("That move doesn’t fit here.")
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 11)
                        .background(Color(red: 0.43, green: 0.12, blue: 0.12).opacity(0.94), in: Capsule())
                        .overlay(Capsule().stroke(.white.opacity(0.20), lineWidth: 1))
                        .shadow(color: .black.opacity(0.24), radius: 9, y: 3)
                        .padding(.top, 18)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .transition(.move(edge: .top).combined(with: .opacity))
                        .zIndex(30)
                }
            }
            .coordinateSpace(name: SolitaireBoardCoordinateSpace.name)
            .onPreferenceChange(CardDropTargetFramePreferenceKey.self) { dropTargetFrames = $0 }
            .animation(.spring(response: 0.42, dampingFraction: 0.84), value: model.isPaused)
            .animation(.spring(response: 0.48, dampingFraction: 0.80), value: model.state.isWon)
            .animation(.spring(response: 0.36, dampingFraction: 0.82), value: model.state)
            .animation(.easeInOut(duration: 0.22), value: model.isHintActive)
            .confirmationDialog("Start a new game?", isPresented: $showNewGameOptions, titleVisibility: .visible) {
                Button("New Draw 1 Game") { model.startNewGame(mode: .one) }
                Button("New Draw 3 Game") { model.startNewGame(mode: .three) }
                Button("Restart This Deal", role: .destructive) { model.restartGame() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("A new deal will replace the current game. Restarting keeps the same cards.")
            }
            .onAppear {
                withAnimation(.easeOut(duration: 0.35)) { dealt = true }
                model.audio.playMusic()
            }
            .onReceive(Timer.publish(every: 1, on: .main, in: .common).autoconnect()) { _ in
                model.persistClock()
            }
            .onChange(of: model.invalidMoveCount) { _, _ in
                withAnimation(.spring(response: 0.28, dampingFraction: 0.72)) { showInvalidMove = true }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.05) {
                    withAnimation(.easeOut(duration: 0.22)) { showInvalidMove = false }
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private var topBar: some View {
        HStack(spacing: 14) {
            Button {
                model.playButtonSound()
                onHome()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Color(red: 0.98, green: 0.97, blue: 0.87))
                    .frame(width: 46, height: 46)
                    .background(.white.opacity(0.12), in: Circle())
                    .overlay(Circle().stroke(.white.opacity(0.24), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Back to home")

            Spacer(minLength: 8)
            VStack(spacing: 2) {
                Text("Classic Solitaire")
                    .font(.system(size: 23, weight: .medium, design: .serif))
                    .tracking(0.9)
                    .foregroundStyle(Color(red: 1.0, green: 0.91, blue: 0.66))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text("KLONDIKE TABLE")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .tracking(1.7)
                    .foregroundStyle(.white.opacity(0.78))
            }
            Spacer(minLength: 8)

            Button {
                model.playButtonSound()
                onSettings()
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 19, weight: .medium))
                    .foregroundStyle(Color(red: 0.98, green: 0.97, blue: 0.87))
                    .frame(width: 46, height: 46)
                    .background(.white.opacity(0.12), in: Circle())
                    .overlay(Circle().stroke(.white.opacity(0.24), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Settings")
        }
        .frame(maxWidth: 1100)
    }

    private var statisticsBar: some View {
        HStack(spacing: 0) {
            GameStat(label: "SCORE", value: "\(model.state.score)", symbol: "star.fill")
            statSeparator
            TimelineView(.periodic(from: .now, by: 1)) { _ in
                GameStat(label: "TIME", value: timeString(model.elapsedSeconds), symbol: "clock")
            }
            statSeparator
            GameStat(label: "MOVES", value: "\(model.state.moves)", symbol: "arrow.left.arrow.right")
            statSeparator
            GameStat(label: "MODE", value: model.state.drawMode.title, symbol: "rectangle.stack")
        }
        .padding(.horizontal, 8)
        .background(.black.opacity(0.12), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(.white.opacity(0.22), lineWidth: 1))
        .shadow(color: .black.opacity(0.10), radius: 10, y: 4)
        .frame(maxWidth: 1100)
    }

    private var statSeparator: some View {
        Rectangle().fill(.white.opacity(0.22)).frame(width: 1, height: 34)
    }

    @ViewBuilder
    private func pileRow(width: CGFloat, namespace: Namespace.ID) -> some View {
        let foundations = HStack(spacing: max(8, width * 0.10)) {
            ForEach(CardSuit.allCases) { suit in
                FoundationPileView(model: model, suit: suit, width: width, movementNamespace: namespace,
                                   activeDrag: activeDrag, onDragChanged: updateDrag, onDragEnded: finishDrag,
                                   tapAllowed: cardTapAllowed)
            }
        }
        let drawPiles = HStack(alignment: .top, spacing: max(10, width * 0.14)) {
            WastePileView(model: model, width: width, movementNamespace: namespace,
                          activeDrag: activeDrag, onDragChanged: updateDrag, onDragEnded: finishDrag,
                          tapAllowed: cardTapAllowed)
            StockPileView(model: model, width: width)
        }
        HStack(alignment: .top, spacing: 0) {
            if model.preferences.leftHanded {
                Spacer(minLength: 8)
                drawPiles
                Spacer(minLength: width * 0.20)
                foundations
            } else {
                foundations
                Spacer(minLength: width * 0.20)
                drawPiles
                Spacer(minLength: 8)
            }
        }
        .frame(maxWidth: 1100)
    }

    private var isDraggingTopRow: Bool {
        guard let activeDrag else { return false }
        if case .tableau = activeDrag.source { return false }
        return true
    }

    private func updateDrag(source: CardLocation, translation: CGSize, location: CGPoint) {
        guard model.hasActiveGame, !model.isPaused else { return }

        if activeDrag == nil {
            suppressTapUntil = Date().addingTimeInterval(0.45)
            model.prepareForDirectDrag()
            activeDrag = CardDragState(source: source,
                                       legalDestinations: Set(model.legalDestinations(for: source)),
                                       translation: translation,
                                       location: location,
                                       hoveredDestination: nil)
        }
        guard var drag = activeDrag, drag.source == source else { return }
        drag.translation = translation
        drag.location = location
        drag.hoveredDestination = dropTargetFrames.first(where: { $0.value.contains(location) })?.key
        activeDrag = drag
    }

    private func finishDrag(source: CardLocation, location: CGPoint) {
        guard activeDrag?.source == source else { return }
        suppressTapUntil = Date().addingTimeInterval(0.45)
        let destination = dropTargetFrames.first(where: { $0.value.contains(location) })?.key
        withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
            activeDrag = nil
            guard let destination else { return }
            _ = model.drop(source.encoded, to: destination)
        }
    }

    private func cardTapAllowed() -> Bool {
        Date() >= suppressTapUntil
    }

    private var controlBar: some View {
        HStack(spacing: 12) {
            AppIconButton(symbol: "arrow.uturn.backward", title: "Undo", enabled: model.canUndo) { model.undo() }
            AppIconButton(symbol: model.isHintActive ? "lightbulb.fill" : "lightbulb",
                          title: model.isHintActive ? "Hide hint" : "Hint",
                          enabled: model.hasActiveGame,
                          tint: Color(red: 1.0, green: 0.88, blue: 0.42)) { model.showHint() }
            AppIconButton(symbol: "sparkles", title: "Auto-complete", enabled: model.canAutoComplete) { model.autoComplete() }
            AppIconButton(symbol: model.isPaused ? "play.fill" : "pause.fill", title: model.isPaused ? "Resume" : "Pause") {
                model.setPaused(!model.isPaused)
            }
            AppIconButton(symbol: "plus", title: "New game") { showNewGameOptions = true }
        }
        .frame(maxWidth: 760)
        .frame(maxWidth: .infinity)
    }

    private var pauseCover: some View {
        ZStack {
            Color.black.opacity(0.44).ignoresSafeArea()
            VStack(spacing: 14) {
                Image(systemName: "pause.circle.fill")
                    .font(.system(size: 44, weight: .light))
                    .foregroundStyle(Color(red: 0.98, green: 0.83, blue: 0.44))
                Text("Paused")
                    .font(.system(size: 30, weight: .medium, design: .serif))
                    .foregroundStyle(.white)
                Text("Take your time. Your deal is saved.")
                    .font(.system(size: 15, weight: .regular, design: .rounded))
                    .foregroundStyle(.white.opacity(0.80))
                GoldCapsuleButton(title: "Resume game", symbol: "play.fill", prominent: true) {
                    model.setPaused(false)
                }
                .frame(maxWidth: 270)
            }
            .padding(32)
            .frame(maxWidth: 400)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 26).stroke(.white.opacity(0.20), lineWidth: 1))
            .shadow(color: .black.opacity(0.35), radius: 26, y: 12)
        }
    }

    private func timeString(_ seconds: Int) -> String {
        String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }
}

private struct GameStat: View {
    let label: String
    let value: String
    let symbol: String

    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 5) {
                Image(systemName: symbol).font(.system(size: 11, weight: .semibold))
                Text(label).font(.system(size: 11, weight: .bold, design: .rounded)).tracking(1.0)
            }
            .foregroundStyle(.white.opacity(0.78))
            Text(value)
                .font(.system(size: 19, weight: .semibold, design: .rounded).monospacedDigit())
                .foregroundStyle(Color(red: 1.0, green: 0.98, blue: 0.90))
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .frame(maxWidth: .infinity)
        .contentTransition(.numericText())
    }
}

private struct HintBanner: View {
    let message: String
    let isSuggestion: Bool
    @State private var glow = false

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: isSuggestion ? "sparkle" : "info.circle")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(isSuggestion ? Color(red: 1.0, green: 0.86, blue: 0.39) : .white.opacity(0.70))
            Text(message)
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.96))
                .lineLimit(2)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: 680, maxHeight: .infinity)
        .background(.black.opacity(isSuggestion ? 0.26 : 0.19), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .stroke(isSuggestion ? Color.yellow.opacity(glow ? 0.43 : 0.22) : .white.opacity(0.16), lineWidth: 1)
        }
        .shadow(color: isSuggestion && glow ? .yellow.opacity(0.10) : .clear, radius: 10)
        .onAppear {
            guard isSuggestion else { return }
            withAnimation(.easeOut(duration: 0.42)) { glow = true }
        }
    }
}

private struct NoMovesOverlay: View {
    let canUndo: Bool
    var onUndo: () -> Void
    var onNewGame: () -> Void
    var onHome: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.48).ignoresSafeArea()
            VStack(spacing: 14) {
                Image(systemName: "arrow.uturn.backward.circle")
                    .font(.system(size: 38, weight: .light))
                    .foregroundStyle(Color(red: 0.98, green: 0.83, blue: 0.44))
                Text("No more moves")
                    .font(.system(size: 29, weight: .medium, design: .serif))
                    .foregroundStyle(.white)
                Text("You’ve reached the end of this deal. Undo a move or start fresh.")
                    .font(.system(size: 15, weight: .regular, design: .rounded))
                    .foregroundStyle(.white.opacity(0.80))
                    .multilineTextAlignment(.center)
                if canUndo {
                    GoldCapsuleButton(title: "Undo last move", symbol: "arrow.uturn.backward", prominent: true, action: onUndo)
                        .frame(maxWidth: 280)
                }
                HStack(spacing: 12) {
                    GoldCapsuleButton(title: "New game", symbol: "plus", action: onNewGame)
                    GoldCapsuleButton(title: "Home", symbol: "house", action: onHome)
                }
            }
            .padding(28)
            .frame(maxWidth: 420)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 26).stroke(.white.opacity(0.20), lineWidth: 1))
            .shadow(color: .black.opacity(0.34), radius: 26, y: 13)
        }
    }
}
