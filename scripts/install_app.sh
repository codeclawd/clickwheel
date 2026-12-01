#!/bin/bash
# install_app.sh [remote]: build Clickwheel (Release, arm64), ldid-sign, install to /Applications on the SE, uicache.
# "remote" adds the verification-only Darwin-notification remote (-D CW_REMOTE).
# SE_ROUTE=tailnet installs over Tailscale when the SE is away from home (see se.sh).
set -euo pipefail
SCRIPTS="$(cd "$(dirname "$0")" && pwd)"
cd "$SCRIPTS/../app"
FLAGS=""; [ "${1:-}" = "remote" ] && FLAGS="SWIFT_ACTIVE_COMPILATION_CONDITIONS=CW_REMOTE"
xcodegen generate --quiet
mkdir -p build
# Xcode 27 refuses a deployment target below 15.0. The SE runs iOS 13, so ask for 15.0 and pin the compiler and
# linker back to iOS 13 (the binary's minos stays 13.0; check with `vtool -show-build`).
xcodebuild -project Clickwheel.xcodeproj -scheme Clickwheel -configuration Release -sdk iphoneos -destination "generic/platform=iOS" \
  -derivedDataPath build/dd CODE_SIGNING_ALLOWED=NO ARCHS=arm64 IPHONEOS_DEPLOYMENT_TARGET=15.0 \
  OTHER_SWIFT_FLAGS="-target arm64-apple-ios13.0" OTHER_LDFLAGS="-target arm64-apple-ios13.0" $FLAGS build > build/device.log 2>&1 || { grep -E "error:" build/device.log | head; exit 1; }
"$SCRIPTS/check_symbols.sh" build/dd/Build/Products/Release-iphoneos/Clickwheel.app/Clickwheel
rm -rf build/ipa && mkdir -p build/ipa/Payload && cp -R build/dd/Build/Products/Release-iphoneos/Clickwheel.app build/ipa/Payload/
ldid -SClickwheel.entitlements build/ipa/Payload/Clickwheel.app/Clickwheel
. "$SCRIPTS/se.sh"
# Remove first: iOS kills a re-signed binary written over the old file in place.
ssh "${K[@]}" "$R" 'for p in $(ps -axo pid=,comm= | grep "/Applications/Clickwheel.app/Clickwheel" | grep -v grep | cut -c1-6); do kill $p; done; rm -rf /Applications/Clickwheel.app'
scp -q -r "${K[@]}" build/ipa/Payload/Clickwheel.app "$R:/Applications/"
ssh "${K[@]}" "$R" 'chown -R root:wheel /Applications/Clickwheel.app && uicache -p /Applications/Clickwheel.app && echo installed'
