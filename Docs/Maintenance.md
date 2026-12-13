# Maintenance and release

## Runtime and model changes

Keep the SwiftPM binary checksum, source lockfile and [model provenance](Provenance.md)
current. Verify both upstream licenses and the exact files. Update checksums
in Swift, the developer scripts and the reference tool together. Derive
`Policy.txt` by sorting the upstream JSON `policy` keys numerically by ID,
one move per line with LF endings. Check every history ID, both model inputs
and the output axes before regenerating the comparison fixture.

Track just `Resources/Models/model_fp16.onnx` as a normal Git binary. Use
`Scripts/download-model.sh fp16` only to check the pinned file or restore a
missing copy from upstream. It refuses to replace a mismatched file.
Do not add an LFS pointer, FP32 weights or a second app/test copy. Keep the
upstream notice alongside the network in the SwiftPM resource bundle.

The pinned FP16 network expects floating-point tensors in binary16, not
Float32. We request the policy head only. Basic graph optimization is
intentional: with ONNX Runtime 1.24.2, extended layer-normalization fusion
failed to initialize this network, and disabling all optimization exposed
a type error. Retest instead of assuming a future default is safe.

The Arm [KleidiAI convolution kernel](https://github.com/microsoft/onnxruntime/blob/v1.24.2/onnxruntime/core/mlas/lib/kleidiai/convolve_kleidiai.cpp#L457-L521)
retains input-dependent pointer tables in thread-local storage. Reloading
the session does not clear a long-lived caller's cache. The C bridge joins
one short-lived worker per inference, bounding that storage while retaining
the model. Keep buffers alive through the join. Before simplifying this on
a runtime upgrade, rerun the 55-game soak and compare resident memory and
latency. Keep cancellation scoped to each run, never the entire session.

## Release checklist

1. Check the diff, license/notice collection, platform minimums, public
   dependency URLs, privacy considerations and changelog. Use a fresh
   clone to run the full [validation procedure](Validation.md). Verify
   `git cat-file -s HEAD:Resources/Models/model_fp16.onnx` matches the
   documented byte count and the SHA-256 matches [provenance](Provenance.md).
   Check that the package archive includes the model and the Otter notice.
2. Build the reference and both guides with Xcode Product > Build
   Documentation or `xcodebuild -scheme OtterEmbedded -destination 'platform=macOS,arch=arm64' docbuild`.
   Validate `.spi.yml` against [SPIManifest](https://github.com/SwiftPackageIndex/SPIManifest).
   Test a consumer using the repository URL and reviewed revision.
3. Treat public visibility, a release tag and index submission as separate
   approvals. For the first release, after approval make the repository
   public and verify a signed-out checkout. Update the changelog, tag
   `1.0.0` and publish release notes. The source archive already contains
   the pinned model; do not attach additional weights or the runtime ZIP.
   Recheck dependency resolution at the tag.
4. Only after publication and release, [submit the public package](https://swiftpackageindex.com/add-a-package).
   Check the resulting listing, Apple platform builds, API links and guides.
   Distinguish submitted, indexed and documentation available. Do not claim
   support for Intel Macs or untested platforms. Avoid documentation-only tags.
