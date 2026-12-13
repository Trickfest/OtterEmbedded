import XCTest
@testable import OtterEmbedded

final class SmokeTests: XCTestCase {
    func testOpening() throws {
        let frame = try EncodedPosition(OtterRequest())
        XCTAssertEqual(frame.legal.count, 20)
        XCTAssertTrue(frame.legal.contains { $0.uci == "e2e4" })
    }
}
