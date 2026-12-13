#!/bin/bash
# Collect the source package's notices and the exact resolved dependencies' notices.
set -euo pipefail
cd "$(dirname "$0")/.."
# SwiftPM derives the root package identity from the checkout folder name.
# Do not silently collect notices from a stale copy after a directory rename.
shopt -s nullglob
runtimes=(.build/artifacts/*/onnxruntime/onnxruntime.xcframework)
if [[ ${#runtimes[@]} -ne 1 ]]; then
    echo "Expected one resolved ONNX Runtime. Check .build/artifacts and run swift package resolve." >&2
    exit 1
fi
runtime=${runtimes[0]}
chess=.build/checkouts/SwiftChessTools
[[ -f "$runtime/LICENSE" && -f "$chess/NOTICE.md" ]] || {
    echo "Run swift package resolve first." >&2
    exit 1
}
out=$(mktemp -d .build/otter-notices.XXXXXXXX)
cp LICENSE "$out/OtterEmbedded-LICENSE.txt"
cp Notices/Otter-LICENSE.txt "$out/"
cp Notices/Eigen-SOURCE.txt "$out/"
cp "$runtime/LICENSE" "$out/ONNXRuntime-LICENSE.txt"
cp "$runtime/ThirdPartyNotices.txt" "$out/ONNXRuntime-ThirdPartyNotices.txt"
cp "$chess/LICENSE" "$out/SwiftChessTools-LICENSE.txt"
cp "$chess/NOTICE.md" "$out/SwiftChessTools-NOTICE.md"
echo "Notices for review: $out"
shasum -a 256 "$out"/*
