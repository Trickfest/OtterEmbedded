import Foundation
import OtterEmbedded

let path = CommandLine.arguments.dropFirst().first ?? "Resources/Models/model_fp16.onnx"
let engine = OtterEngine(modelURL: URL(fileURLWithPath: path))
do {
    let policy = try await engine.predict(OtterRequest(moves: Array(CommandLine.arguments.dropFirst(2))))
    for move in policy.moves.prefix(5) {
        print(move.uci, String(format: "%.6f", move.probability))
    }
    await engine.unload()
} catch {
    FileHandle.standardError.write(Data("otter-smoke: \(error.localizedDescription)\n".utf8))
    exit(1)
}
