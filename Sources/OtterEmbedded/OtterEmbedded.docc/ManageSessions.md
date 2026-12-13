# Manage sessions

Keep the UI responsive, cancel obsolete predictions, and release memory between games.

## Start once

Keep one ``OtterEngine`` actor per opponent. Load it when play starts with
`try await engine.prepare()` or let the first call load it. File verification
and native inference happen inside the actor. Changing a rating, clock
context, move history or temperature does not require a session reload.

The default initializer looks up the network in the package bundle, not
the app's main bundle. To provide a local copy, use ``OtterEngine/init(modelURL:)``.
Both paths verify the size and SHA-256 on load. An invalid override throws
an error; it never silently selects the bundled file.

## Stop work after undo

Store the task in the caller, cancel it on undo, and only apply a result
to the position it was requested for.

```swift
let pending = Task {
    let policy = try await engine.predict(request)
    try Task.checkCancellation()
    return try policy.sample()
}
// On undo or game dismissal:
pending.cancel()
```

A queued request checks cancellation before loading and during replay.
During a native run, cancellation asks the runtime to terminate that run.
Already-started model setup may finish before cancellation takes effect.
The actor serializes native session access. Treat `CancellationError` as
normal and still check the game revision in the UI before applying a reply.

## Release the model

```swift
await engine.unload()
```

Unloading is safe to repeat. The session also unloads on a system memory
warning or critical event, after current work finishes. A future prediction
can reload the model from the same local file. The library holds no game
history between requests and cannot recover missing application data.

## Handle errors

Handle ``OtterError/gameOver`` as an end of play. A draw claim is up to the
caller; resignation and timeouts are also app decisions. For bad moves,
fix the supplied game history. For file or checksum errors, check the
package resource bundle or the specified local file. Never substitute an
arbitrary move or fetch an unverified replacement.
