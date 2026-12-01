#!/usr/bin/env python3
"""Make the Blue hour wallpaper in SpringBoard's own format and the matching SpringBoard prefs.

- design/wallpapers/g-rain-1392.png: the approved grain field at the stock 1392x1392 wallpaper size
  (same recipe as the mockup's g-rain.jpg: blur, colour 0.62, brightness 0.62, vignette 0.55, grain 9).
- build/phone/LockBackground.cpbitmap: raw BGRA pixels + the 144-byte trailer copied from the backed-up
  original (colour space, scale, size fields); size must equal the original's.
- build/phone/com.apple.springboard.plist: the backed-up prefs with the wallpaper hash removed so
  SpringBoard accepts the new file (verified 2026-11-03: home screen loads it; lock screen still black).
"""
import pathlib, plistlib
import numpy as np
from PIL import Image, ImageFilter, ImageEnhance

ROOT = pathlib.Path(__file__).resolve().parent.parent
BK = ROOT / "device/backup/backup-2026-11-03-clickwheel"
OUT = ROOT / "build/phone"
OUT.mkdir(parents=True, exist_ok=True)
S = 1392

rng = np.random.default_rng(7)
im = Image.open(ROOT / "design/wallpapers/src/rain-window.jpg").convert("RGB")
W, H = im.size
side = min(W, H)
im = im.crop(((W - side) // 2, (H - side) // 2, (W + side) // 2, (H + side) // 2)).resize((S, S), Image.LANCZOS)
im = im.filter(ImageFilter.GaussianBlur(30 * S / 640))
im = ImageEnhance.Brightness(ImageEnhance.Color(im).enhance(0.62)).enhance(0.62)
a = np.asarray(im).astype(np.float32)
yy, xx = np.mgrid[0:S, 0:S]
r = np.sqrt(((xx - S / 2) / (S * 0.62)) ** 2 + ((yy - S / 2) / (S * 0.62)) ** 2)
a *= (1 - 0.55 * np.clip(r - 0.35, 0, 1))[..., None]
a = np.clip(a + rng.normal(0, 9, (S, S, 1)), 0, 255).astype(np.uint8)
img = Image.fromarray(a)
img.save(ROOT / "design/wallpapers/g-rain-1392.png")

orig = (BK / "SpringBoard/LockBackground.cpbitmap").read_bytes()
trailer = orig[S * S * 4:]
assert len(trailer) == 144, len(trailer)
data = img.convert("RGBA").tobytes("raw", "BGRA") + trailer
assert len(data) == len(orig)
(OUT / "LockBackground.cpbitmap").write_bytes(data)
img.resize((S // 4, S // 4)).save(OUT / "LockBackgroundThumbnail.jpg", quality=85)

sb = plistlib.load(open(BK / "Preferences/com.apple.springboard.plist", "rb"))
for key in ("SBHomeScreenWallpapers", "SBLockScreenWallpapers"):
    for style in sb.get(key, {}):
        sb[key][style].pop("SBWallpaperImageHashDataKey", None)
        sb[key][style]["SBWallpaperNameKey"] = "Blue hour"
        sb[key][style]["SBWallpaperParallaxFactorKey"] = 0.0
plistlib.dump(sb, open(OUT / "com.apple.springboard.plist", "wb"), fmt=plistlib.FMT_BINARY)
print("wallpaper + springboard prefs written")
