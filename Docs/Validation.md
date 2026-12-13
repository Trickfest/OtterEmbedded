# Validation

Run commands from a checkout on an Apple silicon Mac with full Xcode selected.
SwiftPM resolves the public ChessCore source and the checksummed Apple
runtime on first build. No Python is required to use or test the package.

## Clean, model-free checkout

```sh
swift package dump-package
swift package resolve --disable-keychain --disable-netrc
swift build --disable-automatic-resolution
swift test --disable-automatic-resolution
swift build -c release --disable-automatic-resolution
```

The two resolve flags avoid a possible macOS Keychain prompt for the public
runtime download. They affect only this command, not your Git credentials.
To also bypass the shared dependency cache, add `--disable-dependency-cache`.

Four tests intentionally skip without the FP16 file: native reference,
native cancellation, cancellation recovery and reload/concurrency. Board
planes, history, legal vocabularies, sampling, model rejection and rule
endings must still run. A missing asset must never produce a fake move.

## Real-model validation

```sh
Scripts/download-model.sh
Scripts/validate.sh
xcrun simctl list devices available
```

For the complete mobile pass, run `Scripts/validate.sh IPHONE_UDID IPAD_UDID`
instead of the Mac-only invocation. To repeat just the simulators, use
`Scripts/simulator-tests.sh IPHONE_UDID IPAD_UDID`. Use two distinct iOS
simulators. Debug is the default. To check optimized builds run
`OTTER_TEST_CONFIGURATION=Release Scripts/simulator-tests.sh IPHONE_UDID IPAD_UDID`.
The script hard-links the verified model into the test fixtures
for the run, refuses to overwrite existing files, removes only its link
on exit, and checks for skipped tests in each result bundle. No model is
added to the library product. Do not run overlapping fixture-staging jobs.

The Mac script runs both configurations, checks a sample move and runs 11
games across all rating bands using temperatures 0.8, 1.0 and 1.2. For a
longer stability check:

```sh
swift run -c release otter-smoke --soak 55 --plies 180
```

Verify legal sets, normalization and application of every sampled move.
The CLI reports model load, time per prediction including history replay,
and sampled process resident memory in MiB. A ply cap is not a draw.
Check memory across many games; the allocator need not return all pages on
unload. Measure physical app performance again after integration.

## Independent numerical comparison (optional)

The checked-in reference file is generated, not hand-edited. To recompute
it in an isolated Python 3.12 environment on Apple silicon:

```sh
python3.12 -m venv .build/oracle
.build/oracle/bin/python -m pip install --only-binary=:all: -r Scripts/reference-requirements.txt
Scripts/download-model.sh
Scripts/download-model.sh reference
.build/oracle/bin/python Scripts/reference.py
```

This checks the checked-in file, including the entire vocabulary, using
the published Python encoder, PyTorch weights and ONNX CPU runtime.
Use `--write` only for reviewed regeneration. The Swift suite compares
all 552 legal probabilities across 28 positions. Legal IDs and board
features must be exact, the top move must match, individual probability
error must be at most 0.001 against both backends, and total variation
from the full-precision policy must stay below 0.002 per position.
Small differences in half-precision arithmetic are expected across CPU
kernels. Do not use these tolerances to conceal orientation or mask errors.
