# Contributing to OtterEmbedded

Keep the library independent of app code and other chess engines. Keep
ChessCore as the authority for standard chess, use UCI coordinates at the
boundary and keep Python and downloading out of production code.

- Start with `swift test`. For any prediction, lifecycle or packaging change,
  run [the real-model gate](Docs/Validation.md) on Mac and iPhone/iPad
  simulators. Recheck independent numerical parity for model or encoder work.
- Preserve public API documentation and examples. Add focused regressions and
  summarize user-facing changes under Unreleased in [CHANGELOG.md](CHANGELOG.md).
- The only tracked model is `Resources/Models/model_fp16.onnx`, an ordinary
  Git binary. Do not commit other weights, runtime archives, user paths,
  credentials, session logs, generated documentation archives or app data.
  Keep reference data small, reproducible and free of user games.
- Describe behavior changes, tests and any untested platforms when requesting
  review. Local results are authoritative; no hosted CI account is required.

See [maintenance](Docs/Maintenance.md) before updating model or runtime pins.
Contributions are accepted under the [MIT license](LICENSE).
