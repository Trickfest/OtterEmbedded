# Source and model provenance

- [Otter](https://github.com/PeargentLabs/otter-chess/tree/3e1e6c92f04010d3352be1625fe780f6f826aa06)
  by Tarun (Peargent Labs), [MIT notice](../Notices/Otter-LICENSE.txt).
  This package independently implements the external prediction contract; it
  does not run the training repository, Python or a chess engine subprocess.
- [Published model and vocabulary](https://huggingface.co/peargentlabs/otter-chess/tree/eb8dc98b551d2b0744ba45e98fac23cf1af8c629)
  (model card: MIT). The original, unmodified
  `Resources/Models/model_fp16.onnx` (30,880,660 bytes) is tracked directly in
  Git and copied into the SwiftPM resource bundle with the Otter MIT notice.
  No model fetch or conversion is part of a build. `Scripts/download-model.sh`
  pins this revision and both digests for maintenance and reference checks.
  `model.safetensors` is solely for the optional PyTorch comparison and is
  neither tracked nor bundled.
- `Policy.txt` contains one UCI move per line, ordered by zero-based policy
  ID in `vocab.json` (Git blob `e33917a03fa1be77f2162e04718b167e922cf7e1`).
  History uses those same IDs plus one, reserving zero for PAD. SHA-256 of
  the UTF-8 LF-delimited file with final newline:
  `626c9838e5ebd41bbc84d4b7d54a37c5dcc6a0da921d144e735ae27bbf5f8a90`.
  Preserve the Otter notice when distributing the vocabulary or weights.

## Reproduction inputs

| File | SHA-256 |
| --- | --- |
| `model_fp16.onnx` | `d9067fafb23f13f12eb92683ca412eda6e6b8ea3b09f3fb9b504404871014536` |
| `model.safetensors` | `53dc65068c88e298de5abe3dfd93141ea1e3bf795961a686f239b5574804757d` |
| Original `vocab.json` | `546e33e893e492aba0b9d844f948fead658b5c342a583f4cb4b8a5c4c2ff0e98` |
| Apple runtime ZIP | `99d4d32b79e4c951a45e322e3c4c5eb08171d9b0199b68dd5c0d4c11a9e32c1d` |
| Microsoft NuGet input | `782564d3d68e87269ea1812cc94710ad06fe014faf093f01a6f89d0bd58719d3` |

The [Apple artifact](https://github.com/Trickfest/ONNXRuntimeAppleArtifacts/releases/tag/v1.24.2)
is repackaged from Microsoft.ML.OnnxRuntime 1.24.2. Its receipt and upstream
notices are in the XCFramework. The historical receipt filename does not
indicate a dependency on another chess engine. The only Swift source
dependency is [SwiftChessTools 1.5.0](https://github.com/Trickfest/SwiftChessTools/tree/782a52d28e833cfb3471352cafc5c9d3841fd6ec),
resolved at `782a52d28e833cfb3471352cafc5c9d3841fd6ec` in Package.resolved.
Applications can resolve compatible 1.x releases; verify their own lockfile.

The [comparison tool](../Scripts/reference.py) checks every history and
policy ID against the published Python package before computing references.
It uses the upstream encoder and model directly so that it can start at a
custom FEN with Black to move. See [validation](Validation.md) and the
[distribution checklist](../THIRD_PARTY.md).
