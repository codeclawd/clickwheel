#!/usr/bin/env python3
"""Round 2 (owner 2026-11-03: "boring"; wants dark, chill, music-player feel, simple first-iPhone modern).

D Late Night, E Graphite, F Album. Home + lock (with the built-in iOS 13 Now Playing card, approximated).
Reuses gen.py helpers; same Phosphor icons, same 320x568 canvas.
"""
import json
import gen
from gen import MAP, svg, glyph, status, OUT, ROOT

ALB = {a["title"]: a for a in json.loads((ROOT / "mock-assets" / "albums.json").read_text())}

CSS2 = """
.tile{position:absolute;width:60px;height:60px;border-radius:13.5px;
      background:linear-gradient(180deg,#2B2B2F 0%,#1B1B1E 100%);
      box-shadow:inset 0 1px 0 rgba(255,255,255,.09),inset 0 -1px 0 rgba(0,0,0,.4),0 1px 2px rgba(0,0,0,.5);
      display:flex;align-items:center;justify-content:center}
.tile .g{width:28px;height:28px;color:#ECE7DE}
.dockbar{position:absolute;left:0;right:0;bottom:0;height:96px;background:rgba(40,40,44,.38);
         -webkit-backdrop-filter:blur(30px) saturate(1.2);backdrop-filter:blur(30px) saturate(1.2)}
.np{position:absolute;left:8px;right:8px;top:206px;border-radius:13px;padding:12px 14px 14px;
    background:rgba(28,28,30,.55);-webkit-backdrop-filter:blur(24px);backdrop-filter:blur(24px);color:#fff}
.np .top{display:flex;align-items:center}
.np .art{width:52px;height:52px;border-radius:5px;background-size:cover;flex:none;margin-right:12px}
.np .t{font-size:15px;font-weight:600;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.np .a{font-size:15px;opacity:.6;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;margin-top:1px}
.np .bar{height:3px;border-radius:2px;background:rgba(255,255,255,.25);margin:16px 0 5px;position:relative}
.np .bar i{position:absolute;left:0;top:0;bottom:0;width:38%;background:rgba(255,255,255,.85);border-radius:2px}
.np .times{display:flex;justify-content:space-between;font-size:11px;opacity:.55;font-variant-numeric:tabular-nums}
.np .ctl{display:flex;justify-content:space-around;align-items:center;margin:10px 30px 12px}
.np .ctl .sb{width:30px;height:30px;color:#fff}
.np .ctl .big{width:38px;height:38px}
.np .vol{display:flex;align-items:center}
.np .vol .sb{width:15px;height:15px;opacity:.6;color:#fff}
.np .vol .line{flex:1;height:3px;border-radius:2px;background:rgba(255,255,255,.25);margin:0 8px;position:relative}
.np .vol .line i{position:absolute;left:0;top:0;bottom:0;width:62%;background:rgba(255,255,255,.85);border-radius:2px}
"""

DIRS2 = {
    "D": dict(bg="url(../../wallpapers/late-night.jpg)", ink="#EFE8DC", sb="#FFFFFF", lk="#FFFFFF", lbl="#EFE8DC",
              gs="28px", fbg="rgba(255,255,255,.08)"),
    "E": dict(bg="url(../../wallpapers/graphite.jpg)", ink="#ECE7DE", sb="#FFFFFF", lk="#FFFFFF", lbl="#A9A59E",
              gs="28px", fbg="rgba(255,255,255,.08)"),
    "F": dict(bg="url(../../mock-assets/album-sos.jpg)", ink="#FFFFFF", sb="#FFFFFF", lk="#FFFFFF", lbl="#FFFFFF",
              gs="28px", fbg="rgba(255,255,255,.12)"),
}


def page2(d, body):
    v = DIRS2[d]
    css = gen.BASE_CSS + CSS2 + (f":root{{--bg:{v['bg']};--ink:{v['ink']};--sb:{v['sb']};--lk:{v['lk']};"
                                 f"--lbl:{v['lbl']};--gs:{v['gs']};--fbg:{v['fbg']}}}")
    return f'<!doctype html><html><head><meta charset="utf-8"><style>{css}</style></head><body>{body}</body></html>'


def tiles(bundles, top, labels=True, pitch_x=76, pitch_y=88, side=16):
    out = []
    for i, b in enumerate(bundles):
        x, y = side + (i % 4) * pitch_x, top + (i // 4) * pitch_y
        out.append(f'<div class="tile" style="left:{x}px;top:{y}px">{svg(b)}</div>')
        if labels:
            out.append(f'<div class="lbl" style="left:{x - 8}px;top:{y + 63}px">{MAP[b][1]}</div>')
    return "".join(out)


def np_card(cover, title, artist, el="1:32", rem="-2:41"):
    return (f'<div class="np"><div class="top"><div class="art" style="background-image:url({cover})"></div>'
            f'<div style="min-width:0"><div class="t">{title}</div><div class="a">{artist}</div></div></div>'
            f'<div class="bar"><i></i></div><div class="times"><span>{el}</span><span>{rem}</span></div>'
            f'<div class="ctl">{glyph("skip-back-fill")}'
            f'{glyph("pause-fill").replace(chr(34)+"sb"+chr(34), chr(34)+"sb big"+chr(34))}'
            f'{glyph("skip-forward-fill")}</div>'
            f'<div class="vol">{glyph("speaker-none-fill")}<div class="line"><i></i></div>{glyph("speaker-high-fill")}</div></div>')


def lock2(cover, title, artist):
    return (status(lock=True) + '<div class="lock-time" style="top:52px">1:55</div>'
            '<div class="lock-date" style="top:142px">Tuesday, November 3</div>'
            + np_card(cover, title, artist) + '<div class="lock-foot">Press home to open</div>')


def dock(apps, cls="dockbar"):
    n = len(apps)
    side = (320 - (n * 60 + (n - 1) * 16)) // 2
    return f'<div class="{cls}"></div>' + gen.grid(apps, top=568 - 78, pitch_x=76, side=side)


def build():
    files = {}
    p1 = ["com.apple.mobilephone", "com.apple.MobileSMS", "com.apple.mobilesafari", "com.apple.camera",
          "com.apple.mobileslideshow", "com.apple.podcasts", "com.apple.mobilenotes", "com.apple.mobiletimer",
          "com.apple.weather", "com.apple.Maps", "com.apple.mobilemail", "com.apple.Preferences"]
    track = lambda alb, i: (ALB[alb]["tracks"][i]["title"], ALB[alb]["artists"][0])
    cov = lambda f: f"../../mock-assets/{f}"
    # D Late Night: glyphs on the scrimmed black, no labels, Music alone in the dock.
    files["D-home"] = page2("D", status() + gen.grid(p1, top=46, pitch_x=68, pitch_y=76, side=28) +
                            dock(["com.apple.Music"]))
    t, a = track("Punisher", 1)
    files["D-lock"] = page2("D", lock2(cov("big-Punisher.jpg"), t, a))
    # E Graphite: dark graphite tiles with a soft top edge, small grey labels, 4-app dock.
    d4 = ["com.apple.mobilephone", "com.apple.MobileSMS", "com.apple.mobilesafari", "com.apple.Music"]
    e1 = [b for b in p1 if b not in d4] + ["com.apple.mobilecal", "com.apple.reminders", "com.apple.DocumentsApp"]
    files["E-home"] = page2("E", status() + tiles(e1, top=30) + '<div class="dockbar"></div>' +
                            "".join(f'<div class="tile" style="left:{16 + i * 76}px;top:{568 - 78}px">{svg(b)}</div>'
                                    for i, b in enumerate(d4)))
    t, a = track("Blonde", 3)
    files["E-lock"] = page2("E", lock2(cov("big-Blonde.jpg"), t, a))
    # F Album: the cover is the wallpaper; 8 glyphs low, the figure stays clear.
    files["F-home"] = page2("F", status() + gen.grid(["com.apple.camera", "com.apple.mobileslideshow", "com.apple.Maps", "com.apple.Preferences"], top=568 - 96 - 84, pitch_x=68, pitch_y=72, side=28) +
                            dock(["com.apple.mobilephone", "com.apple.MobileSMS", "com.apple.Music"]))
    t, a = track("SOS", 0)
    files["F-lock"] = page2("F", lock2(cov("big-SOS.jpg"), t, a))
    for k, html in files.items():
        (OUT / f"{k}.html").write_text(html)
    print(len(files), "screens")


if __name__ == "__main__":
    build()
