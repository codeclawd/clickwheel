#!/bin/bash
# check_symbols.sh <Clickwheel binary>: does every Swift-library symbol the app imports exist on the SE's iOS 13?
# Xcode 27's SDK can bind overlay functions that iOS 13 lacks (e.g. DispatchWorkItem { }); the app then aborts the
# first time that code runs, long after launch looks fine. This asks the phone's own dlsym for each import.
set -euo pipefail
SCRIPTS="$(cd "$(dirname "$0")" && pwd)"
BIN="$1"; OUT="$SCRIPTS/../app/build"; mkdir -p "$OUT"
. "$SCRIPTS/se.sh"
xcrun dyld_info -fixups "$BIN" 2>/dev/null | grep -E "lazy-bind|  bind " | grep libswift \
  | sed -E 's/.*bind +//; s#^([^/]+)/_?#\1\t#' | sort -u > "$OUT/imports.tsv"
[ -x "$OUT/symcheck" ] || {
  xcrun --sdk iphoneos clang -target arm64-apple-ios13.0 -isysroot "$(xcrun --sdk iphoneos --show-sdk-path)" -O1 \
    "$SCRIPTS/../device/symcheck/symcheck.c" -o "$OUT/symcheck"
  ldid -S"$SCRIPTS/../app/Clickwheel.entitlements" "$OUT/symcheck"; }
# Remove first: iOS kills a re-signed binary written over the old file in place.
ssh "${K[@]}" "$R" 'rm -f /usr/local/bin/symcheck'
scp -q "${K[@]}" "$OUT/symcheck" "$R:/usr/local/bin/symcheck"
scp -q "${K[@]}" "$OUT/imports.tsv" "$R:/var/mobile/Media/imports.tsv"
RES="$(ssh "${K[@]}" "$R" 'chmod 755 /usr/local/bin/symcheck; /usr/local/bin/symcheck /var/mobile/Media/imports.tsv')"
echo "$RES" | tail -1
# Known and safe: CGFloat's descriptor is weak-imported; the "InMetadataState" runtime function is only reached through
# Swift's back-deployment helper (Lyrics, Genius and search decodes ran on the SE with it).
BAD="$(echo "$RES" | grep -E '^(MISSING|NOLIB)' | grep -v -E 'CGFloatVMn|swift_getTypeByMangledNameInContextInMetadataState' || true)"
[ -z "$BAD" ] || { echo "Missing on the SE's iOS 13:"; echo "$BAD"; exit 1; }
echo "symbols ok"
