import ChessCore
import CryptoKit
import Foundation

/// Zero-based policy IDs; history reserves index 0 for pad.
struct Vocabulary: Sendable {
    static let count = 4208
    static let bundled = Result { try Vocabulary() }

    private let ids: [String: Int]

    private init() throws {
        guard let url = Bundle.module.url(forResource: "Policy", withExtension: "txt"),
              let bytes = try? Data(contentsOf: url),
              bytes.sha256 == "626c9838e5ebd41bbc84d4b7d54a37c5dcc6a0da921d144e735ae27bbf5f8a90"
        else { throw OtterError.invalidVocabulary }
        let moves = String(decoding: bytes, as: UTF8.self).split(separator: "\n").map(String.init)
        guard moves.count == Self.count, Set(moves).count == Self.count else {
            throw OtterError.invalidVocabulary
        }
        ids = Dictionary(uniqueKeysWithValues: zip(moves, moves.indices))
    }

    func index(of move: Move, for mover: PieceColor) throws -> Int {
        // Black uses the same files as White but ranks are reflected.
        func canonical(_ square: Square) -> String {
            let rank = mover == .white ? square.rank : 7 - square.rank
            return Square(file: square.file, rank: rank).coordinate
        }
        let key = canonical(move.from) + canonical(move.to) + (move.promotion?.rawValue ?? "")
        guard let index = ids[key] else { throw OtterError.invalidVocabulary }
        return index
    }
}

extension Data {
    var sha256: String {
        SHA256.hash(data: self).map { String(format: "%02x", $0) }.joined()
    }
}
