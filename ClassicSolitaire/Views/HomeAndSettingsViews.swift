import SwiftUI

struct HomeView: View {
    @ObservedObject var model: GameViewModel
    var onPlay: () -> Void
    var onContinue: () -> Void
    var onStatistics: () -> Void
    var onSettings: () -> Void
    @State private var heroAppeared = false

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                FeltBackground(theme: model.preferences.theme)
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 18) {
                        header
                        heroCards(width: min(geometry.size.width * 0.19, 118))
                            .frame(height: min(geometry.size.height * 0.23, 220))
                        VStack(spacing: 6) {
                            Text("Classic Solitaire")
                                .font(.system(size: geometry.size.width > 900 ? 52 : 43, weight: .medium, design: .serif))
                                .foregroundStyle(Color(red: 0.98, green: 0.91, blue: 0.70))
                                .shadow(color: .black.opacity(0.28), radius: 8, y: 3)
                            Text("A little space to slow down.")
                                .font(.system(size: 16, weight: .regular, design: .rounded))
                                .foregroundStyle(.white.opacity(0.78))
                        }
                        modePicker
                        VStack(spacing: 11) {
                            GoldCapsuleButton(title: "Play", symbol: "suit.spade.fill", prominent: true, action: onPlay)
                                .frame(maxWidth: 340)
                            if model.hasActiveGame {
                                GoldCapsuleButton(title: "Continue game", symbol: "arrow.right", action: onContinue)
                                    .frame(maxWidth: 340)
                            }
                        }
                        .padding(.top, 1)
                        bottomLinks
                        if model.statistics.gamesPlayed > 0 {
                            Text("\(model.statistics.gamesWon) wins  ·  \(model.statistics.winRate)% win rate  ·  Best \(timeString(model.statistics.bestTime ?? 0))")
                                .font(.system(size: 12, weight: .medium, design: .rounded))
                                .foregroundStyle(.white.opacity(0.57))
                                .padding(.top, 2)
                        }
                    }
                    .frame(maxWidth: 680)
                    .padding(.horizontal, 30)
                    .padding(.top, geometry.size.height > 850 ? 30 : 14)
                    .padding(.bottom, 26)
                    .frame(maxWidth: .infinity)
                }
            }
            .onAppear {
                withAnimation(.spring(response: 0.7, dampingFraction: 0.72).delay(0.12)) { heroAppeared = true }
                model.audio.playMusic()
            }
        }
        .preferredColorScheme(.dark)
    }

    private var header: some View {
        HStack {
            HStack(spacing: 9) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color(red: 0.90, green: 0.78, blue: 0.48))
                    Text("A♥").font(.system(size: 17, weight: .bold, design: .serif)).foregroundStyle(Color(red: 0.30, green: 0.12, blue: 0.10))
                }
                .frame(width: 36, height: 39)
                Text("THE CARD TABLE")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .tracking(2)
                    .foregroundStyle(.white.opacity(0.68))
            }
            Spacer()
            headerButton("chart.bar.xaxis", action: onStatistics)
            headerButton("gearshape", action: onSettings)
        }
    }

    private func headerButton(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button {
            model.playButtonSound()
            action()
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(.white.opacity(0.9))
                .frame(width: 42, height: 42)
                .background(.black.opacity(0.17), in: Circle())
                .overlay(Circle().stroke(.white.opacity(0.12), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private func heroCards(width: CGFloat) -> some View {
        let cards = [
            PlayingCard(suit: .clubs, rank: 12, isFaceUp: true),
            PlayingCard(suit: .diamonds, rank: 10, isFaceUp: true),
            PlayingCard(suit: .hearts, rank: 1, isFaceUp: true),
            PlayingCard(suit: .spades, rank: 13, isFaceUp: true),
            PlayingCard(suit: .hearts, rank: 11, isFaceUp: true)
        ]
        return ZStack {
            Ellipse().fill(Color(red: 0.92, green: 0.76, blue: 0.40).opacity(0.12)).frame(width: width * 4.6, height: width * 1.9).blur(radius: 18).offset(y: width * 0.58)
            ForEach(Array(cards.enumerated()), id: \.element.id) { item in
                let offset = item.offset - 2
                PlayingCardView(card: item.element, width: width, backStyle: model.preferences.cardBack)
                    .rotationEffect(.degrees(Double(offset) * 11))
                    .offset(x: CGFloat(offset) * width * 0.62, y: abs(CGFloat(offset)) * width * 0.10)
                    .scaleEffect(heroAppeared ? 1 : 0.85)
                    .offset(y: heroAppeared ? 0 : 28)
                    .shadow(color: .black.opacity(0.34), radius: 12, y: 9)
                    .zIndex(Double(4 - abs(offset)))
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityHidden(true)
    }

    private var modePicker: some View {
        VStack(spacing: 8) {
            Text("CHOOSE YOUR DEAL")
                .font(.system(size: 9, weight: .bold, design: .rounded)).tracking(1.7)
                .foregroundStyle(.white.opacity(0.58))
            HStack(spacing: 8) {
                ForEach(DrawMode.allCases) { mode in
                    Button {
                        model.updateDrawMode(mode)
                        model.playButtonSound()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: mode == .one ? "rectangle.portrait" : "rectangle.stack")
                                .font(.system(size: 14, weight: .semibold))
                            Text(mode == .one ? "Draw one" : "Draw three")
                                .font(.system(size: 14, weight: .semibold, design: .rounded))
                        }
                        .foregroundStyle(model.preferences.drawMode == mode ? Color(red: 0.14, green: 0.21, blue: 0.15) : .white.opacity(0.78))
                        .frame(maxWidth: .infinity).padding(.vertical, 12)
                        .background(model.preferences.drawMode == mode ? Color(red: 0.89, green: 0.78, blue: 0.50) : .white.opacity(0.08), in: Capsule())
                        .overlay(Capsule().stroke(.white.opacity(model.preferences.drawMode == mode ? 0.5 : 0.12), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(maxWidth: 420)
        }
    }

    private var bottomLinks: some View {
        HStack(spacing: 0) {
            linkButton("chart.bar", title: "Statistics", action: onStatistics)
            Rectangle().fill(.white.opacity(0.17)).frame(width: 1, height: 18)
            linkButton("slider.horizontal.3", title: "Settings", action: onSettings)
        }
        .frame(maxWidth: 460)
        .padding(.top, 4)
    }

    private func linkButton(_ symbol: String, title: String, action: @escaping () -> Void) -> some View {
        Button {
            model.playButtonSound()
            action()
        } label: {
            Label(title, systemImage: symbol)
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.73))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
        }
        .buttonStyle(.plain)
    }

    private func timeString(_ seconds: Int) -> String {
        String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }
}

struct StatisticsView: View {
    @ObservedObject var model: GameViewModel
    var onBack: () -> Void

    var body: some View {
        ZStack {
            FeltBackground(theme: model.preferences.theme)
            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
                    PageHeader(title: "Your statistics", subtitle: "Every game is a fresh start.", onBack: onBack)
                    HStack(spacing: 16) {
                        StatFeatureCard(value: "\(model.statistics.winRate)%", label: "WIN RATE", symbol: "chart.pie.fill")
                        StatFeatureCard(value: "\(model.statistics.gamesWon)", label: "GAMES WON", symbol: "trophy.fill")
                    }
                    VStack(spacing: 0) {
                        StatLine(title: "Games played", value: "\(model.statistics.gamesPlayed)", symbol: "rectangle.stack")
                        StatLine(title: "Best completion time", value: model.statistics.bestTime.map(timeString) ?? "—", symbol: "clock")
                        StatLine(title: "Highest score", value: "\(model.statistics.highestScore)", symbol: "star.fill")
                        StatLine(title: "Average moves on wins", value: "\(model.statistics.averageWinningMoves)", symbol: "arrow.left.arrow.right")
                        StatLine(title: "Current winning streak", value: "\(model.statistics.currentStreak)", symbol: "flame.fill")
                        StatLine(title: "Longest winning streak", value: "\(model.statistics.longestStreak)", symbol: "crown.fill", last: true)
                    }
                    .padding(.horizontal, 20).padding(.vertical, 3)
                    .background(.black.opacity(0.20), in: RoundedRectangle(cornerRadius: 21, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 21, style: .continuous).stroke(.white.opacity(0.10), lineWidth: 1))
                    Text("Your statistics are saved on this iPad.")
                        .font(.system(size: 12, weight: .medium, design: .rounded)).foregroundStyle(.white.opacity(0.50))
                }
                .frame(maxWidth: 660).padding(.horizontal, 24).padding(.top, 24).padding(.bottom, 40)
                .frame(maxWidth: .infinity)
            }
        }
        .preferredColorScheme(.dark)
    }

    private func timeString(_ seconds: Int) -> String { String(format: "%02d:%02d", seconds / 60, seconds % 60) }
}

struct SettingsView: View {
    @ObservedObject var model: GameViewModel
    var onBack: () -> Void

    var body: some View {
        ZStack {
            FeltBackground(theme: model.preferences.theme)
            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    PageHeader(title: "Settings", subtitle: "Make the table your own.", onBack: onBack)
                    settingsCard(title: "GAMEPLAY", symbol: "suit.spade.fill") {
                        VStack(spacing: 0) {
                            settingRow("Draw mode", subtitle: "Choose how many cards you turn over.") {
                                Picker("Draw mode", selection: binding(\.drawMode)) {
                                    ForEach(DrawMode.allCases) { mode in Text(mode.title).tag(mode) }
                                }
                                .pickerStyle(.segmented).frame(width: 180)
                            }
                            settingToggle("Left-handed layout", subtitle: "Move the stock to the other side.", keyPath: \.leftHanded)
                            settingToggle("Tap to move", subtitle: "Select a card, then tap its destination.", keyPath: \.tapToMove)
                            settingToggle("Auto-move to foundations", subtitle: "Double-tap a card to send it home.", keyPath: \.autoMove)
                            settingToggle("Haptic feedback", subtitle: "Light taps for card actions.", keyPath: \.haptics, last: true)
                        }
                    }
                    settingsCard(title: "AUDIO", symbol: "speaker.wave.2.fill") {
                        VStack(spacing: 11) {
                            settingToggle("Background music", subtitle: "A quiet original instrumental loop.", keyPath: \.musicEnabled)
                            volumeRow("Music volume", value: binding(\.musicVolume), symbol: "music.note")
                            GoldDivider().padding(.vertical, 4)
                            settingToggle("Sound effects", subtitle: "Soft card and button sounds.", keyPath: \.soundsEnabled)
                            volumeRow("Sound volume", value: binding(\.soundVolume), symbol: "waveform")
                        }
                    }
                    settingsCard(title: "APPEARANCE", symbol: "paintpalette.fill") {
                        VStack(spacing: 15) {
                            choiceRow(title: "Table background", selection: binding(\.theme)) {
                                ForEach(TableTheme.allCases) { theme in Text(theme.title).tag(theme) }
                            }
                            choiceRow(title: "Card back", selection: binding(\.cardBack)) {
                                ForEach(CardBackStyle.allCases) { style in Text(style.title).tag(style) }
                            }
                        }
                    }
                }
                .frame(maxWidth: 740).padding(.horizontal, 23).padding(.top, 22).padding(.bottom, 42)
                .frame(maxWidth: .infinity)
            }
        }
        .preferredColorScheme(.dark)
    }

    private func settingsCard<Content: View>(title: String, symbol: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(title, systemImage: symbol)
                .font(.system(size: 10, weight: .bold, design: .rounded)).tracking(1.6)
                .foregroundStyle(Color(red: 0.92, green: 0.80, blue: 0.52))
                .padding(.horizontal, 4)
            content()
        }
        .padding(16)
        .background(.black.opacity(0.19), in: RoundedRectangle(cornerRadius: 19, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 19, style: .continuous).stroke(.white.opacity(0.10), lineWidth: 1))
    }

    private func settingToggle(_ title: String, subtitle: String, keyPath: WritableKeyPath<SolitairePreferences, Bool>, last: Bool = false) -> some View {
        settingRow(title, subtitle: subtitle, last: last) {
            Toggle(title, isOn: binding(keyPath)).labelsHidden().tint(Color(red: 0.85, green: 0.72, blue: 0.40))
        }
    }

    private func settingRow<Control: View>(_ title: String, subtitle: String, last: Bool = false, @ViewBuilder control: () -> Control) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.system(size: 14, weight: .medium, design: .rounded)).foregroundStyle(.white.opacity(0.92))
                    Text(subtitle).font(.system(size: 11, weight: .regular, design: .rounded)).foregroundStyle(.white.opacity(0.55))
                }
                Spacer(minLength: 12)
                control()
            }
            .padding(.vertical, 11)
            if !last { Rectangle().fill(.white.opacity(0.08)).frame(height: 1) }
        }
    }

    private func volumeRow(_ title: String, value: Binding<Double>, symbol: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol).font(.system(size: 13)).foregroundStyle(.white.opacity(0.52)).frame(width: 22)
            Text(title).font(.system(size: 12, weight: .medium, design: .rounded)).foregroundStyle(.white.opacity(0.82))
            Slider(value: value, in: 0...1).tint(Color(red: 0.89, green: 0.77, blue: 0.48))
            Text("\(Int(value.wrappedValue * 100))")
                .font(.system(size: 10, weight: .semibold, design: .rounded).monospacedDigit())
                .foregroundStyle(.white.opacity(0.60)).frame(width: 25, alignment: .trailing)
        }
    }

    private func choiceRow<Value: Hashable, Options: View>(title: String, selection: Binding<Value>, @ViewBuilder options: () -> Options) -> some View {
        HStack {
            Text(title).font(.system(size: 14, weight: .medium, design: .rounded)).foregroundStyle(.white.opacity(0.92))
            Spacer()
            Picker(title, selection: selection, content: options).pickerStyle(.menu).tint(Color(red: 0.94, green: 0.83, blue: 0.55))
        }
    }

    private func binding<Value>(_ keyPath: WritableKeyPath<SolitairePreferences, Value>) -> Binding<Value> {
        Binding(get: { model.preferences[keyPath: keyPath] }, set: { value in
            var updated = model.preferences
            updated[keyPath: keyPath] = value
            model.updatePreferences(updated)
        })
    }
}

struct PageHeader: View {
    let title: String
    let subtitle: String
    var onBack: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onBack) {
                Image(systemName: "chevron.left").font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white).frame(width: 42, height: 42)
                    .background(.black.opacity(0.18), in: Circle())
            }.buttonStyle(.plain)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 27, weight: .medium, design: .serif)).foregroundStyle(Color(red: 0.97, green: 0.89, blue: 0.68))
                Text(subtitle).font(.system(size: 12, weight: .regular, design: .rounded)).foregroundStyle(.white.opacity(0.62))
            }
            Spacer()
        }
    }
}

private struct StatFeatureCard: View {
    let value: String
    let label: String
    let symbol: String

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: symbol).font(.system(size: 18, weight: .medium)).foregroundStyle(Color(red: 0.94, green: 0.82, blue: 0.49))
            Text(value).font(.system(size: 30, weight: .medium, design: .serif).monospacedDigit()).foregroundStyle(.white)
            Text(label).font(.system(size: 9, weight: .bold, design: .rounded)).tracking(1.5).foregroundStyle(.white.opacity(0.55))
        }
        .frame(maxWidth: .infinity).padding(.vertical, 19)
        .background(.black.opacity(0.20), in: RoundedRectangle(cornerRadius: 19, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 19).stroke(.white.opacity(0.10), lineWidth: 1))
    }
}

private struct StatLine: View {
    let title: String
    let value: String
    let symbol: String
    var last = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 11) {
                Image(systemName: symbol).font(.system(size: 13, weight: .medium)).foregroundStyle(Color(red: 0.93, green: 0.80, blue: 0.48)).frame(width: 20)
                Text(title).font(.system(size: 14, weight: .medium, design: .rounded)).foregroundStyle(.white.opacity(0.78))
                Spacer()
                Text(value).font(.system(size: 14, weight: .semibold, design: .rounded).monospacedDigit()).foregroundStyle(.white)
            }
            .padding(.vertical, 14)
            if !last { Rectangle().fill(.white.opacity(0.08)).frame(height: 1) }
        }
    }
}
