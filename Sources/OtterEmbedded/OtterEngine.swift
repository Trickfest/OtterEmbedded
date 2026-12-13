import Dispatch
import Foundation

/// An offline, actor-isolated Otter session. Reuse one engine across moves.
public actor OtterEngine {
    /// Byte count of the supported FP16 file, not the session's working set.
    public static let modelSize = 30_880_660
    /// Digest of the only network accepted by this version of the engine.
    public static let modelSHA256 = "d9067fafb23f13f12eb92683ca412eda6e6b8ea3b09f3fb9b504404871014536"

    private let modelURL: URL
    private var runtime: Runtime?
    private var pressure: DispatchSourceMemoryPressure?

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

    /// Drop the native session. The engine also calls this automatically for
    /// system memory pressure. Later requests reload it on demand.
    public func unload() {
        runtime = nil
    }

    isolated deinit {
        pressure?.cancel()
    }

    /// Return the legal policy at temperature 1. No moves are made on the caller's board.
    ///
    /// Cancel the calling task to interrupt a queued or in-flight prediction.
    /// An interrupted prediction never reuses its stop flag for another request.
    public func predict(_ request: OtterRequest) async throws -> OtterPrediction {
        try Task.checkCancellation()
        let input = try EncodedPosition(request)
        let token = try RunToken()
        return try await withTaskCancellationHandler {
            let logits = try session().logits(input, token: token)
            try Task.checkCancellation()
            return try OtterPrediction(legal: input.legal, logits: logits)
        } onCancel: {
            token.cancel()
        }
    }

    private func session() throws -> Runtime {
        try Task.checkCancellation()
        if let runtime { return runtime }
        _ = try Vocabulary.bundled.get()
        let loaded = try Runtime(modelURL: modelURL)
        try Task.checkCancellation()
        if pressure == nil {
            let source = DispatchSource.makeMemoryPressureSource(eventMask: [.warning, .critical])
            source.setEventHandler { [weak self] in
                Task { await self?.unload() }
            }
            pressure = source
            source.activate()
        }
        runtime = loaded
        return loaded
    }
}
