import COtterRuntime
import Foundation

/// The only handle shared across isolation domains. ORT explicitly supports
/// RunOptionsSetTerminate from another thread. ARC keeps it alive until both
/// the cancellation handler and synchronous call have returned.
final class RunToken: @unchecked Sendable {
    fileprivate let handle: OpaquePointer

    init() throws {
        guard let handle = otter_new_run() else { throw OtterError.runtime("Cannot create run options") }
        self.handle = handle
    }

    func cancel() { otter_cancel(handle) }
    deinit { otter_free_run(handle) }
}

/// Single owner of the native session. Never escapes the isolating OtterEngine actor.
final class Runtime {
    private let handle: OpaquePointer

    init(modelURL: URL) throws {
        guard modelURL.isFileURL,
              let attributes = try? FileManager.default.attributesOfItem(atPath: modelURL.path),
              attributes[.type] as? FileAttributeType == .typeRegular,
              let size = attributes[.size] as? NSNumber else {
            throw OtterError.modelUnavailable
        }
        guard size.intValue == OtterEngine.modelSize else { throw OtterError.modelMismatch }
        guard let bytes = try? Data(contentsOf: modelURL) else { throw OtterError.modelUnavailable }
        guard bytes.count == OtterEngine.modelSize, bytes.sha256 == OtterEngine.modelSHA256 else {
            throw OtterError.modelMismatch
        }
        try Task.checkCancellation()
        var message = [CChar](repeating: 0, count: 1024)
        let capacity = message.count
        guard let session = bytes.withUnsafeBytes({ buffer in
            otter_open(buffer.baseAddress, buffer.count, &message, capacity)
        }) else { throw Self.error(message) }
        handle = session
    }

    deinit { otter_close(handle) }

    func logits(_ input: EncodedPosition, token: RunToken) throws -> [Double] {
        var board = input.board
        var history = input.history
        var mask = input.mask
        var clock = input.clock
        guard board.count == 1152, history.count == 20, mask.count == 20, clock.count == 2 else {
            throw OtterError.runtime("Unexpected input shape")
        }
        var output = [UInt16](repeating: 0, count: Vocabulary.count)
        var message = [CChar](repeating: 0, count: 1024)
        let capacity = message.count
        guard otter_run(handle, token.handle, &board, &history, &mask, input.active, input.opponent,
                        input.timeControl, &clock, &output, &message, capacity) else {
            try Task.checkCancellation()
            throw Self.error(message)
        }
        return output.map { Double(Float16(bitPattern: $0)) }
    }

    private static func error(_ message: [CChar]) -> OtterError {
        .runtime(String(decoding: message.prefix { $0 != 0 }.map(UInt8.init(bitPattern:)), as: UTF8.self))
    }
}
