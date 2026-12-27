import SwiftUI

struct VictoryScreen: View {
    let score: Int
    let moves: Int
    let elapsedSeconds: Int
    var onPlayAgain: () -> Void
    var onHome: () -> Void
    @State private var rotation = -24.0
    @State private var titleVisible = false

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                Color.black.opacity(0.58).ignoresSafeArea()
                VictoryConfetti()
                CardCascade(rotation: rotation, width: geometry.size.width, height: geometry.size.height)
                VStack(spacing: 13) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 26, weight: .light))
                        .foregroundStyle(Color(red: 0.97, green: 0.84, blue: 0.47))
                    Text("Well Done!")
                        .font(.system(size: geometry.size.width > 900 ? 54 : 43, weight: .medium, design: .serif))
                        .foregroundStyle(Color(red: 1.0, green: 0.92, blue: 0.70))
                        .shadow(color: .black.opacity(0.30), radius: 12, y: 5)
                    Text("ALL 52 CARDS ARE HOME")
                        .font(.system(size: 10, weight: .bold, design: .rounded)).tracking(2.5)
                        .foregroundStyle(.white.opacity(0.75))
                    HStack(spacing: 0) {
                        victoryStat("TIME", value: timeString(elapsedSeconds))
                        Rectangle().fill(.white.opacity(0.16)).frame(width: 1, height: 30)
                        victoryStat("SCORE", value: "\(score)")
                        Rectangle().fill(.white.opacity(0.16)).frame(width: 1, height: 30)
                        victoryStat("MOVES", value: "\(moves)")
                    }
                    .padding(.vertical, 16)
                    .background(.black.opacity(0.37), in: RoundedRectangle(cornerRadius: 17, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 17).stroke(.white.opacity(0.14), lineWidth: 1))
                    .frame(maxWidth: 430)
                    GoldCapsuleButton(title: "Play again", symbol: "arrow.clockwise", prominent: true, action: onPlayAgain)
                        .frame(maxWidth: 300)
                    Button(action: onHome) {
                        Text("Return home").font(.system(size: 14, weight: .medium, design: .rounded))
                            .foregroundStyle(.white.opacity(0.78)).padding(.vertical, 8)
                    }.buttonStyle(.plain)
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 25)
                .frame(maxWidth: 500)
                .background {
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .fill(.ultraThinMaterial.opacity(0.77))
                        .overlay(RoundedRectangle(cornerRadius: 28).stroke(.white.opacity(0.18), lineWidth: 1))
                        .shadow(color: .black.opacity(0.28), radius: 30, y: 14)
                }
                .scaleEffect(titleVisible ? 1 : 0.82)
                .opacity(titleVisible ? 1 : 0)
            }
            .onAppear {
                withAnimation(.easeOut(duration: 2.8)) { rotation = 336 }
                withAnimation(.spring(response: 0.72, dampingFraction: 0.76).delay(0.45)) { titleVisible = true }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func victoryStat(_ label: String, value: String) -> some View {
        VStack(spacing: 4) {
            Text(label).font(.system(size: 9, weight: .bold, design: .rounded)).tracking(1.3).foregroundStyle(.white.opacity(0.55))
            Text(value).font(.system(size: 19, weight: .semibold, design: .rounded).monospacedDigit()).foregroundStyle(.white)
        }
        .frame(maxWidth: .infinity)
    }

    private func timeString(_ seconds: Int) -> String { String(format: "%02d:%02d", seconds / 60, seconds % 60) }
}

private struct CardCascade: View {
    let rotation: Double
    let width: CGFloat
    let height: CGFloat
    private let count = 24

    var body: some View {
        let cardWidth = min(64, max(42, width * 0.070))
        let radiusX = min(width * 0.36, 315)
        let radiusY = min(height * 0.31, 265)
        ZStack {
            Ellipse().stroke(Color(red: 0.99, green: 0.84, blue: 0.45).opacity(0.10), lineWidth: 28)
                .frame(width: radiusX * 2, height: radiusY * 2).blur(radius: 15)
            ForEach(0..<count, id: \.self) { index in
                let angle = (Double(index) / Double(count) * 360 + rotation) * .pi / 180
                let card = PlayingCard(suit: CardSuit.allCases[index % CardSuit.allCases.count], rank: (index * 5 % 13) + 1, isFaceUp: true)
                PlayingCardView(card: card, width: cardWidth, backStyle: .diamond)
                    .rotationEffect(.degrees(Double(index) / Double(count) * 360 + rotation + 90))
                    .position(x: width * 0.5 + cos(angle) * radiusX, y: height * 0.5 + sin(angle) * radiusY)
                    .shadow(color: .black.opacity(0.31), radius: 7, y: 4)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct VictoryConfetti: View {
    private let colors: [Color] = [
        Color(red: 0.98, green: 0.78, blue: 0.30), Color(red: 0.97, green: 0.96, blue: 0.82),
        Color(red: 0.88, green: 0.20, blue: 0.20), Color(red: 0.12, green: 0.52, blue: 0.32),
        Color(red: 0.25, green: 0.56, blue: 0.93)
    ]

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: false)) { timeline in
            Canvas { context, size in
                let time = timeline.date.timeIntervalSinceReferenceDate
                for index in 0..<72 {
                    let seed = Double(index * 173 % 997) / 997
                    let x = CGFloat((seed + 0.13 * sin(time * 0.7 + Double(index))) .truncatingRemainder(dividingBy: 1.0)) * size.width
                    let speed = 28 + Double(index % 5) * 12
                    let y = CGFloat((seed * size.height + time * speed).truncatingRemainder(dividingBy: Double(size.height)))
                    let w = CGFloat(3 + index % 4)
                    let h = CGFloat(5 + index % 5)
                    let rect = CGRect(x: x, y: y, width: w, height: h)
                    context.fill(Path(roundedRect: rect, cornerRadius: 1), with: .color(colors[index % colors.count].opacity(0.78)))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
