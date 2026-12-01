#!/bin/bash
# Renders docs/hero.png (1600x900 at 2x) from hero.html with headless Chrome.
set -euo pipefail
cd "$(dirname "$0")"
CHROME="${CHROME:-/Applications/Google Chrome.app/Contents/MacOS/Google Chrome}"
"$CHROME" --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=2 \
  --window-size=1600,900 --virtual-time-budget=4000 --allow-file-access-from-files \
  --screenshot="$PWD/../hero.png" "file://$PWD/hero.html" 2>/dev/null
sips -g pixelWidth -g pixelHeight ../hero.png | tail -2
