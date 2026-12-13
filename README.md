# OtterEmbedded

Predict likely **human chess moves**, offline, in a Swift app. Give Otter
a standard chess position, game history and player strengths. Get a ranked
distribution over legal moves or sample a plausible reply. This is a move
predictor, not a position evaluator.

**Development version.** Swift tools 6.2+, iOS/iPadOS 26+ and Apple silicon
macOS 26+. The [runtime artifact](https://github.com/Trickfest/ONNXRuntimeAppleArtifacts/releases/tag/v1.24.2)
supports arm64 devices, arm64/x86_64 iOS simulators and arm64 Macs.
There is no Intel macOS runtime slice.

## Try it on a Mac

```sh
git clone https://github.com/Trickfest/OtterEmbedded.git
cd OtterEmbedded
swift package resolve --disable-keychain --disable-netrc
swift build
swift test
Scripts/download-model.sh
swift run -c release otter-smoke --active 1600 --opponent 1400 --seed 42 e2e4
```

The first build resolves public dependencies; no model is required to
compile. Four integration tests skip until you opt into real-model testing.
The script provisions and verifies the official 30,880,660-byte Otter FP16
network at `Resources/Models/model_fp16.onnx`. It never runs in the library.
Use `Scripts/validate.sh` to run the model tests and automated games.

## Add the library to an app

Add this repository in Xcode using its reviewed revision and link only the
**OtterEmbedded** product. Copy the verified `model_fp16.onnx` into your
app's resources, not the Swift package. Include the [notices](THIRD_PARTY.md)
in any binary distribution.

```swift
import Foundation
import OtterEmbedded

func replyToE4() async throws -> String {
    guard let url = Bundle.main.url(forResource: "model_fp16", withExtension: "onnx") else {
        throw OtterError.modelUnavailable
    }
    let engine = OtterEngine(modelURL: url)
    let request = OtterRequest(moves: ["e2e4"], activeRating: .r1600, opponentRating: .r1400)
    let prediction = try await engine.predict(request)
    return try prediction.sample().uci
}
```

Reuse the engine for successive turns. Prediction is asynchronous, local
and cancellable. `await engine.unload()` releases its session. Pass a starting
FEN **before** the moves, or the current FEN alone. Use standard UCI moves
(`e1g1` for White castling short, `a7a8q` for promotion). Invalid history
is rejected, and ended games throw `OtterError.gameOver`.

By default both ratings are 1600–1699; an omitted opponent rating follows
the active player. The 11 trained bands run from below 1100 to 2000+.
The latest 20 plies condition the model, with a simulated 10+0 context at
50% time remaining. This starts no timer. Sample at 1.0 for normal variety,
0.8 for more predictable moves, or 1.2 for more variety. The top prediction
is not necessarily the best chess move.

## Documentation

- [Play an opening](Sources/OtterEmbedded/OtterEmbedded.docc/PlayAnOpening.md)
  and [manage sessions](Sources/OtterEmbedded/OtterEmbedded.docc/ManageSessions.md)
- [Validation and reference checks](Docs/Validation.md)
- [Source and model identity](Docs/Provenance.md) · [Third-party notices](THIRD_PARTY.md)
- [Contributing](CONTRIBUTING.md) · [Maintenance](Docs/Maintenance.md) · [Changelog](CHANGELOG.md)

[MIT](LICENSE) for the package. Thanks to [Peargent Labs](https://github.com/PeargentLabs/otter-chess)
for Otter, [SwiftChessTools](https://github.com/Trickfest/SwiftChessTools)
for ChessCore and Microsoft for [ONNX Runtime](https://onnxruntime.ai/).
