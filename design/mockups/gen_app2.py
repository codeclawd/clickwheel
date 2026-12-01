#!/usr/bin/env python3
"""Clickwheel app, round 2 (owner: "big screen but it looks ugly, not a well designed minimalistic, not bloated,
yet all the functionality of a normal music player").
Anchored on Mobbin references: SoundCloud Albums + Spotify Queue (rows), MD Vinyl (pill bar, restraint),
Apple Music (cover shelves). One system font, one ink, no accent, no gradients, no dividers.
Screens: genius (home), album, now playing, queue. 320x568 pt, real covers.
"""
import json, pathlib, re, html as H

ROOT = pathlib.Path(__file__).resolve().parent
ICON = ROOT.parent / "icons" / "phosphor"
OUT = ROOT / "html"
SONGS = json.loads((ROOT.parent / "mock-assets" / "app" / "songs.json").read_text())
for s in SONGS:
    s["file"] = "../../mock-assets/app/" + pathlib.Path(s["file"]).name


def ic(name, weight="regular", size=22, color="currentColor", extra=""):
    f = ICON / (f"{name}-{weight}.svg" if weight != "regular" else f"{name}-regular.svg")
    if not f.exists():
        f = ICON / f"{name}.svg"
    svg = f.read_text()
    return re.sub(r"<svg ", f'<svg width="{size}" height="{size}" style="color:{color};display:block;{extra}" ', svg, count=1)


def t(sec):
    sec = int(sec or 0)
    return f"{sec // 60}:{sec % 60:02d}"


CSS = """*{margin:0;padding:0;box-sizing:border-box}
html,body{width:320px;height:568px;overflow:hidden}
body{background:#121214;color:#f4f4f5;font-family:-apple-system,"SF Pro Text",system-ui,sans-serif;-webkit-font-smoothing:antialiased;position:relative}
.sb{height:20px;display:flex;justify-content:space-between;align-items:center;padding:0 6px;font-size:12px;font-weight:600}
img.c{object-fit:cover;display:block;background:#222}
.h1{font-size:28px;font-weight:700;letter-spacing:-.6px;padding:14px 18px 0}
.sub{font-size:13px;color:#8e8e93;padding:2px 18px 0}
.lbl{font-size:15px;font-weight:600;padding:18px 18px 10px;display:flex;justify-content:space-between;align-items:baseline}
.lbl span{font-size:13px;font-weight:400;color:#8e8e93}
.shelf{display:flex;padding:0 18px;overflow:hidden}
.card{width:126px;margin-right:12px;flex:none}
.card img{width:126px;height:126px;border-radius:6px}
.card .t{font-size:13px;margin-top:7px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.card .a{font-size:12px;color:#8e8e93;margin-top:1px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.row{display:flex;align-items:center;height:60px;padding:0 10px 0 18px}
.row img{width:44px;height:44px;border-radius:4px;margin-right:12px;flex:none}
.row .n{width:22px;font-size:14px;color:#8e8e93;flex:none}
.row .tx{flex:1;min-width:0}
.row .t{font-size:15px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.row .a{font-size:13px;color:#8e8e93;margin-top:2px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.row .more{width:36px;height:36px;display:flex;align-items:center;justify-content:center;color:#8e8e93}
.row.on .t{color:#fff;font-weight:600}
.mini{position:absolute;left:10px;right:10px;bottom:64px;height:52px;border-radius:12px;background:#232326;display:flex;align-items:center;padding:0 6px 0 6px;box-shadow:0 8px 24px rgba(0,0,0,.45)}
.mini img{width:40px;height:40px;border-radius:6px;margin-right:10px}
.mini .tx{flex:1;min-width:0}.mini .t{font-size:14px;font-weight:600;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.mini .a{font-size:12px;color:#8e8e93;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.mini .b{width:40px;height:40px;display:flex;align-items:center;justify-content:center}
.mini .bar{position:absolute;left:12px;right:12px;bottom:3px;height:2px;border-radius:1px;background:rgba(255,255,255,.12)}
.mini .bar i{display:block;width:34%;height:2px;border-radius:1px;background:#f4f4f5}
.tabs{position:absolute;left:50%;bottom:12px;transform:translateX(-50%);height:44px;padding:0 6px;border-radius:22px;background:#232326;display:flex;align-items:center;box-shadow:0 8px 24px rgba(0,0,0,.45)}
.tabs div{width:56px;height:36px;display:flex;align-items:center;justify-content:center;color:#8e8e93;border-radius:18px}
.tabs div.on{color:#f4f4f5;background:#323236}
.top{display:flex;justify-content:space-between;align-items:center;height:44px;padding:0 10px;color:#f4f4f5}
.top .ttl{font-size:13px;color:#8e8e93;text-align:center;flex:1}
.top .b{width:40px;height:40px;display:flex;align-items:center;justify-content:center}
.hero{display:flex;padding:6px 18px 4px;align-items:flex-end}
.hero img{width:120px;height:120px;border-radius:6px;margin-right:14px}
.hero .t{font-size:19px;font-weight:700;letter-spacing:-.3px;line-height:1.2}
.hero .a{font-size:14px;color:#8e8e93;margin-top:4px}
.acts{display:flex;padding:14px 18px 6px}
.pill{height:36px;border-radius:18px;background:#232326;display:flex;align-items:center;justify-content:center;font-size:14px;font-weight:600;flex:1;margin-right:10px}
.pill:last-child{margin-right:0}.pill svg{margin-right:6px}
.art{display:block;width:256px;height:256px;margin:2px auto 0;border-radius:8px;box-shadow:0 18px 40px rgba(0,0,0,.55)}
.meta{display:flex;align-items:center;padding:16px 18px 0}
.meta .tx{flex:1;min-width:0}.meta .t{font-size:19px;font-weight:600;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.meta .a{font-size:15px;color:#8e8e93;margin-top:3px}
.prog{margin:14px 18px 0;height:3px;border-radius:2px;background:rgba(255,255,255,.14);position:relative}
.prog i{position:absolute;left:0;top:0;height:3px;width:34%;border-radius:2px;background:#f4f4f5}
.prog b{position:absolute;left:34%;top:-4px;width:11px;height:11px;margin-left:-5px;border-radius:50%;background:#f4f4f5}
.tm{display:flex;justify-content:space-between;margin:8px 18px 0;font-size:11px;color:#8e8e93;font-variant-numeric:tabular-nums}
.ctl{display:flex;justify-content:space-between;align-items:center;padding:6px 44px 0}
.play{width:62px;height:62px;border-radius:50%;background:#f4f4f5;color:#121214;display:flex;align-items:center;justify-content:center}
.util{display:flex;justify-content:space-between;padding:12px 26px 0;color:#8e8e93}
"""


def page(body, cls=""):
    return (f'<!doctype html><html><head><meta charset="utf-8"><style>{CSS}</style></head><body class="{cls}">'
            f'<div class="sb"><span>No SIM</span><span>9:41 AM</span><span>100%</span></div>{body}</body></html>')


def mini(s):
    return (f'<div class="mini"><img class="c" src="{s["file"]}"><div class="tx"><div class="t">{H.escape(s["title"])}</div>'
            f'<div class="a">{H.escape(s["artist"])}</div></div><div class="b">{ic("pause", "fill", 22)}</div>'
            f'<div class="b">{ic("skip-forward", "fill", 20)}</div><div class="bar"><i></i></div></div>')


def tabs(on):
    items = [("house-simple", "genius"), ("magnifying-glass", "search"), ("books", "library")]
    return '<div class="tabs">' + "".join(f'<div class="{"on" if k == on else ""}">{ic(n, "fill" if k == on else "regular", 21)}</div>' for n, k in items) + "</div>"


def cards(items):
    return '<div class="shelf">' + "".join(f'<div class="card"><img class="c" src="{s["file"]}"><div class="t">{H.escape(s["title"])}</div><div class="a">{H.escape(s["artist"])}</div></div>' for s in items) + "</div>"


def genius():
    return page(f'<div class="h1">Genius</div><div class="sub">Built from what you play</div>'
                f'<div class="lbl">Genius Mix <span>Play all</span></div>{cards(SONGS[:3])}'
                f'<div class="lbl">Because you played Shabang <span>See all</span></div>{cards(SONGS[3:6])}'
                f'{mini(SONGS[1])}{tabs("genius")}')


def album():
    s0 = SONGS[0]
    rows = "".join(f'<div class="row{" on" if i == 1 else ""}"><div class="n">{i + 1}</div><div class="tx"><div class="t">{H.escape(s["title"])}</div>'
                   f'<div class="a">{H.escape(s["artist"])} · {t(s["duration"])}</div></div><div class="more">{ic("dots-three", "regular", 20)}</div></div>'
                   for i, s in enumerate(SONGS[:4]))
    return page(f'<div class="top"><div class="b">{ic("caret-left", "regular", 22)}</div><div class="ttl"></div><div class="b">{ic("dots-three", "regular", 22)}</div></div>'
                f'<div class="hero"><img class="c" src="{s0["file"]}"><div><div class="t">Genius Mix</div><div class="a">25 songs · 1 hr 12 min</div></div></div>'
                f'<div class="acts"><div class="pill">{ic("play", "fill", 15)}Play</div><div class="pill">{ic("shuffle", "regular", 16)}Shuffle</div></div>'
                f'{rows}{mini(SONGS[1])}{tabs("genius")}')


def now():
    s = SONGS[1]
    return page(f'<div class="top"><div class="b">{ic("caret-down", "regular", 22)}</div><div class="ttl">Genius Mix</div><div class="b">{ic("dots-three", "regular", 22)}</div></div>'
                f'<img class="c art" src="{s["file"]}">'
                f'<div class="meta"><div class="tx"><div class="t">{H.escape(s["title"])}</div><div class="a">{H.escape(s["artist"])}</div></div>{ic("heart", "regular", 24)}</div>'
                f'<div class="prog"><i></i><b></b></div><div class="tm"><span>1:21</span><span>-{t((s["duration"] or 237) - 81)}</span></div>'
                f'<div class="ctl">{ic("skip-back", "fill", 30)}<div class="play">{ic("pause", "fill", 28)}</div>{ic("skip-forward", "fill", 30)}</div>'
                f'<div class="util">{ic("shuffle", "regular", 20)}{ic("repeat", "regular", 20)}{ic("list", "regular", 20)}</div>')


def queue():
    s = SONGS[1]
    rows = "".join(f'<div class="row"><img class="c" src="{x["file"]}"><div class="tx"><div class="t">{H.escape(x["title"])}</div>'
                   f'<div class="a">{H.escape(x["artist"])}</div></div><div class="more">{ic("list", "regular", 18)}</div></div>' for x in SONGS[2:8])
    return page(f'<div class="top"><div class="b">{ic("caret-down", "regular", 22)}</div><div class="ttl">Up next</div><div class="b"></div></div>'
                f'<div class="row on"><img class="c" src="{s["file"]}"><div class="tx"><div class="t">{H.escape(s["title"])}</div><div class="a">{H.escape(s["artist"])}</div></div></div>'
                f'<div class="lbl">Playing next <span>from Genius Mix</span></div>{rows}')


if __name__ == "__main__":
    pages = {"appB2-genius": genius(), "appB2-album": album(), "appB2-np": now(), "appB2-queue": queue()}
    for k, v in pages.items():
        (OUT / f"{k}.html").write_text(v)
    print(len(pages), "screens")
