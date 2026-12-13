import XCTest
@testable import OtterEmbedded

final class SamplingTests: XCTestCase {
    private func prediction(first: Double = 2, second: Double = 1) throws -> OtterPrediction {
        // All illegal logits deliberately exceed the legal ones.
        var logits = [Double](repeating: 1000, count: Vocabulary.count)
        logits[17] = first
        logits[42] = second
        return try OtterPrediction(
            legal: [.init(uci: "e2e4", index: 17), .init(uci: "d2d4", index: 42)],
            logits: logits
        )
    }

    func testMaskBeforeSoftmaxAndTemperature() throws {
        let policy = try prediction()
        XCTAssertEqual(policy.moves.map(\.uci), ["e2e4", "d2d4"])
        XCTAssertEqual(policy.moves[0].probability, 1 / (1 + exp(-1.0)), accuracy: 1e-12)
        XCTAssertGreaterThan(try policy.distribution(temperature: 0.8)[0].probability, policy.moves[0].probability)
        XCTAssertLessThan(try policy.distribution(temperature: 1.2)[0].probability, policy.moves[0].probability)
        XCTAssertEqual(try policy.distribution(temperature: 1), policy.moves)
        XCTAssertEqual(try policy.distribution(temperature: .leastNonzeroMagnitude)[0].probability, 1)
        XCTAssertEqual(try prediction(first: 1, second: 1).moves.map(\.uci), ["d2d4", "e2e4"])
    }

    func testSeededSelectionAndFrequencies() throws {
        let policy = try prediction()
        XCTAssertEqual(try policy.sample(seed: 0).uci, "d2d4")
        XCTAssertEqual(try policy.sample(seed: 1).uci, "e2e4")
        XCTAssertEqual(try policy.sample(seed: 0), try policy.sample(seed: 0))
        for temperature in [0.8, 1, 1.2] {
            let draws = try (0..<5000).map { try policy.sample(temperature: temperature, seed: UInt64($0)) }
            let first = draws.filter { $0.uci == "e2e4" }.count
            let expected = try policy.distribution(temperature: temperature)[0].probability
            XCTAssertEqual(Double(first) / Double(draws.count), expected, accuracy: 0.025)
        }
    }

    func testBadLogitsAndTemperatures() throws {
        for invalid in [Double.nan, .infinity, -.infinity] {
            XCTAssertThrowsError(try prediction(first: invalid)) {
                XCTAssertEqual($0 as? OtterError, .invalidPolicy)
            }
        }
        let policy = try prediction()
        for value in [Double.nan, .infinity, -.infinity, -1, 0] {
            XCTAssertThrowsError(try policy.sample(temperature: value)) {
                XCTAssertEqual($0 as? OtterError, .invalidTemperature)
            }
        }
        XCTAssertThrowsError(try OtterPrediction(legal: [], logits: []))
    }
}
