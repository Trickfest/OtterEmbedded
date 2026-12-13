#!/bin/bash
# Test the same package resources used by client apps. Never stage a test-only model.
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ $# -lt 1 ]]; then echo "Usage: $0 simulator-UDID [...]" >&2; exit 2; fi
configuration=${OTTER_TEST_CONFIGURATION:-Debug}
case "$configuration" in
    Debug|Release) ;;
    *) echo "OTTER_TEST_CONFIGURATION must be Debug or Release." >&2; exit 2 ;;
esac
mkdir -p .build
results=$(mktemp -d .build/simulator.XXXXXXXX)
for device in "$@"; do
    [[ "$device" =~ ^[a-fA-F0-9-]+$ ]] || { echo "Expected a simulator UDID" >&2; exit 2; }
    result="$results/$device.xcresult"
    echo "Testing $configuration on simulator $device"
    xcodebuild -scheme OtterEmbedded-Package -configuration "$configuration" \
        -destination "platform=iOS Simulator,id=$device" \
        -derivedDataPath .build/xcode \
        -clonedSourcePackagesDirPath .build/xcode/SourcePackages \
        -resultBundlePath "$result" -parallel-testing-enabled NO -quiet ENABLE_TESTABILITY=YES test
    summary=$(xcrun xcresulttool get test-results summary --path "$result")
    passed=$(plutil -extract passedTests raw -o - - <<< "$summary")
    skipped=$(plutil -extract skippedTests raw -o - - <<< "$summary")
    echo "Passed: $passed; skipped: $skipped; result: $result"
    [[ "$passed" -gt 0 && "$skipped" -eq 0 ]] || exit 1
done
