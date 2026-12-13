# Distribution notes

OtterEmbedded's original Swift and C code is [MIT](LICENSE). It does not
incorporate Maia, Stockfish, a Python interpreter or their model files. These
are the dependencies and resources of the **library**:

| Component | Material and notices |
| --- | --- |
| [Otter](https://huggingface.co/peargentlabs/otter-chess) | The [MIT notice](Notices/Otter-LICENSE.txt) accompanies the vocabulary and bundled FP16 model in both the repository and the SwiftPM resource bundle. Retain it with any redistributed copies. |
| [SwiftChessTools](https://github.com/Trickfest/SwiftChessTools) | Only ChessCore is linked. Retain its MIT license and [upstream notices](https://github.com/Trickfest/SwiftChessTools/blob/v1.5.0/NOTICE.md), including ChessKit. No ChessUI piece artwork is bundled. |
| [Microsoft ONNX Runtime](https://github.com/microsoft/onnxruntime/tree/v1.24.2) | Retain Microsoft's MIT license and the full ThirdPartyNotices.txt from the exact XCFramework. In particular, supply the [Eigen source information](Notices/Eigen-SOURCE.txt) with the MPL terms. |

## If you distribute a binary

1. [Resolve the public dependencies](Docs/Validation.md#clean-checkout),
   then run `Scripts/collect-notices.sh`. It assembles
   seven files from this checkout and the resolved dependency sources in a
   new ignored directory. It does not upload or modify a surrounding project.
2. Include these notices in an accessible part of the app or other distribution.
   Check your own resolved versions and include corresponding source information
   for any changes. The [MPL FAQ](https://www.mozilla.org/en-US/MPL/2.0/FAQ/)
   explains the file-level requirements. The package does not relicense the
   dependencies or represent that every transitive component is MIT.
3. Check the actual archive, including runtime embedding, signing and privacy
   manifests. The iOS library is static; the macOS library is dynamic. Do not
   ship the developer download script, Python comparison environment, reference
   weights or test fixtures.

The Python comparison uses independent developer-only tools. They are not
SwiftPM dependencies. See [provenance](Docs/Provenance.md) for pins and hashes.
