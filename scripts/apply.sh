#!/bin/bash
# Apply the Clickwheel "Blue hour" look to the iPhone SE. Revert with scripts/revert.sh.
set -euo pipefail
cd "$(dirname "$0")/.."
IP="${SE_IP:-192.168.1.189}"
K=(-i "${SE_KEY:-$HOME/.ssh/id_ed25519}")
R="root@$IP"
B=/var/root/backup-2026-11-03-clickwheel

ssh "${K[@]}" "$R" "test -f $B/SpringBoard/IconState.plist && test -f $B/Preferences/com.apple.springboard.plist && test -f $B/Preferences/com.apple.Accessibility.plist" \
  || { echo "backup incomplete on phone; refusing to apply"; exit 1; }
python3 theme/build_theme.py
python3 scripts/make_prefs.py
python3 scripts/make_wallpaper.py

# Theme + helper binaries. Remove before copying: iOS kills a re-signed binary overwritten in place.
ssh "${K[@]}" "$R" 'rm -rf /Library/Themes/Clickwheel.theme /Library/MobileSubstrate/DynamicLibraries/CWRemote.dylib /Library/MobileSubstrate/DynamicLibraries/CWRemote.plist /Library/MobileSubstrate/DynamicLibraries/ZZClickwheelStatic.dylib /Library/MobileSubstrate/DynamicLibraries/ZZClickwheelStatic.plist /usr/local/bin/cwpost; mkdir -p /var/mobile/Media/cw'
scp -q "${K[@]}" -r theme/Clickwheel.theme "$R:/Library/Themes/"
scp -q "${K[@]}" tools/CWRemote.dylib tools/CWRemote.plist tools/ZZClickwheelStatic.dylib tools/ZZClickwheelStatic.plist "$R:/Library/MobileSubstrate/DynamicLibraries/"
scp -q "${K[@]}" tools/cwpost "$R:/usr/local/bin/cwpost"
scp -q "${K[@]}" build/phone/*.plist build/phone/LockBackground.cpbitmap build/phone/LockBackgroundThumbnail.jpg "$R:/var/mobile/Media/cw/"

ssh "${K[@]}" "$R" 'set -e
S=/var/mobile/Media/cw; P=/var/mobile/Library/Preferences; SB=/var/mobile/Library/SpringBoard
chown -R root:wheel /Library/Themes/Clickwheel.theme /Library/MobileSubstrate/DynamicLibraries/CWRemote.dylib /Library/MobileSubstrate/DynamicLibraries/CWRemote.plist /Library/MobileSubstrate/DynamicLibraries/ZZClickwheelStatic.dylib /Library/MobileSubstrate/DynamicLibraries/ZZClickwheelStatic.plist
chmod 755 /usr/local/bin/cwpost
killall -9 cfprefsd || true
cp $S/com.spark.snowboardprefs.plist $S/me.lau.AtriaPrefs.plist $S/com.apple.springboard.plist $S/com.apple.Accessibility.plist $P/
cp $S/IconState.plist $SB/IconState.plist
for f in LockBackground LockBackgrounddark OriginalLockBackground OriginalLockBackgrounddark; do cp $S/LockBackground.cpbitmap $SB/$f.cpbitmap; done
cp $S/LockBackgroundThumbnail.jpg $SB/LockBackgroundThumbnail.jpg; cp $S/LockBackgroundThumbnail.jpg $SB/LockBackgroundThumbnaildark.jpg
chown mobile:mobile $P/com.spark.snowboardprefs.plist $P/me.lau.AtriaPrefs.plist $P/com.apple.springboard.plist $P/com.apple.Accessibility.plist $SB/IconState.plist $SB/*Background*
chmod 600 $SB/*.cpbitmap
rm -rf $S
killall -9 cfprefsd || true
sbreload
echo applied'
