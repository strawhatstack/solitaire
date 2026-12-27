import SwiftUI

struct PlayingCardView: View {
    let card: PlayingCard
    let width: CGFloat
    var backStyle: CardBackStyle = .diamond
    var selected = false
    var highlighted = false
    var elevated = false
    var dropTargeted = false
    var movementNamespace: Namespace.ID? = nil
    @State private var showsFront: Bool
    @State private var flipAngle: Double

    init(card: PlayingCard, width: CGFloat, backStyle: CardBackStyle = .diamond, selected: Bool = false, highlighted: Bool = false, elevated: Bool = false, dropTargeted: Bool = false, movementNamespace: Namespace.ID? = nil) {
        self.card = card
        self.width = width
        self.backStyle = backStyle
        self.selected = selected
        self.highlighted = highlighted
        self.elevated = elevated
        self.dropTargeted = dropTargeted
        self.movementNamespace = movementNamespace
        _showsFront = State(initialValue: card.isFaceUp)
        _flipAngle = State(initialValue: card.isFaceUp ? 0 : 180)
    }

    private var height: CGFloat { width * 1.4 }

    private var frontAssetName: String {
        let rankCode: String
        switch card.rank {
        case 1: rankCode = "A"
        case 10: rankCode = "T"
        case 11: rankCode = "J"
        case 12: rankCode = "Q"
        case 13: rankCode = "K"
        default: rankCode = String(card.rank)
        }

        let suitCode: String
        switch card.suit {
        case .spades: suitCode = "S"
        case .hearts: suitCode = "H"
        case .diamonds: suitCode = "D"
        case .clubs: suitCode = "C"
        }
        return "card_\(rankCode)\(suitCode)"
    }

    private var backAssetName: String {
        switch backStyle {
        case .diamond: "card_back_blue_diamond"
        case .lattice: "card_back_blue_lattice"
        case .classic: "card_back_blue_classic"
        }
    }

    var body: some View {
        Group {
            if let movementNamespace {
                cardBody.matchedGeometryEffect(id: card.id, in: movementNamespace)
            } else {
                cardBody
            }
        }
    }

    private var cardBody: some View {
        ZStack {
            Image(showsFront ? frontAssetName : backAssetName)
                .resizable()
                .interpolation(.high)
                .frame(width: width, height: height)
                .transition(.opacity)
        }
        .frame(width: width, height: height)
        .contentShape(RoundedRectangle(cornerRadius: width * 0.05, style: .continuous))
        .overlay {
            if selected || highlighted || dropTargeted {
                RoundedRectangle(cornerRadius: width * 0.05, style: .continuous)
                    .stroke(dropTargeted || highlighted ? Color(red: 1.0, green: 0.88, blue: 0.40) : .white.opacity(0.96),
                            lineWidth: dropTargeted ? 4 : (highlighted ? 3 : 2.5))
                    .padding(-2)
            }
        }
        .shadow(color: .black.opacity(elevated ? 0.40 : 0.28), radius: elevated ? 17 : (selected ? 9 : 4), x: 0, y: elevated ? 12 : (selected ? 7 : 3))
        .rotation3DEffect(.degrees(flipAngle), axis: (x: 0, y: 1, z: 0), perspective: 0.72)
        .onChange(of: card.isFaceUp) { _, isFaceUp in
            withAnimation(.easeInOut(duration: 0.38)) { flipAngle = flipAngle + (isFaceUp ? -180 : 180) }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                withAnimation(.easeOut(duration: 0.16)) { showsFront = isFaceUp }
            }
        }
        .accessibilityElement()
        .accessibilityLabel(card.isFaceUp ? "\(card.rankText) of \(card.suit.name)" : "Face-down card")
    }
}
