import Foundation

/// One legal coordinate move with its conditional probability.
public struct OtterMove: Sendable, Equatable {
    public let uci: String
    public let probability: Double
}

/// A reusable distribution over all legal moves, in board (not model) coordinates.
public struct OtterPrediction: Sendable {
    /// Highest probability first, with lexicographic UCI order for ties.
    public let moves: [OtterMove]
    private let scores: [(uci: String, score: Double)]

    init(legal: [EncodedPosition.LegalMove], logits: [Double]) throws {
        guard !legal.isEmpty, logits.count == Vocabulary.count else { throw OtterError.invalidPolicy }
        let allowed = legal.map { (uci: $0.uci, score: logits[$0.index]) }
        guard allowed.allSatisfy({ $0.score.isFinite }) else { throw OtterError.invalidPolicy }
        scores = allowed.sorted {
            $0.score == $1.score ? $0.uci < $1.uci : $0.score > $1.score
        }
        moves = Self.normalize(scores, temperature: 1)
    }

    /// Reweight without another inference. Lower values favor the most likely moves.
    public func distribution(temperature: Double) throws -> [OtterMove] {
        guard temperature.isFinite, temperature > 0 else { throw OtterError.invalidTemperature }
        return temperature == 1 ? moves : Self.normalize(scores, temperature: temperature)
    }

    /// Draw from the full legal distribution, optionally using a repeatable per-move seed.
    public func sample(temperature: Double = 1, seed: UInt64? = nil) throws -> OtterMove {
        let choices = try distribution(temperature: temperature)
        let target = seed.map(Self.unitInterval) ?? Double.random(in: 0..<1)
        var cumulative = 0.0
        for choice in choices {
            cumulative += choice.probability
            if cumulative > target { return choice }
        }
        // Rounding at 1.0: never fall through to a zero-weight tail.
        return choices.last { $0.probability > 0 } ?? choices[0]
    }

    private static func normalize(_ sorted: [(uci: String, score: Double)], temperature: Double) -> [OtterMove] {
        // Subtract the maximum *before* division, including for very small temperatures.
        let weights = sorted.map { exp(($0.score - sorted[0].score) / temperature) }
        let total = weights.reduce(0, +)
        return zip(sorted, weights).map { OtterMove(uci: $0.uci, probability: $1 / total) }
    }

    // One SplitMix64 draw. Explicitly use the top 53 bits so repeatability
    // doesn't depend on Swift's random(in:) implementation.
    private static func unitInterval(seed: UInt64) -> Double {
        var value = seed &+ 0x9e3779b97f4a7c15
        value = (value ^ (value >> 30)) &* 0xbf58476d1ce4e5b9
        value = (value ^ (value >> 27)) &* 0x94d049bb133111eb
        return Double((value ^ (value >> 31)) >> 11) * 0x1p-53
    }
}
