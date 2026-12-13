# OtterEmbedded maintenance guidance

Read [Contributing](CONTRIBUTING.md), [Validation](Docs/Validation.md) and
[Maintenance](Docs/Maintenance.md) before working on this package.

- Keep the SwiftPM product self-contained. Resolve public ChessCore and
  the checksum-pinned ONNX Runtime binary; never require a workspace,
  a personal account in source, or a sibling project.
- Track only the pinned `Resources/Models/model_fp16.onnx` as an ordinary Git
  binary. SwiftPM bundles it and the upstream notice; never stage a second
  copy in test or app resources. Never download from the library. Keep
  reference weights, runtime archives and other models out of Git.
- Update provenance, notices, numerical references and validation evidence
  whenever the model or runtime changes. Keep verification for both the
  default resource and any caller-provided copy.
- Use Swift actors for session isolation. Keep native handles and temporary
  buffers internal. Preserve cancellation, legal filtering and the documented
  Arm cache lifetime workaround unless their replacements are verified.
- For code changes run focused tests first, then the local real-model Mac
  and simulator gate as appropriate. Never report skipped model tests as a
  completed live-inference check. Update the Unreleased changelog.
- Treat pushing, making the repository public, tagging/publishing a release
  and submitting it to the Swift Package Index as distinct owner decisions.
