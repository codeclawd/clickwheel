#!/usr/bin/env python3
"""Round 3 (owner 2026-11-03): the Focus / Dumb Phone word-list home, given a mood and a personality,
composed for the 4-inch SE. Moods: late night, chill, listening, nostalgic feeling, modern look.

Native constraints honoured in the layout:
- each word is a SnowBoard icon image, so it must fit inside its square icon frame (frame = row pitch);
- one Atria column, left inset; labels, dock, page dots hidden; the rest of the apps live in Atria's App Library;
- the lock screen is the stock iOS clock over the same photo.
DEBUG=1 draws the real tap frames.
"""
import os
import gen
from gen import status, OUT

DEBUG = os.environ.get("DEBUG") == "1"
FONTS = '<link rel="stylesheet" href="../../fonts/google.css"><link rel="stylesheet" href="../../fonts/fontshare.css">'

MOODS = {
    "R": dict(name="Rain", bg="../../wallpapers/rain-window.jpg", font="'Newsreader',serif", w=300,
              ink="#F2EEE7", size=23, hero=34, hero_italic=True, left=30, top=118, pitch=72, frame=112,
              words=["music", "podcasts", "photos", "camera", "messages", "settings"],
              shadow="0 1px 10px rgba(0,8,20,.55)", track="-0.01em"),
    "L": dict(name="Listening", bg="../../wallpapers/listening.jpg", font="'IBM Plex Mono',monospace", w=400,
              ink="#EADFCB", size=16, hero=24, hero_italic=False, left=30, top=62, pitch=56, frame=112,
              words=["music", "podcasts", "photos", "camera", "messages", "settings"],
              shadow="none", track="0.01em"),
    "N": dict(name="Neon", bg="../../wallpapers/neon.jpg", font="'General Sans',sans-serif", w=500,
              ink="#F4F2EE", size=20, hero=34, hero_italic=False, left=30, top=226, pitch=60, frame=112,
              words=["music", "photos", "camera", "messages", "settings"],
              shadow="none", track="-0.015em"),
}

MOODS4 = {
    "G": dict(name="Neon glow", bg="../../wallpapers/g-neon.jpg", font="'General Sans',sans-serif", w=500,
              ink="#F5F3F0", size=20, hero=34, hero_italic=False, left=30, top=190, pitch=62, frame=112,
              words=["music", "podcasts", "photos", "camera", "messages", "settings"], shadow="none", track="-0.015em"),
    "B": dict(name="Blue hour", bg="../../wallpapers/g-rain.jpg", font="'Newsreader',serif", w=300,
              ink="#EEF1F4", size=23, hero=36, hero_italic=True, left=30, top=150, pitch=66, frame=112,
              words=["music", "podcasts", "photos", "camera", "messages", "settings"], shadow="none", track="-0.01em"),
    "W": dict(name="Warm", bg="../../wallpapers/g-vinyl.jpg", font="'IBM Plex Mono',monospace", w=400,
              ink="#F1E8D8", size=16, hero=24, hero_italic=False, left=30, top=70, pitch=54, frame=112,
              words=["music", "podcasts", "photos", "camera", "messages", "settings"], shadow="none", track="0.01em"),
}

CSS3 = """
.w{position:absolute;display:flex;align-items:center;justify-content:flex-start;overflow:hidden}
.w span{white-space:nowrap;line-height:1}
.dbg{outline:1px dashed rgba(255,80,80,.8)}
"""


def page3(m, body):
    css = gen.BASE_CSS + CSS3 + (f":root{{--bg:url({m['bg']});--ink:{m['ink']};--sb:#FFFFFF;--lk:#FFFFFF;"
                                 f"--lbl:{m['ink']};--gs:28px;--fbg:none}}")
    return (f'<!doctype html><html><head><meta charset="utf-8">{FONTS}<style>{css}</style></head>'
            f'<body>{body}</body></html>')


def words(m):
    out = []
    for i, wd in enumerate(m["words"]):
        size = m["hero"] if i == 0 else m["size"]
        ital = "font-style:italic;" if (i == 0 and m["hero_italic"]) else ""
        p, f = m["pitch"], m["frame"]
        cy = m["top"] + i * p + p // 2
        out.append(f'<div class="w{" dbg" if DEBUG else ""}" style="left:{m["left"]}px;top:{cy - f // 2}px;'
                   f'width:{f}px;height:{f}px"><span style="font-family:{m["font"]};font-weight:{m["w"]};'
                   f'font-size:{size}px;letter-spacing:{m["track"]};color:{m["ink"]};text-shadow:{m["shadow"]};{ital}">'
                   f'{wd}</span></div>')
    return "".join(out)


def lock3():
    return (status(lock=True) + '<div class="lock-time" style="top:52px">1:55</div>'
            '<div class="lock-date" style="top:142px">Tuesday, November 3</div>'
            '<div class="lock-foot">Press home to open</div>')


def build():
    for k, m in list(MOODS.items()) + [(k + "4", v) for k, v in MOODS4.items()]:
        (OUT / f"{k}3-home.html").write_text(page3(m, status() + words(m)))
        (OUT / f"{k}3-lock.html").write_text(page3(m, lock3()))
    print(len(MOODS) * 2, "screens")


if __name__ == "__main__":
    build()
