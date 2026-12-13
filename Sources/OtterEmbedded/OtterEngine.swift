import Foundation

/// An offline, actor-isolated Otter session. Reuse one engine across moves.
public actor OtterEngine {
    /// Byte count of the supported FP16 file, not the session's working set.
    public static let modelSize = 30_880_660
    /// Digest of the only network accepted by this version of the engine.
    public static let modelSHA256 = "d9067fafb23f13f12eb92683ca412eda6e6b8ea3b09f3fb9b504404871014536"

    private let modelURL: URL
    private var runtime: Runtime?

    /// No file access or allocation of a session until preparation or first prediction.
    public init(modelURL: URL) {
        self.modelURL = modelURL
    }

    /// Whether this actor currently owns a ready inference session.
    public var isLoaded: Bool { runtime != nil }

    /// Verify and warm the model once. Safe to call again after unloading.
    public func prepare() throws {
        _ = try session()
    }

    /// Drop the native session. Later requests reload it on demand.
    public func unload() {
        runtime = nil
    }

    /// Return the legal policy at temperature 1. No moves are made on the caller's board.
    ///
    /// Cancel the calling task to discard a queued or in-flight prediction. A native
    /// inference that has already started finishes before this actor accepts other work.
    public func predict(_ request: OtterRequest) throws -> OtterPrediction {
        try Task.checkCancellation()
        let input = try EncodedPosition(request)
        let logits = try session().logits(input)
        try Task.checkCancellation()
        return try OtterPrediction(legal: input.legal, logits: logits)
    }

    private func session() throws -> Runtime {
        try Task.checkCancellation()
        if let runtime { return runtime }
        _ = try Vocabulary.bundled.get()
        let loaded = try Runtime(modelURL: modelURL)
        try Task.checkCancellation()
        runtime = loaded
        return loaded
    }
}
