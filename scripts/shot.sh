#!/bin/bash
# shot.sh <out.png>: capture the SE's screen through CWRemote (no USB needed) and copy it here.
set -euo pipefail
. "$(dirname "$0")/se.sh"
ssh "${K[@]}" "$R" 'rm -f /var/mobile/Library/cw-shot.png; /usr/local/bin/cwpost com.clickwheel.shot; for i in 1 2 3 4 5 6 7 8 9 10; do [ -s /var/mobile/Library/cw-shot.png ] && break; sleep 0.3; done; test -s /var/mobile/Library/cw-shot.png'
scp -q "${K[@]}" "$R:/var/mobile/Library/cw-shot.png" "$1"
