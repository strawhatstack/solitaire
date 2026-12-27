import SwiftUI

enum SolitaireBoardCoordinateSpace {
    static let name = "classicSolitaireBoard"
}

struct CardDragState {
    let source: CardLocation
    let legalDestinations: Set<CardDestination>
    var translation: CGSize
    var location: CGPoint
    var hoveredDestination: CardDestination?

    func carries(_ location: CardLocation) -> Bool {
        guard case let .tableau(sourceColumn, sourceIndex) = source,
              case let .tableau(cardColumn, cardIndex) = location else {
            return source == location
        }
        return sourceColumn == cardColumn && cardIndex >= sourceIndex
    }
}

typealias CardDragChangedHandler = (CardLocation, CGSize, CGPoint) -> Void
typealias CardDragEndedHandler = (CardLocation, CGPoint) -> Void
typealias CardTapAllowedHandler = () -> Bool

struct CardDropTargetFramePreferenceKey: PreferenceKey {
    static var defaultValue: [CardDestination: CGRect] = [:]

    static func reduce(value: inout [CardDestination: CGRect], nextValue: () -> [CardDestination: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { _, next in next })
    }
}

func cardDragGesture(source: CardLocation,
                     onChanged: @escaping CardDragChangedHandler,
                     onEnded: @escaping CardDragEndedHandler) -> some Gesture {
    DragGesture(minimumDistance: 5, coordinateSpace: .named(SolitaireBoardCoordinateSpace.name))
        .onChanged { value in onChanged(source, value.translation, value.location) }
        .onEnded { value in onEnded(source, value.location) }
}

struct CardSlotView: View {
    let width: CGFloat
    var suit: CardSuit? = nil
    var highlighted = false
    var dropTargeted = false

    var body: some View {
        RoundedRectangle(cornerRadius: width * 0.07, style: .continuous)
            .fill(Color(red: 0.01, green: 0.22, blue: 0.08).opacity(0.16))
            .frame(width: width, height: width * 1.4)
            .overlay {
                RoundedRectangle(cornerRadius: width * 0.07, style: .continuous)
                    .stroke(dropTargeted ? Color(red: 1.0, green: 0.89, blue: 0.43) : (highlighted ? Color(red: 1.0, green: 0.86, blue: 0.39) : .white.opacity(0.48)),
                            lineWidth: dropTargeted ? 3.5 : (highlighted ? 2.2 : 1.35))
            }
            .overlay {
                if let suit {
                    Text(suit.symbol)
                        .font(.system(size: width * 0.35, weight: .regular, design: .serif))
                        .foregroundStyle(.white.opacity(0.34))
                }
            }
            .overlay {
                RoundedRectangle(cornerRadius: width * 0.055, style: .continuous)
                    .stroke(.white.opacity(0.10), lineWidth: 1)
                    .padding(width * 0.055)
            }
            .shadow(color: dropTargeted ? Color.yellow.opacity(0.36) : (highlighted ? Color.yellow.opacity(0.22) : .clear), radius: dropTargeted ? 18 : 12)
    }
}

struct FoundationPileView: View {
    @ObservedObject var model: GameViewModel
    let suit: CardSuit
    let width: CGFloat
    var movementNamespace: Namespace.ID? = nil
    var activeDrag: CardDragState?
    var onDragChanged: CardDragChangedHandler
    var onDragEnded: CardDragEndedHandler
    var tapAllowed: CardTapAllowedHandler

    private var card: PlayingCard? { model.state.foundations[CardSuit.allCases.firstIndex(of: suit) ?? 0].last }
    private var isHighlighted: Bool {
        if let hint = model.currentHint, hint.destination == .foundation(suit) { return true }
        guard let selected = model.selectedLocation else { return false }
        return model.legalDestinations(for: selected).contains(.foundation(suit))
    }

    private var dragHighlighted: Bool {
        activeDrag?.legalDestinations.contains(.foundation(suit)) == true
    }

    private var dropTargeted: Bool {
        activeDrag?.hoveredDestination == .foundation(suit) && dragHighlighted
    }

    private var source: CardLocation { .foundation(suit: suit) }

    var body: some View {
        Group {
            if let card {
                PlayingCardView(card: card, width: width, backStyle: model.preferences.cardBack,
                                selected: model.selectedLocation == source || activeDrag?.carries(source) == true,
                                highlighted: isHighlighted || dragHighlighted,
                                elevated: activeDrag?.carries(source) == true,
                                dropTargeted: dropTargeted,
                                movementNamespace: movementNamespace)
                    .offset(activeDrag?.carries(source) == true ? activeDrag?.translation ?? .zero : .zero)
                    .gesture(
                        TapGesture(count: 2).onEnded { if tapAllowed() { model.quickMove(.foundation(suit: suit)) } }
                            .exclusively(before: TapGesture(count: 1).onEnded {
                                guard tapAllowed() else { return }
                                if model.selectedLocation == nil { model.tapSource(.foundation(suit: suit)) }
                                else { model.tapCard(.foundation(suit: suit), destination: .foundation(suit)) }
                            })
                    )
                    .simultaneousGesture(cardDragGesture(source: source, onChanged: onDragChanged, onEnded: onDragEnded))
            } else {
                CardSlotView(width: width, suit: suit, highlighted: isHighlighted || dragHighlighted, dropTargeted: dropTargeted)
                    .onTapGesture { model.tapEmpty(.foundation(suit)) }
            }
        }
        .background {
            GeometryReader { geometry in
                Color.clear.preference(key: CardDropTargetFramePreferenceKey.self,
                                        value: [.foundation(suit): geometry.frame(in: .named(SolitaireBoardCoordinateSpace.name))])
            }
        }
        .zIndex(activeDrag?.carries(source) == true ? 100 : 0)
    }
}

struct StockPileView: View {
    @ObservedObject var model: GameViewModel
    let width: CGFloat

    var body: some View {
        Button {
            model.drawFromStock()
        } label: {
            ZStack(alignment: .bottomTrailing) {
                if model.state.stock.isEmpty {
                    CardSlotView(width: width)
                        .overlay {
                            Image(systemName: model.state.waste.isEmpty ? "arrow.clockwise" : "arrow.uturn.backward")
                                .font(.system(size: width * 0.27, weight: .medium))
                                .foregroundStyle(.white.opacity(model.state.waste.isEmpty ? 0.16 : 0.72))
                        }
                } else {
                    ForEach(0..<min(3, model.state.stock.count), id: \.self) { layer in
                        PlayingCardView(card: PlayingCard(suit: .spades, rank: 1, isFaceUp: false), width: width, backStyle: model.preferences.cardBack)
                            .offset(x: CGFloat(layer) * 2.3, y: -CGFloat(layer) * 1.3)
                    }
                }
            }
            .frame(width: width + 6, height: width * 1.4 + 3)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(model.state.stock.isEmpty && model.state.waste.isEmpty)
        .accessibilityLabel(model.state.stock.isEmpty ? "Recycle stock" : "Draw from stock, \(model.state.stock.count) cards remaining")
    }
}

struct WastePileView: View {
    @ObservedObject var model: GameViewModel
    let width: CGFloat
    var movementNamespace: Namespace.ID? = nil
    var activeDrag: CardDragState?
    var onDragChanged: CardDragChangedHandler
    var onDragEnded: CardDragEndedHandler
    var tapAllowed: CardTapAllowedHandler

    private var visibleCards: [PlayingCard] {
        Array(model.state.waste.suffix(model.state.drawMode == .three ? 3 : 1))
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            if visibleCards.isEmpty {
                CardSlotView(width: width)
                    .overlay {
                        Image(systemName: "rectangle.stack")
                            .font(.system(size: width * 0.23, weight: .light))
                            .foregroundStyle(.white.opacity(0.15))
                    }
            } else {
                ForEach(Array(visibleCards.enumerated()), id: \.element.id) { item in
                    let index = item.offset
                    let card = item.element
                    let isTop = index == visibleCards.count - 1
                    PlayingCardView(card: card, width: width, backStyle: model.preferences.cardBack,
                                    selected: model.selectedLocation == .waste && isTop,
                                    highlighted: model.currentHint?.source == .waste && isTop,
                                    elevated: activeDrag?.carries(.waste) == true && isTop,
                                    movementNamespace: movementNamespace)
                        .offset(x: CGFloat(index) * width * 0.20 + (activeDrag?.carries(.waste) == true && isTop ? activeDrag?.translation.width ?? 0 : 0),
                                y: activeDrag?.carries(.waste) == true && isTop ? activeDrag?.translation.height ?? 0 : 0)
                        .zIndex(Double(index))
                        .gesture(
                            TapGesture(count: 2).onEnded {
                                guard tapAllowed() else { return }
                                if isTop { model.quickMove(.waste) }
                            }.exclusively(before: TapGesture(count: 1).onEnded {
                                guard tapAllowed() else { return }
                                if isTop { model.tapSource(.waste) }
                            })
                        )
                        .simultaneousGesture(cardDragGesture(source: .waste, onChanged: onDragChanged, onEnded: onDragEnded))
                        .allowsHitTesting(isTop)
                }
            }
        }
        .frame(width: width * (model.state.drawMode == .three ? 1.42 : 1), height: width * 1.4, alignment: .topLeading)
        .accessibilityLabel("Waste pile")
        .zIndex(activeDrag?.carries(.waste) == true ? 100 : 0)
    }
}

struct TableauColumnView: View {
    @ObservedObject var model: GameViewModel
    let column: Int
    let width: CGFloat
    let slotWidth: CGFloat
    let faceDownOffset: CGFloat
    let faceUpOffset: CGFloat
    let dealt: Bool
    var movementNamespace: Namespace.ID? = nil
    let hitAreaHeight: CGFloat
    var activeDrag: CardDragState?
    var onDragChanged: CardDragChangedHandler
    var onDragEnded: CardDragEndedHandler
    var tapAllowed: CardTapAllowedHandler

    private var cards: [PlayingCard] { model.state.tableau[column] }
    private var height: CGFloat { width * 1.4 }
    private var cardInset: CGFloat { max(0, (slotWidth - width) / 2) }
    private var totalHeight: CGFloat {
        guard !cards.isEmpty else { return height }
        return height + cards.dropLast().reduce(CGFloat.zero) { $0 + ($1.isFaceUp ? faceUpOffset : faceDownOffset) }
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            if cards.isEmpty {
                CardSlotView(width: width, highlighted: destinationHighlighted, dropTargeted: dropTargeted)
                    .offset(x: cardInset)
                    .onTapGesture { model.tapEmpty(.tableau(column)) }
            } else {
                ForEach(Array(cards.enumerated()), id: \.element.id) { item in
                    let index = item.offset
                    let card = item.element
                    let location = CardLocation.tableau(column: column, index: index)
                    let y = cards.prefix(index).reduce(CGFloat.zero) { $0 + ($1.isFaceUp ? faceUpOffset : faceDownOffset) }
                    let isBeingDragged = activeDrag?.carries(location) == true
                    let exposedHeight = index == cards.count - 1
                        ? height
                        : min(height, card.isFaceUp ? faceUpOffset : faceDownOffset)
                    ZStack(alignment: .topLeading) {
                        PlayingCardView(card: card, width: width, backStyle: model.preferences.cardBack,
                                        selected: model.selectedLocation == location || isBeingDragged,
                                        highlighted: model.currentHint?.source == location || (index == cards.count - 1 && destinationHighlighted),
                                        elevated: isBeingDragged,
                                        dropTargeted: index == cards.count - 1 && dropTargeted,
                                        movementNamespace: movementNamespace)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)

                        Rectangle()
                            .fill(Color.clear)
                            .frame(width: width, height: exposedHeight)
                            .contentShape(Rectangle())
                            .gesture(
                                TapGesture(count: 2).onEnded { if tapAllowed() { model.quickMove(location) } }
                                    .exclusively(before: TapGesture(count: 1).onEnded {
                                        guard tapAllowed(), card.isFaceUp else { return }
                                        model.tapCard(location, destination: .tableau(column))
                                    })
                            )
                            .simultaneousGesture(cardDragGesture(source: location, onChanged: onDragChanged, onEnded: onDragEnded))
                            .allowsHitTesting(card.isFaceUp)
                            .accessibilityElement()
                            .accessibilityLabel(card.isFaceUp ? "\(card.rankText) of \(card.suit.name)" : "Face-down card")
                    }
                        .frame(width: width, height: height, alignment: .topLeading)
                        .offset(x: cardInset + (isBeingDragged ? activeDrag?.translation.width ?? 0 : 0),
                                y: y + (dealt ? 0 : -460) + (isBeingDragged ? activeDrag?.translation.height ?? 0 : 0))
                        .opacity(dealt ? 1 : 0.12)
                        .zIndex(isBeingDragged ? 1000 + Double(index) : Double(index))
                        .animation(.spring(response: 0.48, dampingFraction: 0.76).delay(Double(index + column) * 0.045), value: dealt)
                }
            }
        }
        .frame(width: slotWidth, height: max(totalHeight, hitAreaHeight), alignment: .topLeading)
        .background {
            GeometryReader { geometry in
                Color.clear.preference(key: CardDropTargetFramePreferenceKey.self,
                                        value: [.tableau(column): geometry.frame(in: .named(SolitaireBoardCoordinateSpace.name))])
            }
        }
        .zIndex(activeDrag?.carries(.tableau(column: column, index: activeSourceIndex)) == true ? 100 : 0)
    }

    private var destinationHighlighted: Bool {
        if model.currentHint?.destination == .tableau(column) { return true }
        if activeDrag?.legalDestinations.contains(.tableau(column)) == true { return true }
        guard let selected = model.selectedLocation else { return false }
        return model.legalDestinations(for: selected).contains(.tableau(column))
    }

    private var dropTargeted: Bool {
        activeDrag?.hoveredDestination == .tableau(column) &&
            activeDrag?.legalDestinations.contains(.tableau(column)) == true
    }

    private var activeSourceIndex: Int {
        guard case let .tableau(sourceColumn, index) = activeDrag?.source, sourceColumn == column else { return -1 }
        return index
    }
}
