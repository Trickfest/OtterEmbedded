import Foundation
import XCTest
@testable import OtterEmbedded

struct Reference: Decodable {
    let name: String
    let fen: String
    let moves: [String]
    let active, opponent: Int
    let tc: String
    let fraction: Double
    let nonzero: [Int]
    let history: [Int64]
    let legal: [String]
    let indices: [Int]
    let fp16, fp32: [Double]

    static func load() throws -> [Reference] {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "Reference", withExtension: "json",
                                                   subdirectory: "Fixtures"))
        let rows = try JSONDecoder().decode([Reference].self, from: Data(contentsOf: url))
        XCTAssertEqual(rows.count, 28)
        return rows
    }

    func request() throws -> OtterRequest {
        let times = tc.split(separator: "+").compactMap { Int($0) }
        let clock = try OtterClock(baseSeconds: times[0], incrementSeconds: times[1], remainingFraction: fraction)
        return OtterRequest(initialFEN: fen, moves: moves, activeRating: .init(elo: active),
                            opponentRating: .init(elo: opponent), clock: clock)
    }
}

enum ModelFile {
    static func verifiedLocation() throws -> URL {
        #if os(macOS)
        if let path = ProcessInfo.processInfo.environment["OTTER_TEST_MODEL"] {
            return URL(fileURLWithPath: path)
        }
        #endif
        guard let url = Bundle.module.url(forResource: "model_fp16", withExtension: "onnx",
                                          subdirectory: "Fixtures") else {
            throw XCTSkip("No opt-in model; run Scripts/validate.sh for real inference.")
        }
        return url
    }
}

final class ReferenceTests: XCTestCase {
    func testOfficialInputsAndLegalPolicyMask() throws {
        for row in try Reference.load() {
            let frame = try EncodedPosition(row.request())
            XCTAssertEqual(frame.board.indices.filter { frame.board[$0] != 0 }, row.nonzero, row.name)
            XCTAssertEqual(Set(frame.board), [0, Float16(1).bitPattern], row.name)
            XCTAssertEqual(frame.history, row.history, row.name)
            XCTAssertEqual(frame.mask, row.history.map { $0 == 0 ? 0 : 1 }, row.name)
            let legal = frame.legal.sorted { $0.uci < $1.uci }
            XCTAssertEqual(legal.map(\.uci), row.legal, row.name)
            XCTAssertEqual(legal.map(\.index), row.indices, row.name)
        }
    }

    @MainActor
    func testNativeProbabilitiesAgainstBothReferences() async throws {
        let engine = OtterEngine(modelURL: try ModelFile.verifiedLocation())
        var maxONNX = 0.0
        var maxPyTorch = 0.0
        var count = 0
        for row in try Reference.load() {
            let output = try await engine.predict(row.request())
            let moves = output.moves.sorted { $0.uci < $1.uci }
            XCTAssertEqual(moves.map(\.uci), row.legal, row.name)
            XCTAssertEqual(moves.reduce(0) { $0 + $1.probability }, 1, accuracy: 1e-12)
            let best = try XCTUnwrap(row.fp32.indices.max { row.fp32[$0] < row.fp32[$1] })
            XCTAssertEqual(output.moves.first?.uci, row.legal[best], row.name)
            guard moves.count == row.fp16.count, moves.count == row.fp32.count else {
                XCTFail("Inconsistent reference lengths for \(row.name)")
                continue
            }
            // Static iOS and dynamic macOS ORT kernels round FP16 differently.
            // Bound both individual moves and the mass redistributed across the policy.
            var policyDistance = 0.0
            for (index, move) in moves.enumerated() {
                let p = move.probability
                XCTAssertEqual(p, row.fp16[index], accuracy: 0.001, row.name + ": " + move.uci)
                XCTAssertEqual(p, row.fp32[index], accuracy: 0.001, row.name + ": " + move.uci)
                policyDistance += abs(p - row.fp32[index]) / 2
                maxONNX = max(maxONNX, abs(p - row.fp16[index]))
                maxPyTorch = max(maxPyTorch, abs(p - row.fp32[index]))
                count += 1
            }
            XCTAssertLessThan(policyDistance, 0.002, row.name)
        }
        XCTAssertEqual(count, 552)
        print("Otter reference: \(count) probabilities; max errors ONNX \(maxONNX), PyTorch \(maxPyTorch)")
        await engine.unload()
    }
}
