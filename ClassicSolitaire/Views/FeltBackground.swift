import SwiftUI

extension TableTheme {
    var baseColor: Color {
        switch self {
        case .emerald: Color(red: 0.025, green: 0.37, blue: 0.13)
        case .midnight: Color(red: 0.045, green: 0.12, blue: 0.17)
        case .ocean: Color(red: 0.025, green: 0.21, blue: 0.29)
        }
    }

    var lightColor: Color {
        switch self {
        case .emerald: Color(red: 0.11, green: 0.63, blue: 0.23)
        case .midnight: Color(red: 0.13, green: 0.31, blue: 0.41)
        case .ocean: Color(red: 0.06, green: 0.40, blue: 0.53)
        }
    }
}

struct FeltBackground: View {
    var theme: TableTheme

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                LinearGradient(colors: [theme.lightColor, theme.baseColor, theme.baseColor.opacity(0.98)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                RadialGradient(colors: [theme.lightColor.opacity(0.46), theme.lightColor.opacity(0.10), .clear],
                               center: UnitPoint(x: 0.52, y: 0.30), startRadius: 10,
                               endRadius: max(proxy.size.width, proxy.size.height) * 0.82)
                RadialGradient(colors: [.white.opacity(0.10), .clear], center: .topLeading,
                               startRadius: 0, endRadius: max(proxy.size.width, proxy.size.height) * 0.70)
                Canvas { context, size in
                    var lightFibers = Path()
                    var darkFibers = Path()
                    for index in 0..<1500 {
                        let x = CGFloat((index * 73 + 19) % 997) / 997 * size.width
                        let y = CGFloat((index * 137 + 43) % 991) / 991 * size.height
                        let length = CGFloat(index % 4 == 0 ? 3.0 : 1.7)
                        let rise = CGFloat(index % 3 == 0 ? 1.0 : 0.45)
                        if index.isMultiple(of: 2) {
                            lightFibers.move(to: CGPoint(x: x, y: y))
                            lightFibers.addLine(to: CGPoint(x: x + length, y: y + rise))
                        } else {
                            darkFibers.move(to: CGPoint(x: x, y: y))
                            darkFibers.addLine(to: CGPoint(x: x + length, y: y + rise))
                        }
                    }
                    context.stroke(lightFibers, with: .color(.white.opacity(0.028)), lineWidth: 0.65)
                    context.stroke(darkFibers, with: .color(.black.opacity(0.025)), lineWidth: 0.7)
                }
                LinearGradient(colors: [.black.opacity(0.035), .clear, .black.opacity(0.10)],
                               startPoint: .top, endPoint: .bottom)
            }
            .ignoresSafeArea()
        }
        .accessibilityHidden(true)
    }
}

struct GoldDivider: View {
    var body: some View {
        Rectangle()
            .fill(LinearGradient(colors: [Color.clear, Color(red: 0.79, green: 0.64, blue: 0.38).opacity(0.72), Color.clear],
                                 startPoint: .leading, endPoint: .trailing))
            .frame(height: 1)
    }
}

struct AppIconButton: View {
    var symbol: String
    var title: String
    var enabled = true
    var tint: Color = Color(red: 0.98, green: 0.97, blue: 0.91)
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image(systemName: symbol)
                    .font(.system(size: 19, weight: .semibold))
                    .frame(width: 48, height: 42)
                    .background(.white.opacity(enabled ? 0.13 : 0.055), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(.white.opacity(0.16), lineWidth: 1))
                Text(title)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
            }
            .foregroundStyle(enabled ? tint : .white.opacity(0.43))
            .frame(maxWidth: .infinity, minHeight: 68)
            .background(.white.opacity(enabled ? 0.08 : 0.035), in: RoundedRectangle(cornerRadius: 17, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 17, style: .continuous).stroke(.white.opacity(0.13), lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(title)
    }
}

struct GoldCapsuleButton: View {
    var title: String
    var symbol: String?
    var prominent = false
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if let symbol { Image(systemName: symbol).font(.system(size: 15, weight: .semibold)) }
                Text(title).font(.system(size: 16, weight: .semibold, design: .rounded))
            }
            .foregroundStyle(prominent ? Color(red: 0.12, green: 0.20, blue: 0.15) : Color(red: 0.91, green: 0.82, blue: 0.59))
            .frame(maxWidth: prominent ? .infinity : nil)
            .padding(.horizontal, prominent ? 25 : 19)
            .padding(.vertical, 15)
            .background {
                Capsule(style: .continuous)
                    .fill(prominent
                          ? LinearGradient(colors: [Color(red: 0.93, green: 0.83, blue: 0.58), Color(red: 0.75, green: 0.58, blue: 0.29)], startPoint: .topLeading, endPoint: .bottomTrailing)
                          : LinearGradient(colors: [.white.opacity(0.10), .white.opacity(0.055)], startPoint: .top, endPoint: .bottom))
            }
            .overlay(Capsule().stroke(prominent ? .white.opacity(0.45) : .white.opacity(0.13), lineWidth: 1))
            .shadow(color: prominent ? .black.opacity(0.20) : .clear, radius: 12, y: 5)
        }
        .buttonStyle(.plain)
        .scaleEffect(1)
    }
}
