#!/bin/bash
# Collect the source package's notices and the exact resolved dependencies' notices.
set -euo pipefail
cd "$(dirname "$0")/.."
runtime=.build/artifacts/otterembedded/onnxruntime/onnxruntime.xcframework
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
