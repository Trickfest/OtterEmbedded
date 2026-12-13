import Foundation

/// Recoverable input, resource and inference failures. Cancellation throws `CancellationError` instead.
public enum OtterError: Error, Equatable, Sendable, LocalizedError {
    case invalidPosition
    case illegalMove(ply: Int, uci: String)
    case gameOver
    case invalidClock
    case invalidTemperature
    case invalidVocabulary
    case modelUnavailable
    case modelMismatch
    case runtime(String)
    case invalidPolicy

    public var errorDescription: String? {
        switch self {
        case .invalidPosition: "Expected a valid standard chess FEN."
        case let .illegalMove(ply, uci): "Invalid move \(uci) at ply \(ply)."
        case .gameOver: "The game is over. No prediction is possible."
        case .invalidClock: "Use nonnegative seconds and a remaining fraction from 0 through 1."
        case .invalidTemperature: "Temperature must be finite and positive."
        case .invalidVocabulary: "The Otter move vocabulary is missing or incompatible."
        case .modelUnavailable: "The Otter model file is missing or unreadable."
        case .modelMismatch: "The model does not match the expected Otter FP16 checksum or size."
        case let .runtime(message): "Otter inference: \(message)"
        case .invalidPolicy: "Otter did not provide a finite legal move distribution."
        }
    }
}
