# Changelog

## Unreleased

## 1.0.1 — 2026-12-14

- Fix a Swift 6.2 compilation error in the memory-pressure handler. The
  handler still releases the model on memory pressure without retaining
  an idle engine.
- Link the hosted API reference and add live Swift Package Index compatibility
  badges to the README.

## 1.0.0 — 2026-12-13

- Add an offline Apple-platform Swift library for Otter human move prediction.
  Support standard chess FEN, legal replay, 20-ply conditioning, 11 independent
  rating bands per side, time context and seeded temperature sampling.
- Bundle the verified FP16 model and its MIT notice with SwiftPM. Use
  `OtterEngine()` without a download or app-side setup. Retain the explicit
  local URL initializer and verify size and SHA-256 for both paths.
- Support cancellation, unloading, automatic memory-pressure cleanup and
  reuse between requests. Run inference tests by default on every checkout.
- Provide a command-line smoke/soak tool, independent reference fixtures,
  Debug and Release checks on Mac and simulators, DocC guidance and
  source attribution.
