#!/bin/bash
# Real-model gate. Supply explicit iPhone and iPad simulator UDIDs for mobile tests.
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ $# -ne 0 && $# -ne 2 ]]; then
    echo "Usage: $0 [iphone-simulator-udid ipad-simulator-udid]" >&2
    exit 2
fi
export OTTER_TEST_MODEL="$PWD/Resources/Models/model_fp16.onnx"
[[ -f "$OTTER_TEST_MODEL" ]] || {
    echo "No model. Run Scripts/download-model.sh first, or swift test for model-free tests." >&2
    exit 1
}
Scripts/download-model.sh
swift package dump-package >/dev/null
swift package resolve --disable-keychain --disable-netrc
swift build --disable-automatic-resolution
swift test --disable-automatic-resolution
swift test --disable-automatic-resolution -c release
swift run -c release --disable-automatic-resolution otter-smoke --seed 42 e2e4
swift run -c release --disable-automatic-resolution otter-smoke --soak 11 --plies 180
Scripts/collect-notices.sh
if [[ $# -eq 2 ]]; then
    Scripts/simulator-tests.sh "$@"
else
    echo "Mac checks only. Supply simulator identifiers for the mobile gate."
fi
