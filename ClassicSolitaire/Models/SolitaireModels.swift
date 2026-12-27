import Foundation

enum CardSuit: String, CaseIterable, Codable, Identifiable {
    case hearts, diamonds, clubs, spades

    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .hearts: "♥"
        case .diamonds: "♦"
        case .clubs: "♣"
        case .spades: "♠"
        }
    }
    var isRed: Bool { self == .hearts || self == .diamonds }
    var name: String { rawValue.capitalized }
}

enum DrawMode: Int, CaseIterable, Codable, Identifiable {
    case one = 1
    case three = 3

    var id: Int { rawValue }
    var title: String { "Draw \(rawValue)" }
}

struct PlayingCard: Codable, Hashable, Identifiable {
    let suit: CardSuit
    let rank: Int
    var isFaceUp: Bool

    var id: String { "\(suit.rawValue)-\(rank)" }
    var rankText: String {
        switch rank {
        case 1: "A"
        case 11: "J"
        case 12: "Q"
        case 13: "K"
        default: String(rank)
        }
    }
    var courtName: String? {
        switch rank {
        case 11: "JACK"
        case 12: "QUEEN"
        case 13: "KING"
        default: nil
        }
    }
}

enum CardLocation: Codable, Hashable {
    case waste
    case tableau(column: Int, index: Int)
    case foundation(suit: CardSuit)

    var encoded: String {
        switch self {
        case .waste: "w"
        case let .tableau(column, index): "t:\(column):\(index)"
        case let .foundation(suit): "f:\(suit.rawValue)"
        }
    }

    init?(encoded: String) {
        let parts = encoded.split(separator: ":").map(String.init)
        guard let first = parts.first else { return nil }
        switch first {
        case "w": self = .waste
        case "t":
            guard parts.count == 3, let column = Int(parts[1]), let index = Int(parts[2]) else { return nil }
            self = .tableau(column: column, index: index)
        case "f":
            guard parts.count == 2, let suit = CardSuit(rawValue: parts[1]) else { return nil }
            self = .foundation(suit: suit)
        default: return nil
        }
    }
}

enum CardDestination: Hashable {
    case tableau(Int)
    case foundation(CardSuit)
}

struct GameState: Codable, Equatable {
    var stock: [PlayingCard]
    var waste: [PlayingCard]
    var foundations: [[PlayingCard]]
    var tableau: [[PlayingCard]]
    var drawMode: DrawMode
    var score: Int
    var moves: Int
    var elapsedSeconds: Int

    var isWon: Bool { foundations.reduce(0) { $0 + $1.count } == 52 }
    var faceDownCount: Int { tableau.reduce(0) { $0 + $1.filter { !$0.isFaceUp }.count } }
    var cardsInFoundations: Int { foundations.reduce(0) { $0 + $1.count } }

    static func deal(mode: DrawMode) -> GameState {
        var deck = CardSuit.allCases.flatMap { suit in
            (1...13).map { PlayingCard(suit: suit, rank: $0, isFaceUp: false) }
        }.shuffled()
        var columns = Array(repeating: [PlayingCard](), count: 7)
        for column in 0..<7 {
            for index in 0...column {
                var card = deck.removeLast()
                card.isFaceUp = index == column
                columns[column].append(card)
            }
        }
        return GameState(stock: deck, waste: [], foundations: Array(repeating: [], count: 4), tableau: columns,
                         drawMode: mode, score: 0, moves: 0, elapsedSeconds: 0)
    }
}

struct GameSession: Codable {
    var state: GameState
    var initialState: GameState
    var undoHistory: [GameState]
}

enum TableTheme: String, CaseIterable, Codable, Identifiable {
    case emerald, midnight, ocean
    var id: String { rawValue }
    var title: String {
        switch self { case .emerald: "Emerald felt"; case .midnight: "Midnight"; case .ocean: "Deep ocean" }
    }
}

enum CardBackStyle: String, CaseIterable, Codable, Identifiable {
    case diamond, lattice, classic
    var id: String { rawValue }
    var title: String {
        switch self { case .diamond: "Royal diamond"; case .lattice: "Fine lattice"; case .classic: "Classic blue" }
    }
}

struct SolitairePreferences: Codable {
    var drawMode: DrawMode = .one
    var leftHanded = false
    var tapToMove = true
    var autoMove = true
    var haptics = true
    var musicEnabled = true
    var musicVolume = 0.28
    var soundsEnabled = true
    var soundVolume = 0.65
    var theme: TableTheme = .emerald
    var cardBack: CardBackStyle = .diamond
}

struct SolitaireStatistics: Codable {
    var gamesPlayed = 0
    var gamesWon = 0
    var bestTime: Int?
    var highestScore = 0
    var totalWinningMoves = 0
    var currentStreak = 0
    var longestStreak = 0

    var winRate: Int { gamesPlayed == 0 ? 0 : Int((Double(gamesWon) / Double(gamesPlayed) * 100).rounded()) }
    var averageWinningMoves: Int { gamesWon == 0 ? 0 : totalWinningMoves / gamesWon }
}

struct StoredAppData: Codable {
    var preferences = SolitairePreferences()
    var statistics = SolitaireStatistics()
    var activeSession: GameSession?
}

struct SolitaireHint {
    var source: CardLocation
    var destination: CardDestination
    var message: String
}
