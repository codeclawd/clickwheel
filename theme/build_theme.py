#!/usr/bin/env python3
"""Build Clickwheel.theme (SnowBoard) for direction B "Blue hour".

Each app icon is its name in Newsreader Light, lowercase, left-aligned and vertically centred in a
transparent square. "music" is the one large italic word. Rendered by headless Chromium from the same
font files the mockups use, so the phone shows what the owner picked.
Output: theme/Clickwheel.theme/IconBundles/<bundle>{-large,@2x,@3x}.png and Info.plist.
"""
import json, pathlib, subprocess, plistlib, shutil, sys

ROOT = pathlib.Path(__file__).resolve().parent
DESIGN = ROOT.parent / "design"
MAP = json.loads((DESIGN / "icons" / "map.json").read_text())
OUT = ROOT / "Clickwheel.theme"
ICONS = OUT / "IconBundles"
WORK = ROOT / "_work"
CH = pathlib.Path.home() / "Library/Caches/ms-playwright/chromium_headless_shell-1243/chrome-headless-shell-mac-arm64/chrome-headless-shell"

FRAME = 112          # pt, the icon frame on the phone (Atria scale 112/60)
PX = 360             # output pixels
WORD = 23            # pt
HERO = 36            # pt, "music"
INK = "#EEF1F4"
SHORT = {"iTunes Store": "itunes", "Voice Memos": "memos", "App Store": "app store"}


def html(word, hero):
    size = HERO if hero else WORD
    style = "italic" if hero else "normal"
    return f"""<!doctype html><html><head><meta charset="utf-8">
<link rel="stylesheet" href="{DESIGN}/fonts/google.css">
<style>html,body{{margin:0;width:{FRAME}px;height:{FRAME}px;background:transparent;overflow:hidden}}
.w{{width:{FRAME}px;height:{FRAME}px;display:flex;align-items:center}}
span{{font-family:'Newsreader',serif;font-weight:300;font-style:{style};font-size:{size}px;letter-spacing:-0.01em;
color:{INK};white-space:nowrap;line-height:1;-webkit-font-smoothing:antialiased}}</style></head>
<body><div class="w"><span id="s">{word}</span></div>
<script>document.fonts.ready.then(()=>{{const s=document.getElementById('s');let f=parseFloat(getComputedStyle(s).fontSize);
while(s.scrollWidth>{FRAME - 2}&&f>12){{f-=0.5;s.style.fontSize=f+'px'}}}});</script></body></html>"""


def render(path_html, path_png):
    subprocess.run([str(CH), "--headless", "--disable-gpu", "--hide-scrollbars", "--default-background-color=00000000",
                    f"--force-device-scale-factor={PX / FRAME}", f"--window-size={FRAME},{FRAME}",
                    "--allow-file-access-from-files", "--virtual-time-budget=3000",
                    f"--screenshot={path_png}", f"file://{path_html}"],
                   check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def main():
    from PIL import Image
    shutil.rmtree(OUT, ignore_errors=True)
    ICONS.mkdir(parents=True)
    WORK.mkdir(exist_ok=True)
    for bundle, (_, name) in MAP.items():
        word = SHORT.get(name, name).lower()
        h = WORK / f"{bundle}.html"
        h.write_text(html(word, bundle == "com.ak.clickwheel"))  # the hero word opens Clickwheel
        big = WORK / f"{bundle}.png"
        render(h, big)
        im = Image.open(big).convert("RGBA")
        assert im.size == (PX, PX), (bundle, im.size)
        assert im.getbbox() is not None, f"{bundle}: empty icon"
        # SE is a 2x screen and the frame is 112pt, so 224px is all it ever draws; @3x kept for completeness.
        im.resize((224, 224), Image.LANCZOS).save(ICONS / f"{bundle}-large.png")
        im.resize((224, 224), Image.LANCZOS).save(ICONS / f"{bundle}@2x.png")
        im.resize((336, 336), Image.LANCZOS).save(ICONS / f"{bundle}@3x.png")
    plistlib.dump({"PackageName": "Clickwheel", "ThemeType": "Icons"}, open(OUT / "Info.plist", "wb"))
    n = len(list(ICONS.glob("*.png")))
    print(n, "icon files for", len(MAP), "apps")
    sys.exit(0 if n == len(MAP) * 3 else 1)


if __name__ == "__main__":
    main()
