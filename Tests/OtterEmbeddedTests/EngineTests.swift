import Foundation
import XCTest
@testable import OtterEmbedded

@MainActor
final class EngineTests: XCTestCase {
    func testBundleContainsPinnedNetworkAndNotice() throws {
        let url = try XCTUnwrap(OtterEngine.bundledModelURL)
        let bytes = try Data(contentsOf: url)
        XCTAssertEqual(bytes.count, OtterEngine.modelSize)
        XCTAssertEqual(bytes.sha256, OtterEngine.modelSHA256)
        let notice = url.deletingLastPathComponent().appendingPathComponent("Otter-LICENSE.txt")
        XCTAssertTrue(try String(contentsOf: notice, encoding: .utf8).contains("Peargent Labs"))
    }

    func testDefaultAndExplicitLocalCopyPredictIdenticalMoves() async throws {
        let url = try XCTUnwrap(OtterEngine.bundledModelURL)
        let copy = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.copyItem(at: url, to: copy)
        defer { try? FileManager.default.removeItem(at: copy) }

        let request = OtterRequest(moves: ["e2e4"])
        let bundled = OtterEngine()
        let initiallyLoaded = await bundled.isLoaded
        XCTAssertFalse(initiallyLoaded)
        let expected = try await bundled.predict(request)
        XCTAssertEqual(expected.moves.count, 20)
        await bundled.unload()

        let explicit = OtterEngine(modelURL: copy)
        let actual = try await explicit.predict(request)
        XCTAssertEqual(actual.moves, expected.moves)
        await explicit.unload()
    }

    func testMemoryPressureHandlerDoesNotRetainPreparedEngine() async throws {
        weak var reference: OtterEngine?
        do {
            let engine = OtterEngine()
            try await engine.prepare() // Installs the memory-pressure handler.
            reference = engine
        }
        XCTAssertNil(reference)
    }

    func testInvalidInputPrecedesLazyModelLoading() async throws {
        let engine = OtterEngine(modelURL: URL(fileURLWithPath: "/no/otter.onnx"))
        do {
            _ = try await engine.predict(OtterRequest(moves: ["e2e5"]))
            XCTFail("Illegal move was accepted")
        } catch let error as OtterError {
            XCTAssertEqual(error, .illegalMove(ply: 1, uci: "e2e5"))
        }
        let loaded = await engine.isLoaded
        XCTAssertFalse(loaded)
    }

    func testMissingRemoteTruncatedAndWrongHashModels() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        let remote = try XCTUnwrap(URL(string: "https://example.invalid/otter.onnx"))
        try await assertLoadError(remote, .modelUnavailable)
        try await assertLoadError(url, .modelUnavailable)
        try Data([1, 2]).write(to: url)
        try await assertLoadError(url, .modelMismatch)
        try Data(count: OtterEngine.modelSize).write(to: url)
        try await assertLoadError(url, .modelMismatch)
    }

    private func assertLoadError(_ url: URL, _ expected: OtterError) async throws {
        let engine = OtterEngine(modelURL: url)
        do {
            try await engine.prepare()
            XCTFail("Unexpected success")
        } catch let error as OtterError {
            XCTAssertEqual(error, expected)
        }
        let loaded = await engine.isLoaded
        XCTAssertFalse(loaded)
    }

    func testPrecancelledPreparationDoesNotLoad() async throws {
        let engine = OtterEngine(modelURL: URL(fileURLWithPath: "/no/otter.onnx"))
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            try await engine.prepare()
        }
        do {
            try await task.value
            XCTFail("Expected cancellation")
        } catch is CancellationError {}
        let loaded = await engine.isLoaded
        XCTAssertFalse(loaded)
    }

    func testNativeStopIsScopedToOneRun() throws {
        let runtime = try Runtime(modelURL: XCTUnwrap(OtterEngine.bundledModelURL))
        let input = try EncodedPosition(OtterRequest())
        let token = try RunToken()
        token.cancel()
        XCTAssertThrowsError(try runtime.logits(input, token: token)) { error in
            guard case .runtime = error as? OtterError else { return XCTFail("\(error)") }
        }
        let valid = try runtime.logits(input, token: RunToken())
        XCTAssertEqual(valid.count, Vocabulary.count)
    }

    func testInterruptedPredictionDoesNotPoisonSession() async throws {
        let engine = OtterEngine()
        try await engine.prepare()
        let request = OtterRequest(moves: ["e2e4", "e7e5", "g1f3"])
        // Cancel an active stream, not a race against one prediction's latency.
        // Only predict() observes cancellation; the loop itself doesn't exit early.
        let (started, signal) = AsyncStream<Void>.makeStream()
        let interrupted = Task.detached {
            defer { signal.finish() }
            for index in 0..<64 {
                _ = try await engine.predict(request)
                if index == 0 { signal.yield(()) }
            }
        }
        for await _ in started { break }
        interrupted.cancel()
        do {
            try await interrupted.value
            XCTFail("The engine continued predicting after cancellation")
        } catch is CancellationError {}
        let next = try await engine.predict(request)
        XCTAssertFalse(next.moves.isEmpty)
        await engine.unload()
    }

    func testReloadCancellationAndIndependentConcurrentRequests() async throws {
        let engine = OtterEngine()
        let first = OtterRequest()
        let second = OtterRequest(moves: ["e2e4"])
        try await engine.prepare()
        try await engine.prepare()
        let loaded = await engine.isLoaded
        XCTAssertTrue(loaded)
        let expected = try await engine.predict(first).moves
        let expectedBlack = try await engine.predict(second).moves
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await engine.predict(first)
        }
        do {
            _ = try await task.value
            XCTFail("Expected cancellation")
        } catch is CancellationError {}

        try await withThrowingTaskGroup(of: (Bool, [OtterMove]).self) { group in
            for index in 0..<12 {
                let white = index.isMultiple(of: 2)
                group.addTask {
                    (white, try await engine.predict(white ? first : second).moves)
                }
            }
            for try await (white, moves) in group {
                XCTAssertEqual(moves, white ? expected : expectedBlack)
            }
        }
        for _ in 0..<3 {
            await engine.unload()
            await engine.unload()
            let unloaded = await engine.isLoaded
            XCTAssertFalse(unloaded)
            let reloaded = try await engine.predict(first)
            XCTAssertEqual(reloaded.moves, expected)
        }
        let forced = try await engine.predict(OtterRequest(initialFEN: "8/8/8/8/8/3k4/8/4K2r w - - 1 50"))
        XCTAssertEqual(try forced.sample().uci, "e1f2")
        XCTAssertEqual(try forced.sample().probability, 1)
        await engine.unload()
    }
}
