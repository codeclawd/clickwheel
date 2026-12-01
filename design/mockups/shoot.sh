#!/bin/bash
# Render every mockup HTML to a 640x1136 PNG (320x568 pt @2x) with Playwright's cached headless Chromium.
set -euo pipefail
cd "$(dirname "$0")"
CH="$HOME/Library/Caches/ms-playwright/chromium_headless_shell-1243/chrome-headless-shell-mac-arm64/chrome-headless-shell"
mkdir -p png
for f in html/*.html; do
  n=$(basename "$f" .html)
  "$CH" --headless --disable-gpu --hide-scrollbars --force-device-scale-factor=2 --window-size=320,568 \
    --allow-file-access-from-files --screenshot="$PWD/png/$n.png" "file://$PWD/$f" >/dev/null 2>&1
done
ls png | wc -l
