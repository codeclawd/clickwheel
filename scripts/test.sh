#!/bin/bash
# test.sh: run the app's unit tests on an iOS simulator. No phone needed.
# Xcode 27 rejects deployment targets below 15.0, so the tests build at 15.0. The tests are host-less
# (project.yml compiles the app sources into the test bundle) because the iOS 27 simulator can't launch a
# UIKit app without the UIScene lifecycle. Pick a simulator with SIM_ID, or let this choose the first iPhone.
set -euo pipefail
cd "$(dirname "$0")/../app"
SIM_ID="${SIM_ID:-$(xcrun simctl list devices available | grep -m1 -E '^\s+iPhone' | grep -oE '[0-9A-F-]{36}')}"
xcodegen generate --quiet
mkdir -p build
if xcodebuild test -project Clickwheel.xcodeproj -scheme Clickwheel -destination "id=$SIM_ID" \
     -derivedDataPath build/dd IPHONEOS_DEPLOYMENT_TARGET=15.0 > build/test.log 2>&1; then
  grep -E "Executed [0-9]+ tests" build/test.log | tail -1; echo "TESTS PASSED"
else
  grep -E "error:|failed" build/test.log | head -20; echo "TESTS FAILED (full log: app/build/test.log)"; exit 1
fi
