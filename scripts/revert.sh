#!/bin/bash
# One-command revert: restore every file backed up on 2026-11-03 before Clickwheel, remove what Clickwheel added, respring.
set -euo pipefail
IP="${SE_IP:-192.168.1.189}"
ssh -i "${SE_KEY:-$HOME/.ssh/id_ed25519}" "root@$IP" 'set -e
B=/var/root/backup-2026-11-03-clickwheel; P=/var/mobile/Library/Preferences; SB=/var/mobile/Library/SpringBoard
test -f $B/SpringBoard/IconState.plist && test -f $B/Preferences/com.apple.springboard.plist && test -f $B/Preferences/com.apple.Accessibility.plist
killall -9 cfprefsd || true
cp -p $B/Preferences/*.plist $P/
cp -p $B/SpringBoard/* $SB/
rm -rf /Library/Themes/Clickwheel.theme /Library/MobileSubstrate/DynamicLibraries/CWRemote.dylib /Library/MobileSubstrate/DynamicLibraries/CWRemote.plist /Library/MobileSubstrate/DynamicLibraries/ZZClickwheelStatic.dylib /Library/MobileSubstrate/DynamicLibraries/ZZClickwheelStatic.plist /usr/local/bin/cwpost /usr/local/bin/setwall /var/mobile/Media/clickwheel-wallpaper.jpg
killall -9 cfprefsd || true
sbreload
echo reverted'
