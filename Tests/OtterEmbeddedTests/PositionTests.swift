import XCTest
@testable import OtterEmbedded

final class PositionTests: XCTestCase {
    func testEmptyHistoryAndDefaults() throws {
        let frame = try EncodedPosition(OtterRequest())
        XCTAssertEqual(frame.legal.count, 20)
        XCTAssertEqual(frame.active, 6)
        XCTAssertEqual(frame.opponent, 6)
        XCTAssertEqual(frame.history, Array(repeating: 0, count: 20))
        XCTAssertEqual(frame.mask, Array(repeating: 0, count: 20))
        XCTAssertEqual(frame.timeControl, 3)
        XCTAssertEqual(frame.clock, [Float16(0.5).bitPattern, 0])
    }

    func testEveryRatingBoundaryAndRole() throws {
        for (i, band) in OtterRating.allCases.enumerated() {
            XCTAssertEqual(OtterRating(elo: 1000 + 100 * i), band)
            XCTAssertEqual(OtterRating(elo: 1099 + 100 * i), band)
            let request = OtterRequest(moves: ["e2e4"], activeRating: band,
                                       opponentRating: OtterRating.allCases[10 - i])
            let frame = try EncodedPosition(request)
            XCTAssertEqual(frame.active, Int64(i))
            XCTAssertEqual(frame.opponent, Int64(10 - i))
        }
        XCTAssertEqual(OtterRating(elo: .min), .below1100)
        XCTAssertEqual(OtterRating(elo: .max), .atLeast2000)
        XCTAssertEqual(OtterRating.r1600.label, "1600–1699")
    }

    func testRatingMatchingAndDisablingHistoryPreservesCurrentPosition() throws {
        let moves = ["e2e4", "a7a6", "e4e5", "d7d5"]
        let on = try EncodedPosition(OtterRequest(moves: moves, activeRating: .r1900))
        let off = try EncodedPosition(OtterRequest(moves: moves, activeRating: .r1900, useHistory: false))
        XCTAssertEqual(off.active, 9)
        XCTAssertEqual(off.opponent, 9)
        XCTAssertEqual(on.board, off.board)
        XCTAssertEqual(Set(on.legal.map(\.uci)), Set(off.legal.map(\.uci)))
        XCTAssertTrue(off.legal.contains { $0.uci == "e5d6" })
        XCTAssertEqual(on.mask.suffix(4), [1, 1, 1, 1])
        XCTAssertEqual(off.history, Array(repeating: 0, count: 20))
        XCTAssertEqual(off.mask, Array(repeating: 0, count: 20))
    }

    func testTimeControlsAndUnsupportedInputs() throws {
        for (base, increment, bucket) in [(59,0,0), (60,0,1), (179,0,1), (180,0,2), (599,0,2),
                                          (200,10,3), (1799,0,3), (1800,0,4), (Int.max,Int.max,4)] {
            let clock = try OtterClock(baseSeconds: base, incrementSeconds: increment, remainingFraction: 1)
            XCTAssertEqual(clock.bucket, Int64(bucket))
        }
        for fraction in [Double.nan, .infinity, -0.1, 1.01] {
            XCTAssertThrowsError(try OtterClock(baseSeconds: 600, incrementSeconds: 0, remainingFraction: fraction))
        }
        XCTAssertThrowsError(try OtterClock(baseSeconds: -1, incrementSeconds: 0, remainingFraction: 0))
        XCTAssertThrowsError(try OtterClock(baseSeconds: 60, incrementSeconds: -1, remainingFraction: 0))
    }

    func testMalformedPositionAndIllegalHistory() {
        for fen in ["", "not a fen", "8/8/8/8/8/8/8/8 w - - 0 1"] {
            XCTAssertThrowsError(try EncodedPosition(OtterRequest(initialFEN: fen))) {
                XCTAssertEqual($0 as? OtterError, .invalidPosition)
            }
        }
        for uci in ["e2e4", "g9g7", "e7e4", "Nf6", "e7e5q"] {
            XCTAssertThrowsError(try EncodedPosition(OtterRequest(moves: ["e2e4", uci]))) {
                XCTAssertEqual($0 as? OtterError, .illegalMove(ply: 2, uci: uci))
            }
        }
    }

    func testTerminalPositionsAndDrawClaims() throws {
        let cycle = ["g1f3", "g8f6", "f3g1", "f6g8"]
        let fivefold = Array(repeating: cycle, count: 4).flatMap { $0 }
        let mate = ["f2f3", "e7e5", "g2g4", "d8h4"]
        for request in [
            OtterRequest(moves: mate),
            OtterRequest(initialFEN: "7k/5Q2/6K1/8/8/8/8/8 b - - 0 1"), // stalemate
            OtterRequest(initialFEN: "7k/8/8/8/8/8/8/K7 w - - 0 1"), // bare kings
            OtterRequest(initialFEN: "7k/8/8/8/8/8/8/KR6 w - - 150 100"),
            OtterRequest(moves: fivefold)
        ] {
            XCTAssertThrowsError(try EncodedPosition(request)) {
                XCTAssertEqual($0 as? OtterError, .gameOver)
            }
        }
        XCTAssertNoThrow(try EncodedPosition(OtterRequest(moves: cycle + cycle)))
        XCTAssertThrowsError(try EncodedPosition(OtterRequest(moves: fivefold + ["g1f3"]))) {
            XCTAssertEqual($0 as? OtterError, .illegalMove(ply: 17, uci: "g1f3"))
        }
    }
}
