# Source and model provenance

- [Otter](https://github.com/PeargentLabs/otter-chess/tree/3e1e6c92f04010d3352be1625fe780f6f826aa06)
  by Tarun (Peargent Labs), [MIT notice](../Notices/Otter-LICENSE.txt).
  This package independently implements the external prediction contract; it
  does not run the training repository, Python or a chess engine subprocess.
- [Published model and vocabulary](https://huggingface.co/peargentlabs/otter-chess/tree/eb8dc98b551d2b0744ba45e98fac23cf1af8c629)
  (model card: MIT). `Scripts/download-model.sh` pins this revision and both
  digests. Only `model_fp16.onnx` (30,880,660 bytes) is needed to play.
  `model.safetensors` is solely for the optional PyTorch reference comparison.
- `Policy.txt` contains one UCI move per line, ordered by zero-based policy
  ID in `vocab.json` (Git blob `e33917a03fa1be77f2162e04718b167e922cf7e1`).
  History uses those same IDs plus one, reserving zero for PAD. SHA-256 of
  the UTF-8 LF-delimited file with final newline:
  `626c9838e5ebd41bbc84d4b7d54a37c5dcc6a0da921d144e735ae27bbf5f8a90`.
  Preserve the Otter notice when distributing the vocabulary or weights.
