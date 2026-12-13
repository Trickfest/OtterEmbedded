# OtterEmbedded maintenance guidance

Read [Contributing](CONTRIBUTING.md), [Validation](Docs/Validation.md) and
[Maintenance](Docs/Maintenance.md) before working on this package.

- Keep the SwiftPM product self-contained. Resolve public ChessCore and
  the checksum-pinned ONNX Runtime binary; never require a workspace,
  a personal account in source, or a sibling project.
- The app owns its verified network. Never ship the weights in Git, start a
  download from the library, or change runtime/model pins without updating
  provenance, notices, numerical references and the local validation evidence.
- Use Swift actors for session isolation. Keep native handles and temporary
  buffers internal. Preserve cancellation, legal filtering and the documented
  Arm cache lifetime workaround unless their replacements are verified.
- For code changes run focused tests first, then the local real-model Mac
  and simulator gate as appropriate. Never report skipped model tests as a
  completed live-inference check. Update the Unreleased changelog.
- Treat pushing, making the repository public, tagging/publishing a release
  and submitting it to the Swift Package Index as distinct owner decisions.
