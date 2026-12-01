#!/usr/bin/env python3
"""Clickwheel app redesign mockups (owner 2026-11-03: the word-list app is unusable, no cover art,
"nothing like the OG iPod"). Two directions at 320x568 pt, real covers from the owner's tapedeck feed.
A Classic: iPod classic screen on top, touch click wheel below.  B Big screen: iPod logic, touch-first.
"""
import json, pathlib, html as H

ROOT = pathlib.Path(__file__).resolve().parent
ASSETS = ROOT.parent / "mock-assets" / "app"
OUT = ROOT / "html"
SONGS = json.loads((ASSETS / "songs.json").read_text())
for s in SONGS:
    s["file"] = "../../mock-assets/app/" + pathlib.Path(s["file"]).name


def t(sec):
    sec = int(sec or 0)
    return f"{sec // 60}:{sec % 60:02d}"


BASE = """*{margin:0;padding:0;box-sizing:border-box}html,body{width:320px;height:568px;overflow:hidden;
font-family:"Helvetica Neue",Helvetica,system-ui,sans-serif;-webkit-font-smoothing:antialiased}
.sb{height:20px;display:flex;justify-content:space-between;align-items:center;padding:0 6px;font-size:12px;font-weight:600}
img.c{object-fit:cover;display:block}"""

# ---------- A: Classic ----------
A_CSS = BASE + """
body{background:linear-gradient(180deg,#2a2b2e,#1b1c1e 55%,#141517);color:#fff}
.screen{position:absolute;left:10px;top:26px;width:300px;height:226px;border-radius:6px;overflow:hidden;
 background:#fff;box-shadow:0 0 0 3px #0c0c0d,0 0 0 4px #3a3b3e}
.bar{height:22px;background:linear-gradient(#fdfdfd,#d9dbe0 55%,#c8cad0);border-bottom:1px solid #9a9ca3;
 display:flex;align-items:center;justify-content:center;font:700 13px "Helvetica Neue";color:#222;position:relative}
.bar .bat{position:absolute;right:8px;top:6px;width:20px;height:10px;border:1px solid #444;border-radius:2px;
 background:linear-gradient(90deg,#5ec34a 80%,transparent 80%)}
.bar .play{position:absolute;left:8px;top:6px;width:0;height:0;border-left:9px solid #3a7fd8;border-top:5px solid transparent;border-bottom:5px solid transparent}
.split{display:flex;height:204px}
.menu{width:150px;background:#fff}
.row{height:29px;display:flex;align-items:center;justify-content:space-between;padding:0 8px;font:700 14px "Helvetica Neue";color:#111}
.row .chev{font:700 13px "Helvetica Neue";color:#999}
.row.sel{background:linear-gradient(#5fa4f2,#2f74d6);color:#fff}.row.sel .chev{color:#fff}
.art{flex:1;overflow:hidden;position:relative;border-left:1px solid #ddd}
.art img{width:150px;height:204px}
.list .row{height:34px;padding:0 8px 0 4px;justify-content:flex-start}
.list .row img{width:30px;height:30px;margin-right:7px;border-radius:2px}
.list .row .tx{flex:1;min-width:0}
.list .row .tt{font:700 13px "Helvetica Neue";white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.list .row .ar{font:400 11px "Helvetica Neue";color:#777;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.list .row.sel .ar{color:#dbe8fb}
.np{display:flex;padding:12px 10px 0}
.np img{width:110px;height:110px;box-shadow:0 2px 6px rgba(0,0,0,.35)}
.np .meta{margin-left:12px;min-width:0;padding-top:6px}
.np .m1{font:700 14px "Helvetica Neue";color:#111;line-height:1.25}
.np .m2,.np .m3{font:400 12px "Helvetica Neue";color:#555;margin-top:5px}
.np .of{font:400 11px "Helvetica Neue";color:#777;margin-bottom:6px}
.prog{margin:14px 10px 0;height:9px;border-radius:5px;background:linear-gradient(#e7e8ec,#c9cbd1);border:1px solid #a9abb1;overflow:hidden}
.prog i{display:block;height:100%;width:34%;background:linear-gradient(#8ec0f7,#3b80dc)}
.times{display:flex;justify-content:space-between;margin:3px 10px 0;font:700 11px "Helvetica Neue";color:#333}
.wheel{position:absolute;left:50%;top:278px;width:252px;height:252px;margin-left:-126px;border-radius:50%;
 background:radial-gradient(circle at 50% 35%,#3a3b3f,#242528 60%,#1d1e21);
 box-shadow:inset 0 1px 0 rgba(255,255,255,.08),inset 0 -2px 6px rgba(0,0,0,.5),0 1px 0 rgba(255,255,255,.05)}
.wheel .lab{position:absolute;color:#cfd1d6;font:700 13px "Helvetica Neue";letter-spacing:.5px}
.center{position:absolute;left:50%;top:50%;width:96px;height:96px;margin:-48px 0 0 -48px;border-radius:50%;
 background:radial-gradient(circle at 50% 30%,#3d3e42,#2a2b2e);box-shadow:0 0 0 1px rgba(255,255,255,.06),0 2px 6px rgba(0,0,0,.6)}
.sym{position:absolute;color:#cfd1d6;font:700 15px "Helvetica Neue"}
"""


def wheel():
    return ('<div class="wheel"><div class="lab" style="left:50%;top:22px;transform:translateX(-50%)">MENU</div>'
            '<div class="sym" style="left:24px;top:116px">&#9198;</div><div class="sym" style="right:24px;top:116px">&#9197;</div>'
            '<div class="sym" style="left:50%;bottom:20px;transform:translateX(-50%)">&#9199;</div><div class="center"></div></div>')


def a_page(inner, title, playing=True):
    return (f'<!doctype html><html><head><meta charset="utf-8"><style>{A_CSS}</style></head><body>'
            f'<div class="sb" style="color:#fff"><span>No SIM</span><span>9:41 AM</span><span>100%</span></div>'
            f'<div class="screen"><div class="bar">{"<i class=play></i>" if playing else ""}{H.escape(title)}<i class="bat"></i></div>{inner}</div>'
            f'{wheel()}</body></html>')


def a_menu():
    rows = ["Genius", "Search", "Music", "Likes", "Library", "Now Playing"]
    m = "".join(f'<div class="row{" sel" if i == 0 else ""}"><span>{r}</span><span class="chev">&rsaquo;</span></div>' for i, r in enumerate(rows))
    return a_page(f'<div class="split"><div class="menu">{m}</div><div class="art"><img class="c" src="{SONGS[0]["file"]}"></div></div>', "Clickwheel")


def a_list():
    r = "".join(f'<div class="row{" sel" if i == 1 else ""}"><img class="c" src="{s["file"]}"><div class="tx"><div class="tt">{H.escape(s["title"])}</div>'
                f'<div class="ar">{H.escape(s["artist"])}</div></div></div>' for i, s in enumerate(SONGS[:6]))
    return a_page(f'<div class="list">{r}</div>', "Genius Mix")


def a_np():
    s = SONGS[1]
    return a_page(f'<div class="np"><img class="c" src="{s["file"]}"><div class="meta"><div class="of">2 of 25</div>'
                  f'<div class="m1">{H.escape(s["title"])}</div><div class="m2">{H.escape(s["artist"])}</div>'
                  f'<div class="m3">{H.escape(s["album"] or s["shelf"])}</div></div></div>'
                  f'<div class="prog"><i></i></div><div class="times"><span>1:21</span><span>-{t((s["duration"] or 237) - 81)}</span></div>', "Now Playing")


# ---------- B: Big screen ----------
B_CSS = BASE + """
body{background:#0e0f12;color:#f2f2f4}
.hd{padding:10px 16px 8px;display:flex;align-items:flex-end;justify-content:space-between}
.hd h1{font:700 30px "Helvetica Neue";letter-spacing:-.5px}
.hd .bk{font:500 15px "Helvetica Neue";color:#8ab4ff}
.sec{font:700 13px "Helvetica Neue";color:#8d9099;text-transform:uppercase;letter-spacing:.8px;padding:10px 16px 6px}
.shelf{display:flex;padding:0 16px;overflow:hidden}
.shelf .card{width:112px;margin-right:10px;flex:none}
.shelf img{width:112px;height:112px;border-radius:6px}
.shelf .ct{font:600 12px "Helvetica Neue";margin-top:6px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.shelf .ca{font:400 11px "Helvetica Neue";color:#8d9099;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.r{display:flex;align-items:center;height:64px;padding:0 16px}
.r img{width:48px;height:48px;border-radius:4px;margin-right:12px}
.r .tx{flex:1;min-width:0;border-bottom:1px solid #1f2127;height:64px;display:flex;flex-direction:column;justify-content:center}
.r .tt{font:600 16px "Helvetica Neue";white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.r .ar{font:400 13px "Helvetica Neue";color:#8d9099;margin-top:2px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.r.sel{background:linear-gradient(#5fa4f2,#2f74d6)}.r.sel .ar{color:#dbe8fb}.r.sel .tx{border-color:transparent}
.mini{position:absolute;left:8px;right:8px;bottom:8px;height:60px;border-radius:10px;background:#1c1e23;display:flex;align-items:center;padding:0 10px}
.mini img{width:44px;height:44px;border-radius:4px;margin-right:10px}.mini .tt{font:600 14px "Helvetica Neue"}.mini .ar{font:400 12px "Helvetica Neue";color:#8d9099}
.mini .pp{margin-left:auto;font:700 22px "Helvetica Neue"}
.big{display:block;width:272px;height:272px;margin:14px auto 0;border-radius:8px;box-shadow:0 12px 30px rgba(0,0,0,.5)}
.nt{padding:18px 24px 0}.nt .tt{font:700 20px "Helvetica Neue"}.nt .ar{font:400 15px "Helvetica Neue";color:#8d9099;margin-top:3px}
.bp{margin:16px 24px 0;height:4px;border-radius:2px;background:#2a2d34}.bp i{display:block;height:4px;width:34%;border-radius:2px;background:#f2f2f4}
.bt{display:flex;justify-content:space-between;margin:6px 24px 0;font:500 11px "Helvetica Neue";color:#8d9099}
.ctl{display:flex;justify-content:space-around;align-items:center;margin:14px 48px 0;font:700 30px "Helvetica Neue"}
.ctl .pl{width:64px;height:64px;border-radius:50%;background:#f2f2f4;color:#0e0f12;display:flex;align-items:center;justify-content:center;font-size:26px}
.act{display:flex;justify-content:space-between;margin:16px 24px 0;font:500 14px "Helvetica Neue";color:#8ab4ff}
"""


def b_page(inner):
    return (f'<!doctype html><html><head><meta charset="utf-8"><style>{B_CSS}</style></head><body>'
            f'<div class="sb"><span>No SIM</span><span>9:41 AM</span><span>100%</span></div>{inner}</body></html>')


def b_home():
    cards = "".join(f'<div class="card"><img class="c" src="{s["file"]}"><div class="ct">{H.escape(s["title"])}</div><div class="ca">{H.escape(s["artist"])}</div></div>' for s in SONGS[:4])
    rows = "".join(f'<div class="r"><img class="c" src="{s["file"]}"><div class="tx"><div class="tt">{n}</div><div class="ar">{d}</div></div></div>'
                   for s, n, d in [(SONGS[4], "Search", "songs, albums, artists"), (SONGS[5], "Likes", "your hearts"), (SONGS[6], "Library", "saved to Navidrome")])
    mini = f'<div class="mini"><img class="c" src="{SONGS[1]["file"]}"><div><div class="tt">{H.escape(SONGS[1]["title"])}</div><div class="ar">{H.escape(SONGS[1]["artist"])}</div></div><div class="pp">&#10074;&#10074;</div></div>'
    return b_page(f'<div class="hd"><h1>Genius</h1></div><div class="sec">Genius Mix</div><div class="shelf">{cards}</div>{rows}{mini}')


def b_list():
    rows = "".join(f'<div class="r{" sel" if i == 1 else ""}"><img class="c" src="{s["file"]}"><div class="tx"><div class="tt">{H.escape(s["title"])}</div><div class="ar">{H.escape(s["artist"])} · {t(s["duration"])}</div></div></div>' for i, s in enumerate(SONGS[:6]))
    mini = f'<div class="mini"><img class="c" src="{SONGS[1]["file"]}"><div><div class="tt">{H.escape(SONGS[1]["title"])}</div><div class="ar">{H.escape(SONGS[1]["artist"])}</div></div><div class="pp">&#10074;&#10074;</div></div>'
    return b_page(f'<div class="hd"><h1>Genius Mix</h1><span class="bk">&lsaquo; Genius</span></div>{rows}{mini}')


def b_np():
    s = SONGS[1]
    return b_page(f'<div class="hd" style="padding-top:4px"><span class="bk">&lsaquo; Genius Mix</span><span style="font:500 13px Helvetica Neue;color:#8d9099">2 of 25</span></div>'
                  f'<img class="c big" src="{s["file"]}"><div class="nt"><div class="tt">{H.escape(s["title"])}</div><div class="ar">{H.escape(s["artist"])}</div></div>'
                  f'<div class="bp"><i></i></div><div class="bt"><span>1:21</span><span>-{t((s["duration"] or 237) - 81)}</span></div>'
                  f'<div class="ctl"><span>&#9198;</span><span class="pl">&#10074;&#10074;</span><span>&#9197;</span></div>'
                  f'<div class="act"><span>&#9825; Like</span><span>Save to library</span></div>')


if __name__ == "__main__":
    pages = {"appA-menu": a_menu(), "appA-list": a_list(), "appA-np": a_np(), "appB-home": b_home(), "appB-list": b_list(), "appB-np": b_np()}
    for k, v in pages.items():
        (OUT / f"{k}.html").write_text(v)
    print(len(pages), "app mockups")
