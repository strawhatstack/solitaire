import SwiftUI

private enum AppScreen {
    case home
    case game
    case settings
    case statistics
}

struct ContentView: View {
    @StateObject private var model = GameViewModel()
    @State private var screen: AppScreen = .home
    @State private var settingsReturnScreen: AppScreen = .home
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            switch screen {
            case .home:
                HomeView(model: model, onPlay: { startNewGame() }, onContinue: { model.continueGame(); screen = .game },
                         onStatistics: { screen = .statistics }, onSettings: { showSettings(from: .home) })
            case .game:
                GameView(model: model, onHome: { model.setPaused(true); screen = .home },
                         onSettings: { showSettings(from: .game) })
            case .settings:
                SettingsView(model: model, onBack: { screen = settingsReturnScreen })
            case .statistics:
                StatisticsView(model: model, onBack: { screen = .home })
            }
        }
        .animation(.easeInOut(duration: 0.22), value: screen)
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { model.pauseForBackground() }
            if phase == .active { model.audio.resumeMusic() }
        }
    }

    private func startNewGame() {
        model.startNewGame(mode: model.preferences.drawMode)
        screen = .game
    }

    private func showSettings(from current: AppScreen) {
        settingsReturnScreen = current
        screen = .settings
    }
}

#Preview { ContentView() }
