# Play an opening

Build a reply to 1.e4, then adjust how predictable the reply should be.

## 1. Include the network

Run `Scripts/download-model.sh` from the package checkout on the development
Mac. Add `Resources/Models/model_fp16.onnx` to the **app target's** Copy
Bundle Resources. Never use a path into a developer checkout at runtime.

```swift
import Foundation
import OtterEmbedded

func makeOpponent() async throws -> OtterEngine {
    guard let url = Bundle.main.url(forResource: "model_fp16", withExtension: "onnx") else {
        throw OtterError.modelUnavailable
    }
    let engine = OtterEngine(modelURL: url)
    try await engine.prepare()
    return engine
}
```

## 2. Ask for a reply

The starting position defaults to the standard board. Use UCI coordinates,
not SAN text. After White plays `e2e4`, the active rating is Black's.
Omit the opponent rating to match the active rating automatically.

```swift
let engine = try await makeOpponent()
let request = OtterRequest(moves: ["e2e4"], activeRating: .r1600, opponentRating: .r1400)
let prediction = try await engine.predict(request)
for move in prediction.moves.prefix(3) {
    print(move.uci, move.probability)
}
```

## 3. Pick a move

```swift
let reply = try prediction.sample(temperature: 1.0)
print("Black plays", reply.uci)
```

Use 0.8 for a narrower spread, 1.2 for more variety, or read
`prediction.moves.first` for the top prediction. Supply a per-move `seed`
in tests. Sampling only reweights legal moves; no inference repeats.

Append the selected move and the next human move to the game's move list
before predicting again. Replay always starts at the **initial** FEN.
To omit history as a model feature without losing legal replay, set
`useHistory: false`. If only the current FEN is available, supply it as
`initialFEN` with an empty list; earlier repetitions are then unknown.
