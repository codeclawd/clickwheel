#!/usr/bin/env python3
"""Render the three Clickwheel phone directions as static HTML (320x568 pt).

Icons are Phosphor 2.1.1 (MIT) SVGs inlined from design/icons/phosphor.
shoot.sh turns each HTML into a 640x1136 PNG with headless Chromium.
"""
import json, pathlib, re

ROOT = pathlib.Path(__file__).resolve().parent.parent
ICON = ROOT / "icons" / "phosphor"
OUT = pathlib.Path(__file__).resolve().parent / "html"
OUT.mkdir(exist_ok=True)
MAP = json.loads((ROOT / "icons" / "map.json").read_text())

PAGE1 = ["com.apple.mobilephone", "com.apple.MobileSMS", "com.apple.mobilemail", "com.apple.mobilesafari",
         "com.apple.Music", "com.apple.podcasts", "com.apple.camera", "com.apple.mobileslideshow",
         "com.apple.mobilecal", "com.apple.mobiletimer", "com.apple.weather", "com.apple.Maps",
         "com.apple.mobilenotes", "com.apple.reminders", "com.apple.DocumentsApp", "com.apple.Preferences"]
PAGE2 = ["com.apple.facetime", "com.apple.MobileAddressBook", "com.apple.AppStore", "com.apple.iBooks",
         "com.apple.news", "com.apple.stocks", "com.apple.tv", "com.apple.Health",
         "com.apple.Home", "com.apple.Passbook", "com.apple.findmy", "com.apple.shortcuts",
         "com.apple.MobileStore", "com.apple.tips", "com.apple.Bridge", "FOLDER"]
FOLDER = ["com.apple.VoiceMemos", "com.apple.compass", "com.apple.measure", "com.apple.calculator",
          "org.coolstar.odyssey.M8HR66Y695", "org.coolstar.SileoStore"]
WORDS1 = ["com.apple.mobilephone", "com.apple.MobileSMS", "com.apple.Music",
          "com.apple.camera", "com.apple.mobileslideshow", "com.apple.Preferences"]


def svg(bundle, weight="light"):
    name = MAP[bundle][0]
    s = (ICON / f"{name}-{weight}.svg").read_text()
    return re.sub(r"<svg ", '<svg class="g" ', s, count=1)


def glyph(name):
    return re.sub(r"<svg ", '<svg class="sb" ', (ICON / f"{name}.svg").read_text(), count=1)


BASE_CSS = """
*{margin:0;padding:0;box-sizing:border-box}
html,body{width:320px;height:568px;overflow:hidden}
body{font-family:system-ui,-apple-system,sans-serif;-webkit-font-smoothing:antialiased;position:relative;
     background:var(--bg);background-size:cover;color:var(--ink)}
.status{position:absolute;top:0;left:0;right:0;height:20px;display:flex;align-items:center;justify-content:space-between;
        padding:0 6px;font-size:12px;font-weight:600;letter-spacing:-.1px;color:var(--sb)}
.status .l,.status .r{display:flex;align-items:center;width:90px}
.status .r{justify-content:flex-end}
.status .sb{width:14px;height:14px;margin-left:4px}
.status .r .sb{width:22px;height:22px}
.cell{position:absolute;width:60px;height:60px;display:flex;align-items:center;justify-content:center}
.cell .g{width:var(--gs);height:var(--gs);color:var(--ink)}
.lbl{position:absolute;width:76px;text-align:center;font-size:11px;letter-spacing:.05px;color:var(--lbl)}
.folder{background:var(--fbg);border-radius:13px;flex-wrap:wrap;padding:9px;justify-content:space-between;align-content:space-between}
.folder .g{width:17px;height:17px}
.lock-time{position:absolute;left:0;right:0;text-align:center;font-family:system-ui,-apple-system,sans-serif;font-weight:200;
           font-size:84px;letter-spacing:-1px;line-height:1;color:var(--lk)}
.lock-date{position:absolute;left:0;right:0;text-align:center;font-size:19px;font-weight:400;color:var(--lk)}
.lock-foot{position:absolute;left:0;right:0;bottom:22px;text-align:center;font-size:15px;color:var(--lk);opacity:.85}
.word{position:absolute;font-family:system-ui,-apple-system,sans-serif;font-weight:300;letter-spacing:-.2px;color:var(--ink)}
.dock{position:absolute;left:0;right:0;bottom:0;height:96px;background:rgba(255,255,255,.28);
      -webkit-backdrop-filter:blur(30px);backdrop-filter:blur(30px)}
.dots{position:absolute;left:0;right:0;text-align:center;font-size:0}
.dots i{display:inline-block;width:7px;height:7px;border-radius:50%;margin:0 4px;background:var(--ink);opacity:.25}
.dots i.on{opacity:.8}
"""

DIRS = {
    "A": dict(title="Paper", bg="url(../../wallpapers/paper.png)", ink="#1C1D1F", sb="#1C1D1F", lk="#1C1D1F",
              lbl="#1C1D1F", gs="29px", fbg="rgba(28,29,31,.06)", labels=False, dock=False),
    "B": dict(title="Words", bg="url(../../wallpapers/ink.png)", ink="#E8E8E4", sb="#E8E8E4", lk="#E8E8E4",
              lbl="#E8E8E4", gs="29px", fbg="rgba(255,255,255,.07)", labels=False, dock=False),
    "C": dict(title="Dusk", bg="url(../../wallpapers/dusk.jpg)", ink="#25304A", sb="#25304A", lk="#25304A",
              lbl="#25304A", gs="28px", fbg="rgba(255,255,255,.35)", labels=True, dock=True),
}


def status(lock=False, time="1:55 AM"):
    mid = "" if lock else time
    return (f'<div class="status"><div class="l">No SIM{glyph("wifi-high-fill")}</div>'
            f'<div class="m">{mid}</div><div class="r">{glyph("battery-full-fill")}</div></div>')


def grid(bundles, top, pitch_x=68, pitch_y=72, side=28, labels=False):
    out = []
    for i, b in enumerate(bundles):
        col, row = i % 4, i // 4
        x, y = side + col * pitch_x, top + row * pitch_y
        if b == "FOLDER":
            inner = "".join(svg(f) for f in FOLDER[:4])
            out.append(f'<div class="cell folder" style="left:{x}px;top:{y}px">{inner}</div>')
            name = "Utilities"
        else:
            out.append(f'<div class="cell" style="left:{x}px;top:{y}px">{svg(b)}</div>')
            name = MAP[b][1]
        if labels:
            out.append(f'<div class="lbl" style="left:{x - 8}px;top:{y + 63}px">{name}</div>')
    return "".join(out)


def page(d, body):
    v = DIRS[d]
    css = BASE_CSS + (f":root{{--bg:{v['bg']};--ink:{v['ink']};--sb:{v['sb']};--lk:{v['lk']};--lbl:{v['lbl']};"
                      f"--gs:{v['gs']};--fbg:{v['fbg']}}}")
    return f'<!doctype html><html><head><meta charset="utf-8"><style>{css}</style></head><body>{body}</body></html>'


def lock(d):
    return status(lock=True) + ('<div class="lock-time" style="top:62px">1:55</div>'
                                '<div class="lock-date" style="top:152px">Tuesday, November 3</div>'
                                '<div class="lock-foot">Press home to open</div>')


def build():
    files = {}
    # A Paper: 16 glyphs, no labels, no dock, grid sits low with open space above.
    files["A-home"] = page("A", status() + grid(PAGE1, top=232))
    files["A-page2"] = page("A", status() + grid(PAGE2, top=160))
    files["A-lock"] = page("A", lock("A"))
    # B Words: the app name is the icon; one left column on page 1.
    w = "".join(f'<div class="word" style="left:34px;top:{150 + i * 56}px;font-size:24px">{MAP[b][1]}</div>'
                for i, b in enumerate(WORDS1))
    files["B-home"] = page("B", status() + w)
    rest = [b for b in PAGE1 + PAGE2 if b not in WORDS1 and b != "FOLDER"] + FOLDER
    w2 = "".join(f'<div class="word" style="left:{26 + (i % 3) * 100}px;top:{64 + (i // 3) * 40}px;font-size:15px;font-weight:400;opacity:.9">{MAP[b][1]}</div>'
                 for i, b in enumerate(rest))
    files["B-page2"] = page("B", status() + w2)
    files["B-lock"] = page("B", lock("B"))
    # C Dusk: photo, 12 labelled glyphs at top, stock dock, figure visible on the horizon.
    dock_apps = ["com.apple.mobilephone", "com.apple.MobileSMS", "com.apple.mobilesafari", "com.apple.Music"]
    p1 = [b for b in PAGE1 if b not in dock_apps][:12]
    files["C-home"] = page("C", status() + grid(p1, top=30, pitch_x=76, pitch_y=88, side=16, labels=True)
                           + '<div class="dock"></div>' + grid(dock_apps, top=568 - 78, pitch_x=76, side=16))
    files["C-lock"] = page("C", lock("C"))
    files["C-page2"] = page("C", status() + grid([b for b in PAGE1 if b not in dock_apps][12:] + PAGE2, top=30,
                                                 pitch_x=76, pitch_y=88, side=16, labels=True)
                            + '<div class="dock"></div>' + grid(dock_apps, top=568 - 78, pitch_x=76, side=16))
    for k, html in files.items():
        (OUT / f"{k}.html").write_text(html)
    print(len(files), "screens")


if __name__ == "__main__":
    build()
