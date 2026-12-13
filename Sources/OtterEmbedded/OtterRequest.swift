import ChessCore

/// Otter's 11 trained strength bands. These are conditioning inputs, not guaranteed playing strengths.
public enum OtterRating: Int, CaseIterable, Sendable {
    case below1100, r1100, r1200, r1300, r1400, r1500, r1600, r1700, r1800, r1900, atLeast2000

    /// Maps an Elo estimate into a 100-point band with open-ended outer bands.
    public init(elo: Int) {
        let clamped = min(2000, max(1000, elo))
        self = Self.allCases[(clamped - 1000) / 100]
    }

    /// The range used to label this strength in a picker.
    public var label: String {
        switch self {
        case .below1100: return "<1100"
        case .atLeast2000: return "2000+"
        default:
            let lower = 1000 + rawValue * 100
            return "\(lower)–\(lower + 99)"
        }
    }
}

/// Prediction context, not a timer. The library never starts a game clock.
public struct OtterClock: Equatable, Sendable {
    /// 10+0 with half the base time remaining. Suitable for untimed play.
    public static let rapid = OtterClock(bucket: 3, fraction: 0.5)

    let bucket: Int64
    let fraction: Double

    private init(bucket: Int64, fraction: Double) {
        self.bucket = bucket
        self.fraction = fraction
    }

    /// Otter estimates time control using base seconds plus 40 increments.
    public init(baseSeconds: Int, incrementSeconds: Int, remainingFraction: Double) throws {
        guard baseSeconds >= 0, incrementSeconds >= 0, (0...1).contains(remainingFraction) else {
            throw OtterError.invalidClock
        }
        // Inputs beyond the final threshold all map to the same band.
        let effective = min(baseSeconds, 1800) + 40 * min(incrementSeconds, 45)
        let index = [60, 180, 600, 1800].prefix { effective >= $0 }.count
        self.init(bucket: Int64(index), fraction: remainingFraction)
    }
}

/// An immutable chess snapshot. The moves must follow the initial FEN in chronological order.
public struct OtterRequest: Sendable {
    /// The starting position, before any of `moves` were played.
    public let initialFEN: String
    /// Standard coordinate notation in board coordinates, e.g. `["e2e4", "e7e5"]`.
    public let moves: [String]
    /// Strength of the side whose next move is being predicted.
    public let activeRating: OtterRating
    /// Strength of the other side.
    public let opponentRating: OtterRating
    /// Ignoring history still replays every move for rule checking and the current position.
    public let useHistory: Bool
    /// Simulated or observed time context.
    public let clock: OtterClock

    /// Omit `moves` for a single current FEN. Omit `opponentRating` to match the active band.
    public init(
        initialFEN: String = Position.standardStartingFEN,
        moves: [String] = [],
        activeRating: OtterRating = .r1600,
        opponentRating: OtterRating? = nil,
        useHistory: Bool = true,
        clock: OtterClock = .rapid
    ) {
        self.initialFEN = initialFEN
        self.moves = moves
        self.activeRating = activeRating
        self.opponentRating = opponentRating ?? activeRating
        self.useHistory = useHistory
        self.clock = clock
    }
}
