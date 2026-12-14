# OtterEmbedded

[![Swift versions](https://img.shields.io/endpoint?url=https%3A%2F%2Fswiftpackageindex.com%2Fapi%2Fpackages%2FTrickfest%2FOtterEmbedded%2Fbadge%3Ftype%3Dswift-versions)](https://swiftpackageindex.com/Trickfest/OtterEmbedded) [![Supported platforms](https://img.shields.io/endpoint?url=https%3A%2F%2Fswiftpackageindex.com%2Fapi%2Fpackages%2FTrickfest%2FOtterEmbedded%2Fbadge%3Ftype%3Dplatforms)](https://swiftpackageindex.com/Trickfest/OtterEmbedded)

Predict likely **human chess moves**, offline, in a Swift app. Give Otter
a standard chess position, game history and player strengths. Get a ranked
distribution over legal moves or sample a plausible reply. This is a move
predictor, not a position evaluator.

**Version 1.0.1.** Swift tools 6.2+, iOS/iPadOS 26+ and Apple silicon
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
swift run -c release otter-smoke --active 1600 --opponent 1400 --seed 42 e2e4
```

The official [FP16 network](Docs/Provenance.md) (30,880,660 bytes) is part
of the Git checkout. No Git LFS, separate model download or Python setup
is needed. SwiftPM resolves the public dependencies on first build.
`swift test` includes real inference; `Scripts/validate.sh` also plays
automated games.

## Add the library to an app

In Xcode, add `https://github.com/Trickfest/OtterEmbedded.git` starting at
version `1.0.1` and select the **OtterEmbedded** library. In a Swift package,
add this entry to your package's dependencies:

```swift
.package(url: "https://github.com/Trickfest/OtterEmbedded.git", from: "1.0.1")
```

Then add `.product(name: "OtterEmbedded", package: "OtterEmbedded")` to
your target's dependencies. SwiftPM includes the network, vocabulary and
Otter license in the package resource bundle. Do not copy the model into
your app a second time. Include the [notices](THIRD_PARTY.md) in any binary
distribution.

```swift
import OtterEmbedded

func replyToE4() async throws -> String {
    let engine = OtterEngine()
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

The engine verifies the model's size and SHA-256 before creating each
session. For an explicit local copy, use `OtterEngine(modelURL: url)` or
`otter-smoke --model PATH`. The file must match the pinned model. A bad
override throws an error instead of falling back to the bundle. This option
does not remove the bundled resource. Neither mode downloads anything at runtime.

By default both ratings are 1600–1699; an omitted opponent rating follows
the active player. The 11 trained bands run from below 1100 to 2000+.
The latest 20 plies condition the model, with a simulated 10+0 context at
50% time remaining. This starts no timer. Sample at 1.0 for normal variety,
0.8 for more predictable moves, or 1.2 for more variety. The top prediction
is not necessarily the best chess move.

## Documentation

- [API reference and guides on the Swift Package Index](https://swiftpackageindex.com/Trickfest/OtterEmbedded/documentation/otterembedded)
- [Play an opening](Sources/OtterEmbedded/OtterEmbedded.docc/PlayAnOpening.md)
  and [manage sessions](Sources/OtterEmbedded/OtterEmbedded.docc/ManageSessions.md)
- [Validation and reference checks](Docs/Validation.md)
- [Source and model identity](Docs/Provenance.md) · [Third-party notices](THIRD_PARTY.md)
- [Contributing](CONTRIBUTING.md) · [Maintenance](Docs/Maintenance.md) · [Changelog](CHANGELOG.md)

[MIT](LICENSE) for the package. Thanks to [Peargent Labs](https://github.com/PeargentLabs/otter-chess)
for Otter, [SwiftChessTools](https://github.com/Trickfest/SwiftChessTools)
for ChessCore and Microsoft for [ONNX Runtime](https://onnxruntime.ai/).
