# Changelog

## Unreleased

- Add an offline Apple-platform Swift library for Otter human move prediction.
  Support standard chess FEN, legal replay, 20-ply conditioning, 11 independent
  rating bands per side, time context and seeded temperature sampling.
- Verify the external FP16 model at load time. Support cancellation, unloading,
  automatic memory-pressure cleanup and reuse between requests.
- Provide a command-line smoke/soak tool, independent reference fixtures,
  Debug and Release checks on Mac and simulators, DocC guidance and
  source attribution.
