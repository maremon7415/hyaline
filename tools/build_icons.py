#!/usr/bin/env python3
"""Generates the Hyaline icon theme in data/icons/Hyaline. Every drawing here is our own.

Four families share one light (from above) and one white glass gradient:
  plate()  apps and settings: a squircle with a bold symbol
  folder() places: a glass folder with a small mark
  sheet()  file types: a paper sheet with a coloured glass tag
  symbol() panel and toolbar glyphs that take the text colour
Every name is a real file, not a symlink: install.sh copies only regular files.
symbol() files are .svgz on purpose. KDE reads those; GTK does not look for them, and it would paint our line art
as solid blobs, so GTK apps take their symbolic icons from the inherited theme instead.
"""
import gzip
import math
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

from build_assets import GLYPHS, p

OUT = Path(__file__).resolve().parent.parent / "data/icons/Hyaline"
BREEZE = Path("/usr/share/icons/breeze")
KEEP = {"user-trash", "user-trash-full"}  # drawn by build_assets.py
FILES = {}  # "apps/kate" -> svg


def add(folder, names, svg):
    for name in names.split():
        assert f"{folder}/{name}" not in FILES, f"{name} listed twice"
        FILES[f"{folder}/{name}"] = svg


# --- glyphs: same 24px grid as build_assets.GLYPHS ------------------------------
def box(x, y, w, h, r, more=""):
    return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}"{more}/>'


def dot(x, y, r, more=' fill="currentColor" stroke="none"'):
    return f'<circle cx="{x}" cy="{y}" r="{r}"{more}/>'


SOLID = ' fill="currentColor"'
G = GLYPHS | {
    "doc": p("M7 3h7l5 5v11a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2z", "M9 12h6", "M9 16h6"),
    "image": box(3, 4.5, 18, 15, 3) + p("M4 17l5-5 4 4 2.500-2.500L20 18") + dot(15.8, 9.2, 1.6),
    "film": box(3, 5, 18, 14, 3) + f'<path d="M10 9v6l5-3z"{SOLID}/>',
    "template": p("M5 9V5.500A2.500 2.500 0 0 1 7.500 3H9", "M13 3h3.500A2.500 2.500 0 0 1 19 5.500V9", "M19 13v5.500a2.500 2.500 0 0 1-2.500 2.500H15",
                  "M11 21H7.500A2.500 2.500 0 0 1 5 18.500V13", "M9 12h6", "M12 9v6"),
    "people": dot(9, 8, 3.4) + f'<path d="M3 19c0-3.500 2.500-5.500 6-5.500s6 2 6 5.500z"{SOLID}/>' + p("M15.500 5a3.200 3.200 0 0 1 0 6.200", "M17.500 14c2.300.7 3.700 2.400 3.700 5"),
    "user": dot(12, 8, 3.8) + f'<path d="M5 20c0-4 2.800-6 7-6s7 2 7 6z"{SOLID}/>',
    "house": f'<path d="M12 4 3.500 11.500H6V19a1 1 0 0 0 1 1h3v-5h4v5h3a1 1 0 0 0 1-1v-7.500h2.500z"{SOLID}/>',
    "globe": dot(12, 12, 9, "") + p("M3 12h18", "M12 3c5 5 5 13 0 18", "M12 3c-5 5-5 13 0 18"),
    "branch": p("M7 8v8", "M17 10c0 4-10 2-10 6") + dot(7, 5.5, 2.5, SOLID) + dot(7, 18.5, 2.5, SOLID) + dot(17, 7.5, 2.5, SOLID),
    "code": p("M8 7l-5 5 5 5", "M16 7l5 5-5 5", "M13.500 5l-3 14"),
    "heart": f'<path d="M12 20C5 15 3 12 3 8.800A4.600 4.600 0 0 1 12 7a4.600 4.600 0 0 1 9 1.800C21 12 19 15 12 20z"{SOLID}/>',
    "bookmark": f'<path d="M7 3h10v17l-5-4-5 4z"{SOLID}/>',
    "book": p("M12 6c-2-1.500-5-2-9-2v14c4 0 7 .5 9 2 2-1.500 5-2 9-2V4c-4 0-7 .5-9 2z", "M12 6v14"),
    "gamepad": p("M8 7h8a5 5 0 0 1 5 5l.5 4a2.500 2.500 0 0 1-4.500 2l-2-2H9l-2 2a2.500 2.500 0 0 1-4.500-2L3 12a5 5 0 0 1 5-5z", "M8.500 10v3", "M7 11.500h3") + dot(15.6, 11.5, 1.3),
    "mail": box(3, 5, 18, 14, 3) + p("M4 7.500l8 6 8-6"),
    "keyboard": box(2, 6, 20, 12, 3) + p("M6 10h.1", "M10 10h.1", "M14 10h.1", "M18 10h.1", "M8 14h8"),
    "mouse": box(6.5, 3, 11, 18, 5.5) + p("M12 7v3"),
    "touchpad": box(3, 4, 18, 16, 3) + p("M3 15h18", "M12 15v5"),
    "font": p("M4 19 10 5l6 14", "M6.200 14h7.600", "M21 19v-7") + dot(18.6, 16, 2.6, ""),
    "tablet": box(5, 3, 14, 18, 3) + p("M10.500 18h3"),
    "phone": box(7, 2.5, 10, 19, 3) + p("M11 18.500h2"),
    "touch": p("M9 13V6a1.700 1.700 0 0 1 3.400 0v5l4.600 1c1.500.4 2.200 1.400 2 3l-.8 5.500H11L6.500 15c-1-1.500 1-3 2.500-2z"),
    "cursor": f'<path d="M6 3.500 18.500 13l-5.500.8 3 5.700-2.600 1.300-3-5.700L6.500 19z"{SOLID}/>',
    "shield": p("M12 3l7.500 2.800V12c0 4.500-3 7.500-7.500 9.200C7.500 19.500 4.500 16.500 4.500 12V5.800z", "M8.800 12l2.400 2.400 4.300-4.600"),
    "wall": box(3, 4.500, 18, 15, 2) + p("M3 9.500h18", "M3 14.500h18", "M9 4.500v5", "M15 9.500v5", "M9 14.500v5"),
    "key": dot(8, 15.5, 4.5, "") + p("M11.500 12 20 3.500", "M16.500 7l3 3"),
    "access": dot(12, 5, 2) + p("M5 9.500c5 1.300 9 1.300 14 0", "M12 10.500v4", "M12 14l-3 6.500", "M12 14l3 6.500"),
    "sparkle": f'<path d="M11 5c1 5 2.500 6.500 7.500 7.500C13.500 13.500 12 15 11 20c-1-5-2.500-6.500-7.500-7.500C8.500 11.500 10 10 11 5z"{SOLID}/>' + p("M18.500 3v4", "M16.500 5h4"),
    "printer": p("M7 8V3.500h10V8", "M7 17H5a2 2 0 0 1-2-2v-5a2 2 0 0 1 2-2h14a2 2 0 0 1 2 2v5a2 2 0 0 1-2 2h-2") + box(7, 13.5, 10, 7, 1.5),
    "scanner": p("M4 11 19 5") + box(3, 12, 18, 7, 2.5) + p("M7 15.500h6"),
    "clock": dot(12, 12, 9, "") + p("M12 7v5l3.500 2"),
    "language": p("M4 6h9", "M8.500 4v2", "M11.500 6c-1 4-3.500 6.500-7 8", "M6 9c1 2.500 3 4 5.500 5", "M12.500 20.500l4-10 4 10", "M14 17.500h5"),
    "link": p("M10 14a4 4 0 0 0 5.700 0l3-3A4 4 0 0 0 13 5.300l-1 1", "M14 10a4 4 0 0 0-5.700 0l-3 3A4 4 0 0 0 11 18.700l1-1"),
    "database": '<ellipse cx="12" cy="6" rx="7.500" ry="3"/>' + p("M4.500 6v12c0 1.700 3.300 3 7.500 3s7.500-1.300 7.500-3V6", "M4.500 12c0 1.700 3.300 3 7.500 3s7.500-1.300 7.500-3"),
    "disk": box(3, 4, 18, 16, 3.5) + p("M3 14h18", "M7 17h4") + dot(17, 17, 1.1),
    "server": box(3, 4, 18, 7, 2.5) + box(3, 13, 18, 7, 2.5) + dot(7, 7.5, 1.2) + dot(7, 16.5, 1.2) + p("M12 7.500h5", "M12 16.500h5"),
    "windows": box(3, 4, 13, 11, 2.5) + p("M19.500 9A1.500 1.500 0 0 1 21 10.500V17a3 3 0 0 1-3 3H9.500a1.500 1.500 0 0 1-1.500-1.500"),
    "grid": "".join(box(x, y, 5.6, 5.6, 1.4, SOLID) for x in (4.4, 14) for y in (4.4, 14)),
    "smile": dot(12, 12, 9, "") + p("M8 14c1.500 3 6.500 3 8 0", "M9 9.500h.1", "M15 9.500h.1"),
    "info": dot(12, 12, 9, "") + p("M12 11v5.500", "M12 7.500h.1"),
    "question": p("M8 9a4 4 0 1 1 6 3.500c-1.400.8-2 1.500-2 3", "M12 19.500h.1"),
    "warning": p("M12 4 2.800 19.500h18.400z", "M12 10v4.500", "M12 17h.1"),
    "cpu": box(6, 6, 12, 12, 2.5) + box(10, 10, 4, 4, 1, SOLID) + p("M9 3v3", "M15 3v3", "M9 18v3", "M15 18v3", "M3 9h3", "M3 15h3", "M18 9h3", "M18 15h3"),
    "puzzle": p("M4 8h4a2.500 2.500 0 1 1 5 0h4v4a2.500 2.500 0 1 1 0 5v3H4z"),
    "pen": p("M4 20l1-5L16 4a2.500 2.500 0 0 1 4 4L9 19z", "M14 6l4 4"),
    "ruler": p("M3 8h18v8H3z", "M7 8v3", "M11 8v4", "M15 8v3", "M18.500 8v3"),
    "flask": p("M9 3h6", "M10 3v6L4.500 18.500A1.700 1.700 0 0 0 6 21h12a1.700 1.700 0 0 0 1.500-2.500L14 9V3", "M7.500 14.500h9"),
    "cap": p("M12 5 1.500 10 12 15l10.500-5z", "M6 12.500V17c3 2.500 9 2.500 12 0v-4.500"),
    "wrench": p("M20 7.500a5 5 0 0 1-6.700 5L7 19a2.300 2.300 0 0 1-3.200-3.200L10.500 9.500a5 5 0 0 1 6-6.500l-3 3 .7 3 3 .7z"),
    "plug": p("M9 3v5", "M15 3v5", "M6 8h12v3a6 6 0 0 1-12 0z", "M12 17v4"),
    "pulse": p("M2.500 12.500h4l3-8 5 15 3-7h4"),
    "speaker": box(6, 2.500, 12, 19, 3) + dot(12, 14.5, 3.2, "") + p("M12 7h.1"),
    "headphones": p("M4 15v-3a8 8 0 0 1 16 0v3") + box(3, 14, 4.5, 6.5, 2, SOLID) + box(16.5, 14, 4.5, 6.5, 2, SOLID),
    "disc": dot(12, 12, 9, "") + dot(12, 12, 2.6, ""),
    "card": p("M7 3h8l4 4v12a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2z", "M9 6.500v3", "M12 6.500v3", "M15 8v1.500"),
    "stick": box(7, 9, 10, 12, 2.5) + p("M9 9V3.500h6V9"),
    "laptop": box(5, 5, 14, 10, 2) + p("M2.500 18.500h19"),
    "minus": p("M5 12h14"), "maximize": box(5, 5, 14, 14, 3), "restore": box(4, 8, 12, 12, 2.5) + p("M9 4.500h8A2.500 2.500 0 0 1 19.500 7v8"),
    "copy": box(8, 8, 12, 12.500, 2.5) + p("M16 4.500H6.500A2.500 2.500 0 0 0 4 7v9"),
    "left": p("M20 12H5", "M11 6l-6 6 6 6"), "right": p("M4 12h15", "M13 6l6 6-6 6"),
    "record": dot(12, 12, 6), "halt": box(6.500, 6.500, 11, 11, 2, SOLID),
    "download": p("M12 3.500v11", "M7 10l5 5 5-5", "M4.500 19.500h15"), "upload": p("M12 15V4", "M7 8.500l5-5 5 5", "M4.500 19.500h15"),
    "backup": p("M4.500 12a7.500 7.500 0 1 0 2.200-5.300L4 9", "M4 4v5h5", "M12 8v4.500l3 1.500"),
    "bin": p("M4 6.500h16", "M9 6.500V4h6v2.500", "M6 6.500l1 14h10l1-14", "M10 10.500v6", "M14 10.500v6"),
    "openfolder": p("M3 18V7a2 2 0 0 1 2-2h4l2.500 2.500H17a2 2 0 0 1 2 2V11", "M3.500 19 6.500 11H22l-3 8.500H5A2 2 0 0 1 3 18"),
    "wifi": GLYPHS["wifi-3"],
    "ethernet-off": f'<g opacity=".5">{GLYPHS["ethernet"]}</g>' + p("M4 4l16 16"),
    "note-paper": p("M6 4h12a2 2 0 0 1 2 2v8l-6 6H6a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2z", "M20 14h-4a2 2 0 0 0-2 2v4", "M8 9h8", "M8 13h4"),
    "archive": box(3, 4.500, 18, 5, 1.5, SOLID) + p("M5 9.500V18a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2V9.500", "M10 13.500h4"),
    "swap": p("M4 8h15", "M15.500 4.500 19 8l-3.500 3.500", "M20 16H5", "M8.500 12.500 5 16l3.500 3.500"),
    "funnel": p("M4 5h16l-6 7.500V19l-4-2v-4.500z"),
    "newfolder": p("M12 20H5a2 2 0 0 1-2-2V7a2 2 0 0 1 2-2h4l2.500 2.500H19a2 2 0 0 1 2 2V11", "M17.500 14v7", "M14 17.500h7"),
    "restart-dot": GLYPHS["restart"] + '<circle cx="12" cy="12" r="2.200" fill="currentColor" stroke="none"/>',
    "check-ring": '<circle cx="12" cy="12" r="9"/>' + p("M8 12.300l2.800 2.800L16.200 9.500"),
}

# --- shared paint -----------------------------------------------------------------
SQUIRCLE = "M4 24C4 9 9 4 24 4h16c15 0 20 5 20 20v16c0 15-5 20-20 20H24C9 60 4 55 4 40z"


def svg(defs, body):
    return ('<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64">'
            f'<defs>{defs}</defs>{body}</svg>\n')


def grad(id_, *stops, vec=(0, 0, 0, 1)):
    """stops: (offset, colour[, opacity]). vec: x1 y1 x2 y2 in the shape's own box."""
    out = "".join(f'<stop offset="{o}" stop-color="{c}"' + (f' stop-opacity="{a[0]}"' if a else "") + "/>" for o, c, *a in stops)
    x1, y1, x2, y2 = vec
    return f'<linearGradient id="{id_}" x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}">{out}</linearGradient>'


WHITE = grad("w", (0, "#fff"), (1, "#fff", .8))
RIM = grad("r", (0, "#fff", .95), (.35, "#fff", .18), (.7, "#fff", .1), (1, "#fff", .6), vec=(.2, 0, .8, 1))


def stroked(body, colour="#fff", width=2.2, more=""):
    return (f'<g fill="none" stroke="{colour}" color="{colour}" stroke-width="{width}" stroke-linecap="round" stroke-linejoin="round"{more}>{body}</g>')


def raised(body, dy=1.4, a=.2):
    """body plus a flat shadow of itself; body must carry no paint of its own."""
    return f'<g transform="translate(0 {dy})" fill="#000" fill-opacity="{a}">{body}</g><g fill="url(#w)">{body}</g>'


def mark(name, x, y, size, width=2.2, colour="#fff", shade=.22):
    """A 24px glyph centred on x,y with a flat shadow under it."""
    k = size / 24
    at = lambda dy: f' transform="translate({x - size / 2:g} {y - size / 2 + dy:g}) scale({k:.4g})"'
    under = stroked(G[name], "#000", width, at(size / 26) + f' opacity="{shade}"') if shade else ""
    return under + stroked(G[name], colour, width, at(0))


# --- app plates -------------------------------------------------------------------
def plate(top, bottom, symbol, defs="", under=""):
    """under: scenery that lies below the light, clipped by its own shape."""
    return svg(grad("p", (0, top), (1, bottom)) + grad("s", (0, "#fff", .38), (.5, "#fff", 0)) + RIM + WHITE + defs,
               f'<path d="{SQUIRCLE}" fill="url(#p)" stroke="#0a1022" stroke-opacity=".22"/>{under}<path d="{SQUIRCLE}" fill="url(#s)"/>'
               f'<path d="M4.900 24C4.900 9.700 9.700 4.900 24 4.900h16c14.300 0 19.100 4.800 19.100 19.100v16c0 14.300-4.800 19.100-19.100 19.100H24C9.700 59.100 4.900 54.300 4.900 40z" fill="none" stroke="url(#r)" stroke-width="1.500"/>'
               f'{symbol}')


def gear(cx, cy, r, teeth=8):
    pts = []
    for i in range(teeth):
        for da, k in ((-.29, .78), (-.17, 1), (.17, 1), (.29, .78)):
            a = (i + da) * 2 * math.pi / teeth
            pts.append(f"{cx + r * k * math.sin(a):.1f} {cy - r * k * math.cos(a):.1f}")
    return "M" + "L".join(pts) + "z"


def ring(cx, cy, r):
    return f"M{cx - r} {cy}a{r} {r} 0 1 0 {2 * r} 0a{r} {r} 0 1 0 {-2 * r} 0z"


BLUE, SKY, INDIGO, VIOLET = ("#6cc0ff", "#1c74f0"), ("#7fe0ff", "#1591dc"), ("#9a9cff", "#4a3fe0"), ("#c79bff", "#7a35e0")
PINK, RED, ORANGE, AMBER = ("#ff8fb4", "#ee2f63"), ("#ff8f80", "#dd3328"), ("#ffbd5e", "#f3721b"), ("#ffdf70", "#eea112")
GREEN, TEAL, SLATE, DARK = ("#7ee695", "#1ca650"), ("#66e6d8", "#0f93a3"), ("#b3bdcf", "#5c6880"), ("#4c5468", "#151923")
BROWN, PAPER = ("#e6bd8a", "#a06a35"), ("#ffffff", "#dbe3f1")


def apps():
    a = lambda names, *args, **kw: add("apps", names, plate(*args, **kw))
    a("system-file-manager org.kde.dolphin dolphin org.kde.krusader krusader_user org.kde.index", *BLUE,
      '<path d="M13 23a5 5 0 0 1 5-5h7.500c1.500 0 2.800.6 3.700 1.700L31 22h15a5 5 0 0 1 5 5v5H13z" fill="#fff" fill-opacity=".5"/>'
      + raised(box(13, 26, 38, 21, 5)))
    a("utilities-terminal org.kde.konsole konsole terminal xterm org.kde.yakuake yakuake", *DARK,
      stroked(p("M17 22l10 10-10 10"), width=5.2) + stroked(p("M33 42h14"), "#5ef0a5", 5.2))
    cog = f'<path fill-rule="evenodd" stroke-width="2.600" stroke-linejoin="round" d="{gear(32, 32, 18.5)}{ring(32, 32, 7.500)}"'
    a("preferences-system systemsettings org.kde.systemsettings applications-system preferences-other", *SLATE,
      f'{cog} transform="translate(0 1.500)" fill="#000" stroke="#000" opacity=".2"/>{cog} fill="url(#w)" stroke="#fff"/>'
      '<circle cx="32" cy="32" r="3.400" fill="#fff"/>')
    a("accessories-text-editor org.kde.kwrite kwrite org.kde.kate kate text-editor org.gnome.TextEditor", *PAPER,
      stroked(p("M15 20h22", "M15 29h16", "M15 38h10"), "#9aa8c2", 3.6)
      + '<g transform="rotate(40 40 34)"><path d="M35 14.500a3.500 3.500 0 0 1 3.500-3.500h3a3.500 3.500 0 0 1 3.500 3.500V17H35z" fill="#ff7f96"/><path d="M35 17h10v26H35z" fill="url(#o)"/>'
        '<path d="M35 43h10l-5 10z" fill="#ffe3bd"/><path d="M38.200 49.400h3.600L40 53z" fill="#2b3245"/></g>',
      defs=grad("o", (0, "#ffd05a"), (.45, "#ffb02e"), (1, "#f07c14"), vec=(0, 0, 1, 0)))
    keys = [(14, 14), (34, 14), (14, 34), (34, 34)]
    ops = p("M22 18v8", "M18 22h8", "M38 22h8", "M19.200 39.200l5.600 5.600", "M24.800 39.200l-5.600 5.600")
    a("accessories-calculator org.kde.kcalc kcalc org.kde.kalk org.gnome.Calculator calc", *ORANGE,
      raised("".join(box(x, y, 16, 16, 5) for x, y in keys[:3])) + box(34, 34, 16, 16, 5, ' fill="#8a2f00" fill-opacity=".5"')
      + stroked(ops, "#e4600c", 3) + stroked(p("M38.500 39.700h7", "M38.500 44.300h7"), width=3))
    a("spectacle org.kde.spectacle accessories-screenshot-tool accessories-screenshot applets-screenshooter ksnapshot org.xfce.screenshooter", *TEAL,
      stroked(p("M14 24v-4a6 6 0 0 1 6-6h4", "M40 14h4a6 6 0 0 1 6 6v4", "M50 40v4a6 6 0 0 1-6 6h-4", "M24 50h-4a6 6 0 0 1-6-6v-4"), width=4.6)
      + raised(dot(32, 32, 9.5, "")) + dot(32, 32, 4.6, ' fill="#0c8797"'))
    a("gwenview org.kde.gwenview image-viewer org.kde.koko org.gnome.Loupe multimedia-photo-viewer", "#58b4ff", "#ffd9ae",
      "", under=dot(43, 21, 6.5, ' fill="#fff6cf"')
      + '<path d="M4 40l15-13a4 4 0 0 1 5.400.200L40 43l18.500 7.900C56.100 57.550 50.500 60 40 60H24C9 60 4 55 4 40z" fill="#6f7ff0"/>'
        '<path d="M5.500 50.900C15 52 22 52 28 48l12-9.500a4.500 4.500 0 0 1 5.600 0L58.500 50.900C56.100 57.550 50.500 60 40 60H24C13.500 60 7.900 57.550 5.500 50.900z" fill="#3a3fae"/>')
    a("okular org.kde.okular graphics-viewer-document document-viewer accessories-document-viewer", *RED,
      raised('<path d="M22 12h14l10 10v26a4 4 0 0 1-4 4H22a4 4 0 0 1-4-4V16a4 4 0 0 1 4-4z"/>')
      + '<path d="M36 12l10 10h-7a3 3 0 0 1-3-3z" fill="#f5a49b"/>' + stroked(p("M24.500 30h15", "M24.500 37h15", "M24.500 44h9"), "#d9382c", 3.2))
    a("ark org.kde.ark utilities-file-archiver file-roller org.gnome.FileRoller", *BROWN,
      '<path d="M16 27h32v18a5 5 0 0 1-5 5H21a5 5 0 0 1-5-5z" fill="#fff" fill-opacity=".62"/>'
      + raised(box(12.5, 16, 39, 12, 4)) + box(26, 33, 12, 5, 2.5, ' fill="#8a5525"'))
    a("plasmadiscover org.kde.discover muondiscover system-software-install muon softwarecenter org.gnome.Software applications-other", *INDIGO,
      raised('<path d="M19.500 15h25a4 4 0 0 1 4 3.600l2.300 26A5 5 0 0 1 45.800 50H18.200a5 5 0 0 1-5-5.400l2.300-26a4 4 0 0 1 4-3.600z"/>')
      + stroked(p("M24.500 23v2a7.500 7.500 0 0 0 15 0v-2"), "#5a4ee6", 3.6))
    a("system-software-update system-upgrade", *GREEN,
      mark("restart", 32, 32, 40, 2.7))
    a("utilities-system-monitor org.kde.plasma-systemmonitor org.kde.ksysguard ksysguardd ksysguard org.gnome.SystemMonitor utilities-energy-monitor", "#2f5a55", "#0a1a1c",
      stroked(p("M12 40h40", "M12 25h40"), "#fff", 1.4, ' opacity=".16"') + stroked(p("M11 34h9l5.500-15 9 28 6-17 3 4h9.500"), "#57f0a0", 4.4))
    a("multimedia-audio-player org.kde.elisa elisa juk org.kde.juk org.kde.vvave vvave audio-player", *PINK,
      raised('<path d="M24 18.500a3 3 0 0 1 2.300-2.900l17-4A3 3 0 0 1 47 14.500V41a7.200 6.200 0 1 1-4.600-5.800V22.600L28.600 26v19.500a7.200 6.200 0 1 1-4.600-5.800z"/>'))
    a("multimedia-video-player org.kde.haruna haruna org.kde.dragonplayer dragonplayer video-player org.kde.plasma-media-center kaffeine", *VIOLET,
      box(11.5, 17, 41, 30, 8, ' fill="#fff" fill-opacity=".3"')
      + raised('<path d="M26 25.300v13.400a2.600 2.600 0 0 0 4 2.200l10.300-6.700a2.600 2.600 0 0 0 0-4.400L30 23.100a2.600 2.600 0 0 0-4 2.200z"/>'))
    days = "".join(dot(x, y, 2.7, f' fill="{"#f0413c" if (x, y) == (42, 40) else "#97a3ba"}"') for y in (31, 40, 49) for x in (22, 32, 42))
    a("office-calendar org.kde.merkuro.calendar org.kde.merkuro org.kde.korganizer korganizer org.gnome.Calendar calindori", *PAPER, days,
      under='<path d="M4 24C4 9 9 4 24 4h16c15 0 20 5 20 20H4z" fill="url(#h)"/>' + stroked(p("M23 11v5", "M41 11v5"), width=3.6),
      defs=grad("h", (0, "#ff8176"), (1, "#ec3b36")))
    a("internet-mail mail-client org.kde.kmail2 org.kde.kmail kmail org.kde.merkuro.mail kube-mail org.gnome.Geary", *SKY,
      raised(box(11.5, 17.5, 41, 30, 6.5)) + stroked(p("M15.500 23l14 11.200a4 4 0 0 0 5 0L48.500 23"), "#1b8fdc", 3.4))
    ticks = p("M32 16.500v2.500", "M32 45v2.500", "M16.500 32H19", "M45 32h2.500")
    a("org.kde.kclock kclock preferences-system-time kronometer org.kde.kronometer org.gnome.clocks accessories-clock", "#5b5fa8", "#171a3d",
      raised(dot(32, 32, 19.5, "")) + stroked(ticks, "#8d97b3", 2.6) + stroked(p("M32 32V22", "M32 32l7.500 4.500"), "#20264a", 3.8)
      + stroked(p("M32 32l-6.500 9"), "#ff5148", 2) + dot(32, 32, 2.4, ' fill="#ff5148"'))
    a("accessories-camera org.kde.kamoso kamoso camera-app camera-photo camera-web org.kde.plasma.camera org.gnome.Snapshot cheese", "#e4e9f3", "#97a2b8",
      dot(32, 33, 19, ' fill="#1d2233"') + dot(32, 33, 18.2, ' fill="none" stroke="#fff" stroke-opacity=".6" stroke-width="1.600"') + dot(32, 33, 12.5, ' fill="url(#l)"')
      + dot(32, 33, 5, ' fill="#0d1130"') + '<ellipse cx="27.500" cy="27" rx="4.500" ry="3" transform="rotate(-40 27.500 27)" fill="#fff" fill-opacity=".8"/>' + dot(50, 14.5, 2.6, ' fill="#ffb52e"'),
      defs=grad("l", (0, "#8fd0ff"), (.5, "#4b56d8"), (1, "#b04fd6")))
    a("internet-web-browser web-browser org.kde.falkon falkon org.kde.angelfish org.kde.konqueror konqueror applications-internet browser", "#5fd4ff", "#2456e6",
      raised(dot(32, 32, 19, ""))
      + stroked('<ellipse cx="32" cy="32" rx="8.500" ry="19"/>' + p("M13 32h38", "M16 22.500c9 3.500 23 3.500 32 0", "M16 41.500c9-3.500 23-3.500 32 0"), "#2f7bea", 2.4))
    a("help-browser system-help khelpcenter org.kde.khelpcenter org.gnome.Yelp help-contents ktip", *AMBER,
      mark("question", 32, 31.5, 42, 3.1))
    a("hwinfo org.kde.kinfocenter kinfocenter documentinfo system-information", "#8fb1d8", "#33507e",
      stroked("".join(p(f"M{v} 12v8", f"M{v} 44v8", f"M12 {v}h8", f"M44 {v}h8") for v in (25, 32, 39)), width=2.8, more=' opacity=".7"')
      + raised(box(17.5, 17.5, 29, 29, 7)) + stroked(p("M32 31v8"), "#33507e", 4.6) + dot(32, 24.7, 2.7, ' fill="#33507e"'))

    # One white glyph on a colour. System Settings lists these together, so neighbours get different hues.
    for colour, glyph, names in (
        (AMBER, "note-paper", "knotes org.kde.knotes org.kde.marknote accessories-notes"),
        (BROWN, "user", "office-address-book kaddressbook org.kde.kaddressbook org.kde.merkuro.contact"),
        (GREEN, "phone", "kdeconnect org.kde.kdeconnect.app org.kde.kdeconnect-settings preferences-kde-connect smartphone"),
        (BROWN, "key", "kwalletmanager kwalletmanager2 org.kde.kwalletmanager5 dialog-password preferences-desktop-user-password pinentry"),
        (SLATE, "disk", "partitionmanager org.kde.partitionmanager preferences-system-disks org.gnome.DiskUtility"),
        (INDIGO, "search", "krunner plasma-search kfind org.kde.kfind preferences-desktop-search preferences-desktop-baloo baloo"),
        (SKY, "clipboard", "klipper org.kde.klipper"),
        (PINK, "dropper", "kcolorchooser org.kde.kcolorchooser color-management preferences-desktop-display-color"),
        (DARK, "power", "ksmserver preferences-system-login"),
        (SLATE, "font", "preferences-desktop-font kfontview org.kde.kfontview preferences-desktop-font-installer"),
        (RED, "speaker", "kmix multimedia-volume-control preferences-desktop-sound"),
        (TEAL, "monitor", "krdc org.kde.krdc krfb org.kde.krfb preferences-system-network-remote"),
        (SKY, "globe", "knetattach preferences-system-network-proxy applications-network"),
        (DARK, "code", "applications-development preferences-development"),
        (VIOLET, "gamepad", "applications-games preferences-desktop-gaming"),
        (PINK, "palette", "applications-graphics preferences-desktop-theme preferences-desktop-color"),
        (VIOLET, "film", "applications-multimedia preferences-desktop-multimedia"),
        (RED, "doc", "applications-office"),
        (GREEN, "flask", "applications-science applications-education-science applications-engineering"),
        (BROWN, "cap", "applications-education"),
        (ORANGE, "ruler", "applications-education-mathematics"),
        (SLATE, "wrench", "applications-utilities applications-accessories"),
        (BLUE, "grid", "applications-all"),
        (BLUE, "bluetooth", "preferences-system-bluetooth bluedevil"),
        (SKY, "wifi", "preferences-system-network preferences-system-network-connection network-manager"),
        (GREEN, "wifi", "network-wireless-hotspot preferences-system-network-sharing"),
        (TEAL, "server", "preferences-system-network-server preferences-system-network-share preferences-system-network-share-windows smb4k"),
        (TEAL, "ethernet", "preferences-system-network-ethernet preferences-system-network-dsl"),
        (INDIGO, "lock", "preferences-system-network-vpn plasmavault"),
        (AMBER, "bolt", "preferences-system-power-management preferences-system-performance"),
        (BLUE, "monitor", "preferences-desktop-display preferences-desktop-display-randr preferences-desktop preferences-desktop-peripherals"),
        (ORANGE, "nightlight", "redshift-status-on preferences-desktop-display-nightcolor"),
        (SLATE, "keyboard", "preferences-desktop-keyboard"),
        (INDIGO, "keyboard", "preferences-desktop-keyboard-shortcut"),
        (DARK, "keyboard", "input-keyboard-virtual"),
        (SLATE, "mouse", "preferences-desktop-mouse"),
        (SLATE, "touchpad", "preferences-desktop-touchpad"),
        (TEAL, "touch", "preferences-desktop-touchscreen preferences-desktop-gestures-touch"),
        (VIOLET, "pen", "preferences-desktop-tablet"),
        (DARK, "cursor", "preferences-desktop-cursors"),
        (BLUE, "access", "preferences-desktop-accessibility kaccess"),
        (AMBER, "smile", "preferences-desktop-emoticons"),
        (GREEN, "language", "preferences-desktop-locale applications-education-language"),
        (RED, "bell", "preferences-desktop-notification-bell preferences-desktop-notification"),
        (INDIGO, "prism", "preferences-desktop-theme-global"),
        (SKY, "drop", "preferences-desktop-plasma-theme preferences-desktop-plasma"),
        (TEAL, "widgets", "preferences-desktop-theme-applications"),
        (BLUE, "window", "preferences-desktop-theme-windowdecorations"),
        (ORANGE, "grid", "preferences-desktop-icons"),
        (TEAL, "image", "preferences-desktop-wallpaper preferences-desktop-screensaver"),
        (VIOLET, "sparkle", "preferences-desktop-effects preferences-desktop-animations"),
        (PINK, "sparkle", "preferences-system-splash"),
        (INDIGO, "windows", "preferences-system-windows preferences-system-windows-behavior preferences-system-windows-move preferences-system-tabbox"),
        (TEAL, "windows", "preferences-system-windows-actions preferences-desktop-virtual"),
        (PINK, "grid", "preferences-desktop-activities"),
        (GREEN, "check", "preferences-desktop-default-applications"),
        (ORANGE, "doc", "preferences-desktop-filetype-association"),
        (AMBER, "bookmark", "preferences-web-browser-shortcuts"),
        (GREEN, "user", "preferences-desktop-user preferences-system-user-sudo"),
        (BLUE, "people", "preferences-system-users system-users"),
        (SKY, "cloud", "preferences-online-accounts"),
        (GREEN, "shield", "preferences-security preferences-security-apparmor preferences-desktop-cryptography"),
        (RED, "wall", "preferences-security-firewall firewall-config"),
        (GREEN, "pulse", "preferences-smart-status"),
        (SLATE, "printer", "preferences-devices-printer cups"),
        (SLATE, "scanner", "preferences-devices-scanner org.kde.skanlite org.kde.skanpage skanlite skanpage org.gnome.SimpleScan"),
        (DARK, "cpu", "preferences-devices-cpu preferences-devices-tree"),
        (VIOLET, "bolt", "preferences-desktop-thunderbolt"),
        (SLATE, "play", "preferences-system-session-services preferences-system-services preferences-system-startup"),
        (GREEN, "backup", "preferences-system-backup"),
        (PINK, "heart", "preferences-desktop-feedback"),
        (VIOLET, "mic", "preferences-desktop-text-to-speech org.kde.krecorder krecorder"),
        (SKY, "cloud-sun", "org.kde.kweather kweather"),
        (GREEN, "pin", "org.kde.marble marble org.gnome.Maps"),
        (INDIGO, "puzzle", "preferences-plugin get-hot-new-stuff"),
        (BLUE, "dock", "preferences-desktop-launch-feedback kmenuedit preferences-desktop-menu-edit"),
    ):
        a(names, *colour, mark(glyph, 32, 32, 38))



# --- folders ----------------------------------------------------------------------
def folder(colour, glyph=None, open_=False):
    """colour: (front light, front deep, back)."""
    light, deep, back = colour
    front = ("M13.500 30.500A5 5 0 0 1 18.300 27H57a4 4 0 0 1 3.900 5.100l-5 18.300A5 5 0 0 1 51 54H9a4 4 0 0 1-3.700-5.200z" if open_
             else "M4 28a5 5 0 0 1 5-5h46a5 5 0 0 1 5 5v20a6 6 0 0 1-6 6H10a6 6 0 0 1-6-6z")
    paper = box(9, 16.5, 46, 20, 3.5, ' fill="#f5f9ff"')
    return svg(grad("f", (0, light), (1, deep)) + grad("b", (0, back), (1, deep)) + RIM,
               f'<path d="M4 15a5 5 0 0 1 5-5h13.500a6 6 0 0 1 4.300 1.800L29 14h26a5 5 0 0 1 5 5v{"14L54 52" if open_ else "26a5 5 0 0 1-5 5"}H9a5 5 0 0 1-5-5z" fill="url(#b)"/>{paper}'
               f'<path d="{front}" fill="url(#f)" fill-opacity=".95" stroke="url(#r)" stroke-width="1.400"/>'
               + (mark(glyph, 34 if open_ else 32, 38.7, 25, 2.6, shade=.18) if glyph else ""))


F = {"blue": ("#7cc4ff", "#2b82f3", "#2a72d8"), "sky": ("#86e2ff", "#1a9fe0", "#1583bd"), "teal": ("#74e6d6", "#15a0a0", "#118182"),
     "green": ("#8be69a", "#27a853", "#1f8a43"), "yellow": ("#ffe27a", "#f0ab1a", "#c9860c"), "orange": ("#ffc478", "#f47c22", "#cc5f12"),
     "red": ("#ff9c90", "#e23f36", "#b82d27"), "pink": ("#ff9ec2", "#ec3c78", "#c12a5e"), "violet": ("#cda6ff", "#8042e6", "#6430bd"),
     "indigo": ("#a9adff", "#5450e8", "#403cc0"), "brown": ("#dfb98c", "#a4713e", "#83572c"), "grey": ("#c3ccdc", "#6f7b93", "#59647a"),
     "black": ("#7f89a1", "#333a4d", "#4d566d")}


def places():
    for colour, glyph, names in (
        ("blue", None, "folder inode-directory folder-blue stock_folder"),
        ("blue", "house", "user-home folder-home"),
        ("sky", "doc", "folder-documents folder-text folder-txt document-multiple"),
        ("green", "down", "folder-downloads folder-download"),
        ("orange", "image", "folder-pictures folder-picture folder-images folder-image folder-image-people"),
        ("pink", "note", "folder-music folder-sound folder-podcast library-music"),
        ("violet", "film", "folder-videos folder-video"),
        ("teal", "template", "folder-templates"),
        ("yellow", "people", "folder-publicshare folder-public"),
        ("indigo", "monitor", "user-desktop desktop folder-desktop"),
        ("teal", "globe", "folder-remote folder-network"),
        ("sky", "cloud", "folder-cloud"),
        ("black", "code", "folder-development folder-script folder-html folder_html folder-build"),
        ("orange", "branch", "folder-git repository"),
        ("pink", "heart", "folder-favorites favorites"),
        ("red", "bookmark", "folder-bookmark user-bookmarks"),
        ("brown", "book", "folder-book folder-library folder-comic"),
        ("violet", "gamepad", "folder-games"),
        ("sky", "mail", "folder-mail mail-folder-inbox"),
        ("blue", "clock", "folder-recent folder-open-recent"),
        ("yellow", "lock", "folder-locked folder-encrypted"),
        ("red", "warning", "folder-important"),
        ("grey", "database", "folder-database"),
        ("grey", "printer", "folder-print"),
        ("grey", "clock", "folder-temp"),
        ("brown", "archive", "folder-tar"),
        ("yellow", "note-paper", "folder-notes"),
        ("pink", "palette", "folder-paint folder-drawing folder-design"),
        *((c, None, f"folder-{c}") for c in ("green", "yellow", "orange", "red", "violet", "brown", "grey", "black")),
        ("teal", None, "folder-cyan"), ("pink", None, "folder-magenta"),
    ):
        add("places", names, folder(F[colour], glyph))
        # KIconLoader cuts "-symbolic" off and finds our colour icon before the next theme's symbolic one, so each needs both.
        add("actions", " ".join(f"{n}-symbolic" for n in names.split()), symbol(G[glyph or "folder"]))
    add("places", "folder-open", folder(F["blue"], open_=True))


# --- devices ----------------------------------------------------------------------
METAL = grad("m", (0, "#f3f6fc"), (1, "#a9b4c9")) + grad("d", (0, "#5a647b"), (1, "#2a3042")) + RIM
EDGE = ' stroke="#1b2236" stroke-opacity=".3"'


def drive(led, badge=""):
    return svg(METAL, f'<path d="M13 14.500A6 6 0 0 1 18.800 10h26.400a6 6 0 0 1 5.800 4.500L59 41H5z" fill="url(#m)"{EDGE}/>'
               + box(4, 34, 56, 19, 7, f' fill="url(#d)"{EDGE}') + box(4.8, 34.8, 54.4, 17.4, 6.3, ' fill="none" stroke="url(#r)" stroke-width="1.400"')
               + stroked(p("M12 43.500h20"), "#fff", 3, ' opacity=".35"') + dot(50, 43.5, 3.2, f' fill="{led}"') + badge)


def devices():
    d = lambda names, art: add("devices", names, art)
    d("drive-harddisk drive-harddisk-root drive drive-partition drive-multidisk drive-multipartition", drive("#5df09a"))
    d("drive-harddisk-encrypted", drive("#ffc53d", mark("lock", 32, 21, 19, 2.8, "#3b4560", 0)))
    d("drive-removable-media drive-removable-media-usb drive-harddisk-usb", drive("#4fb4ff", mark("plug", 32, 21, 19, 2.8, "#2c7de8", 0)))
    d("drive-removable-media-usb-pendrive media-removable", svg(METAL + grad("u", (0, "#7cc4ff"), (1, "#1f6fe6")),
      box(21, 5, 22, 20, 3, f' fill="url(#m)"{EDGE}') + box(26, 11, 4, 5, 1, ' fill="#4a5570"') + box(34, 11, 4, 5, 1, ' fill="#4a5570"')
      + box(15, 21, 34, 38, 9, ' fill="url(#u)"') + box(15.8, 21.8, 32.4, 36.4, 8.3, ' fill="none" stroke="url(#r)" stroke-width="1.400"') + dot(32, 48, 3.4, ' fill="#fff"')))
    disc = lambda hue: svg(grad("m", (0, "#fbfcff"), (.35, "#c4cde0"), (.5, hue), (.65, "#ccd4e6"), (1, "#eef2fa"), vec=(0, 0, 1, 1)) + RIM,
                           f'<path fill-rule="evenodd" d="{ring(32, 32, 28)}{ring(32, 32, 5)}" fill="url(#m)"{EDGE}/>' + dot(32, 32, 26.8, ' fill="none" stroke="url(#r)" stroke-width="1.600"')
                           + dot(32, 32, 9.5, ' fill="none" stroke="#6f7c97" stroke-opacity=".55" stroke-width="2.400"'))
    d("drive-optical media-optical media-optical-data media-optical-recordable media-optical-dvd media-optical-mixed-cd", disc("#a5a0ff"))
    d("media-optical-audio", disc("#ff9ac0"))
    d("media-optical-video media-optical-dvd-video media-optical-blu-ray", disc("#7cc0ff"))
    card = ('<path d="M12 11a6 6 0 0 1 6-6h20a6 6 0 0 1 4.200 1.800l8 8A6 6 0 0 1 52 19v34a6 6 0 0 1-6 6H18a6 6 0 0 1-6-6z" ')
    d("media-flash media-flash-sd-mmc media-flash-memory-stick media-flash-smart-media", svg(METAL,
      f'{card}fill="url(#d)" stroke="url(#r)" stroke-width="1.400"/>' + "".join(box(x, 11, 4, 10, 1.5, ' fill="#ffd166"') for x in (19, 26, 33, 40)) + box(18, 31, 28, 21, 4, ' fill="#fff" fill-opacity=".9"')
      + stroked(p("M23 38h18", "M23 45h11"), "#4f9dff", 3)))
    screen = grad("v", (0, "#8fb8ff"), (.55, "#5b57e6"), (1, "#c05fd8"), vec=(0, 0, 1, 1))
    d("computer monitor video-display", svg(METAL + screen, f'<path d="M25 44h14l2 11H23z" fill="url(#m)"{EDGE}/>' + box(17, 53, 30, 5, 2.5, f' fill="url(#m)"{EDGE}')
      + box(3, 7, 58, 40, 7, ' fill="#232a3b"') + box(6.5, 10.5, 51, 33, 4, ' fill="url(#v)"') + '<path d="M6.500 33c14-14 26 5 51-9v15.500a4 4 0 0 1-4 4h-43a4 4 0 0 1-4-4z" fill="#fff" fill-opacity=".22"/>'
      + box(3.7, 7.7, 56.6, 38.6, 6.3, ' fill="none" stroke="url(#r)" stroke-width="1.400"')))
    d("computer-laptop", svg(METAL + screen, box(9, 11, 46, 34, 6, ' fill="#232a3b"') + box(12.5, 14.5, 39, 28, 3, ' fill="url(#v)"')
      + '<path d="M12.500 33c11-11 21 4 39-7v13.500a3 3 0 0 1-3 3h-33a3 3 0 0 1-3-3z" fill="#fff" fill-opacity=".22"/>'
      + f'<path d="M3 45h58v2a7 7 0 0 1-7 7H10a7 7 0 0 1-7-7z" fill="url(#m)"{EDGE}/>' + box(25, 45, 14, 3, 1.5, ' fill="#8290ab"')))
    slab = lambda x, y, w, h, r: (box(x, y, w, h, r, ' fill="#232a3b"') + box(x + 3, y + 3, w - 6, h - 6, r - 2.5, ' fill="url(#v)"')
                                  + box(x + .7, y + .7, w - 1.4, h - 1.4, r - .7, ' fill="none" stroke="url(#r)" stroke-width="1.400"') + box(27, y + h - 8.5, 10, 2.4, 1.2, ' fill="#fff" fill-opacity=".85"'))
    d("phone phone-apple-iphone", svg(METAL + screen, slab(17, 4, 30, 56, 8)))
    d("tablet computer-apple-ipad", svg(METAL + screen, slab(10, 4, 44, 56, 7)))
    shelf = lambda y: (box(6, y, 52, 21, 6, f' fill="url(#m)"{EDGE}') + stroked(p(f"M14 {y + 10.500}h18"), "#6d7a95", 3.2) + dot(41, y + 10.5, 2.8, ' fill="#4f9dff"') + dot(49.5, y + 10.5, 2.8, ' fill="#3fd07a"'))
    d("network-server server-database network-server-database", svg(METAL, shelf(9) + shelf(33)))
    d("network-workgroup", svg(WHITE + RIM + grad("p", (0, "#86dcff"), (1, "#2a62ea")), dot(32, 32, 28, ' fill="url(#p)"')
      + stroked('<ellipse cx="32" cy="32" rx="12" ry="27.300"/>' + p("M4.700 32h54.600", "M9 18.500c13 5 33 5 46 0", "M9 45.500c13-5 33-5 46 0"), "#fff", 2.6, ' opacity=".85"') + dot(32, 32, 27.2, ' fill="none" stroke="url(#r)" stroke-width="1.600"')))
    d("printer printer-laser cupsprinter", svg(METAL, box(16, 5, 32, 22, 4, f' fill="#fbfdff"{EDGE}') + box(5, 20, 54, 28, 8, f' fill="url(#m)"{EDGE}') + dot(50, 28, 2.6, ' fill="#3fd07a"')
      + box(13, 34, 38, 6, 3, ' fill="#2f374b"') + f'<path d="M16 37h32v18a4 4 0 0 1-4 4H20a4 4 0 0 1-4-4z" fill="#fbfdff"{EDGE}/>' + stroked(p("M23 45h18", "M23 51.500h11"), "#9aa8c2", 2.8)))
    d("input-mouse", svg(METAL, box(15, 4, 34, 56, 17, f' fill="url(#m)"{EDGE}') + stroked(p("M32 5v20", "M16 25.500h32"), "#7d8aa5", 1.8) + box(29, 12, 6, 11, 3, ' fill="#4f9dff"')))
    keys = "".join(box(x, y, 6, 6, 1.8) for y in (21, 30) for x in (9.5, 19, 29, 39, 48.5)) + box(19, 39, 26, 5, 1.8) + box(9.5, 39, 6, 5, 1.8) + box(48.5, 39, 6, 5, 1.8)
    d("input-keyboard", svg(METAL, box(3, 14, 58, 36, 8, f' fill="url(#m)"{EDGE}') + f'<g fill="#4a5570">{keys}</g>'))
    d("audio-headphones audio-headset", svg(METAL + grad("u", (0, "#7cc4ff"), (1, "#1f6fe6")), stroked(p("M11 40v-6a21 21 0 0 1 42 0v6"), "#d3dbea", 5.5)
      + box(5, 34, 15, 24, 7, ' fill="url(#u)"') + box(44, 34, 15, 24, 7, ' fill="url(#u)"')))
    d("audio-speakers audio-card", svg(METAL, box(12, 4, 40, 56, 10, ' fill="url(#d)" stroke="url(#r)" stroke-width="1.400"') + dot(32, 40, 12.5, ' fill="url(#m)"') + dot(32, 40, 5, ' fill="#39435a"') + dot(32, 17, 6, ' fill="url(#m)"') + dot(32, 17, 2.3, ' fill="#39435a"')))
    d("input-gaming input-gamepad", svg(METAL, f'<path d="M20 16h24a15 15 0 0 1 14.600 12L61 41a7.500 7.500 0 0 1-13 6.300L42 41H22l-6 6.300A7.500 7.500 0 0 1 3 41l2.400-13A15 15 0 0 1 20 16z" fill="url(#m)"{EDGE}/>'
      + stroked(p("M20 23.500v10", "M15 28.500h10"), "#39435a", 4) + dot(41, 32, 3, ' fill="#4f9dff"') + dot(48, 25.5, 3, ' fill="#ff6f69"')))


# --- file types -------------------------------------------------------------------
def sheet(tag=None, glyph="", lines=True):
    """tag: colours of the glass label; glyph: a G name or ready-made art on it."""
    text = (p("M19 21h13", "M19 29h26", "M19 37h26", "M19 45h17") if not tag else p("M19 15h13", "M19 23h15")) if lines else ""
    label = ""
    if tag:
        label = box(7, 31, 50, 24, 8, ' fill="url(#t)" stroke="url(#r)" stroke-width="1.400"') + (mark(glyph, 32, 43, 21, 2.7, shade=.18) if glyph in G else glyph)
    return svg(grad("a", (0, "#fff"), (1, "#dde5f2")) + (grad("t", (0, tag[0]), (1, tag[1])) + RIM if tag else ""),
               '<path d="M18 4h19l15 15v36a5 5 0 0 1-5 5H17a5 5 0 0 1-5-5V9a5 5 0 0 1 5-5z" fill="url(#a)" stroke="#1b2236" stroke-opacity=".28"/>'
               '<path d="M37 4l15 15H41a4 4 0 0 1-4-4z" fill="#a9b7d0"/>' + stroked(text, "#a3b0c8", 3) + label)


def mimetypes():
    letters = stroked(p("M17 49V37h3.500a3.600 3.600 0 0 1 0 7.200H17", "M28.500 37v12h2.200a6 6 0 0 0 0-12z", "M41 49V37h7", "M41 43.300h5.500"), width=2.9)
    table = stroked(box(22, 35.5, 20, 15, 3) + p("M22 40.500h20", "M29 35.500v15"), width=2.6)
    slides = stroked(p("M23 50V44", "M32 50V36", "M41 50v-9"), width=5)
    for tag, glyph, names in (
        (None, "", "text-plain text-x-generic text-x-readme text-x-log text-x-copying text-x-changelog text-x-authors text-x-credits text-x-install text-x-nfo text-x-plain text-rtf application-rtf text-x-tex text-markdown text-x-markdown"),
        (SLATE, "code", "text-x-script text-html text-css text-javascript text-xml application-xml application-json application-javascript application-x-javascript application-x-php application-x-perl application-x-ruby application-x-yaml application-toml application-sql "
                        "text-x-python text-x-python3 text-x-csrc text-x-c++src text-x-chdr text-x-c++hdr text-x-java text-x-java-source text-x-go text-x-rust text-rust text-x-csharp text-x-lua text-x-qml text-x-cmake text-x-makefile text-x-patch text-x-sql text-x-kotlin text-x-scss text-x-sass text-dockerfile"),
        (DARK, "terminal", "application-x-shellscript text-x-shellscript application-x-executable-script"),
        (ORANGE, "image", "image-x-generic image-png image-jpeg image-gif image-bmp image-tiff image-webp image-svg+xml image-svg+xml-compressed image-x-xcf image-x-psd image-x-icon image-vnd.microsoft.icon image-x-eps image-avif image-heif"),
        (PINK, "note", "audio-x-generic audio-mpeg audio-mp3 audio-mp4 audio-flac audio-x-flac audio-ogg audio-x-vorbis+ogg audio-x-wav audio-vnd.wave audio-midi audio-x-aiff audio-aac"),
        (VIOLET, "play", "video-x-generic video-mp4 video-webm video-x-matroska video-x-msvideo video-x-flv video-x-ms-wmv video-mp2t video-mpeg video-quicktime video-ogg"),
        (RED, letters, "application-pdf x-office-pdf viewpdf application-postscript"),
        (BROWN, "archive", "package-x-generic application-zip application-x-tar application-x-compressed-tar application-x-xz-compressed-tar application-x-bzip-compressed-tar application-x-zstd-compressed-tar application-x-lzma-compressed-tar application-gzip application-x-gzip application-x-bzip "
                       "application-x-xz application-zstd application-x-7z-compressed application-x-rar application-vnd.rar application-x-archive application-x-deb application-vnd.debian.binary-package application-x-rpm application-x-java-archive"),
        (BLUE, "doc", "x-office-document application-msword application-vnd.openxmlformats-officedocument.wordprocessingml.document application-vnd.oasis.opendocument.text application-epub+zip application-x-abiword"),
        (GREEN, table, "x-office-spreadsheet application-vnd.ms-excel application-vnd.openxmlformats-officedocument.spreadsheetml.sheet application-vnd.oasis.opendocument.spreadsheet text-csv"),
        (AMBER, slides, "x-office-presentation application-vnd.ms-powerpoint application-vnd.openxmlformats-officedocument.presentationml.presentation application-vnd.oasis.opendocument.presentation"),
        (INDIGO, "palette", "x-office-drawing application-vnd.oasis.opendocument.graphics application-illustrator application-x-krita image-x-krita"),
        (INDIGO, "font", "font-x-generic font-ttf font-otf application-x-font-ttf application-x-font-otf application-x-font-type1 fonts-package font-woff font-woff2"),
        (TEAL, "window", "application-x-executable application-x-sharedlib application-x-object application-x-ms-dos-executable application-x-msdownload application-vnd.microsoft.portable-executable application-vnd.appimage application-x-iso9660-appimage application-x-desktop"),
        (DARK, "disc", "application-x-cd-image application-x-iso application-vnd.efi.iso application-x-raw-disk-image application-x-qemu-disk application-x-apple-diskimage"),
        (SLATE, "database", "application-vnd.sqlite3 application-x-sqlite3 application-vnd.oasis.opendocument.database x-office-database"),
        (SKY, "mail", "message-rfc822"),
        (RED, "clock", "text-calendar x-office-calendar text-x-vcalendar"),
        (BROWN, "user", "text-vcard text-x-vcard x-office-contact x-office-address-book"),
        (AMBER, "key", "application-pgp-keys application-pgp-signature application-pgp-encrypted application-pgp application-certificate application-pkix-cert application-x-x509-ca-cert application-x-pem-key encrypted"),
        (SKY, "down", "application-x-bittorrent application-x-partial-download"),
    ):
        add("mimetypes", names, sheet(tag, glyph))
    add("mimetypes", "unknown none application-octet-stream application-x-zerosize", sheet().replace(stroked(p("M19 21h13", "M19 29h26", "M19 37h26", "M19 45h17"), "#a3b0c8", 3), mark("question", 32, 37, 34, 2.9, "#8492ae", 0)))


# --- symbols that follow the colour scheme -------------------------------------------
def symbol(body, cls="Text"):
    """KIconLoader swaps this stylesheet for the user's colours; the values here are for everyone else."""
    return ('<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><defs><style id="current-color-scheme" type="text/css">'
            '.ColorScheme-Text{color:#eef1f7;}.ColorScheme-PositiveText{color:#3dce6d;}.ColorScheme-NegativeText{color:#ff635c;}</style></defs>'
            f'<g class="ColorScheme-{cls}" fill="none" stroke="currentColor" stroke-width="1.800" stroke-linecap="round" stroke-linejoin="round">{body}</g></svg>\n')


def battery(level, charging):
    shell = box(1.5, 6.5, 18.5, 11, 3.5, ' fill="none" stroke-width="1.500" opacity=".6"') + p("M22.500 10.500v3")
    w = 13.5 * level / 100
    cls = "PositiveText" if charging else "NegativeText" if level <= 10 else "Text"
    fill = f'<rect class="ColorScheme-{cls}" x="4" y="9" width="{max(w, 1.5):g}" height="6" rx="{min(1.6, max(w, 1.5) / 2):g}" fill="currentColor" stroke="none"/>' if level else ""
    bolt = f'<path d="M12.200 3 6.500 13h3.700L9.300 21l5.700-10h-3.700z" fill="currentColor" stroke="none"/>' if charging else ""
    return symbol(shell + fill + bolt)


def symbols():
    for level in range(0, 101, 10):
        alias = {0: "empty", 10: "caution", 30: "low", 60: "good", 100: "full"}.get(level)
        for charging in (False, True):
            end = "-charging" if charging else ""
            add("status", f"battery-{level:03}{end}" + (f" battery-{alias}{end}" if alias else ""), battery(level, charging))
    add("status", "battery-missing", symbol(box(1.5, 6.5, 18.5, 11, 3.5) + p("M22.500 10.500v3", "M8.500 9.800l4.400 4.400", "M12.900 9.800l-4.400 4.400")))
    for glyph, names in (
        ("wifi-0", "network-wireless-0 network-wireless-connected-00 network-wireless-signal-none network-wireless-available network-wireless-acquiring network-wireless-disconnected"),
        ("wifi-1", "network-wireless-20 network-wireless-connected-20 network-wireless-connected-25 network-wireless-signal-weak"),
        ("wifi-2", "network-wireless-40 network-wireless-60 network-wireless-connected-40 network-wireless-connected-50 network-wireless-connected-60 network-wireless-signal-ok"),
        ("wifi-3", "network-wireless-80 network-wireless-100 network-wireless-connected-75 network-wireless-connected-80 network-wireless-connected-100 network-wireless-signal-good network-wireless-signal-excellent network-wireless network-wireless-on"),
        ("wifi-off", "network-wireless-off network-unavailable network-offline"),
        ("ethernet-off", "network-wired-disconnected network-wired-unavailable"),
        ("ethernet", "network-wired network-wired-activated network-wired-available"),
        ("plane", "network-flightmode-on"),
        ("lock", "network-vpn"),
        ("bluetooth", "network-bluetooth network-wireless-bluetooth network-bluetooth-activated bluetooth-active"),
        ("volume-0", "audio-volume-low player-volume"), ("volume-1", "audio-volume-medium"), ("volume-2", "audio-volume-high audio-on audio-ready"),
        ("volume-muted", "audio-volume-muted audio-off player-volume-muted"),
        ("mic", "microphone-sensitivity-high microphone-sensitivity-medium microphone-sensitivity-low mic-on mic-ready audio-input-microphone"),
        ("mic-off", "microphone-sensitivity-muted mic-off"),
        ("bell", "notifications notification-active notification-inactive notification-empty"), ("bell-off", "notifications-disabled notification-disabled"),
    ):
        add("status", names, symbol(G[glyph]))
    limited = p("M20.500 13.500v4", "M20.500 20.500h.1")
    locked = box(17, 17, 6, 4.5, 1.2, SOLID + ' stroke="none"') + '<path d="M18.500 17v-1.300a1.500 1.500 0 0 1 3 0V17" stroke-width="1.200"/>'
    for level, bars in ((0, 0), (20, 1), (40, 2), (60, 2), (80, 3), (100, 3)):
        add("status", f"network-wireless-{level}-limited", symbol(G[f"wifi-{bars}"] + limited))
        add("status", f"network-wireless-{level}-locked", symbol(G[f"wifi-{bars}"] + locked))
    slashed = symbol(G["bluetooth"].replace("/>", ' opacity=".45"/>') + p("M4 4l16 16"))
    add("status", "network-bluetooth-inactive network-bluetooth-inactive-symbolic bluetooth-disabled preferences-system-bluetooth-inactive preferences-system-bluetooth-inactive-symbolic", slashed)
    for glyph, names in (
        ("search", "edit-find search system-search"), ("settings", "configure settings-configure"),
        ("close", "window-close dialog-close tab-close"), ("minus", "window-minimize list-remove"), ("maximize", "window-maximize"), ("restore", "window-restore"),
        ("plus", "list-add"), ("check", "dialog-ok dialog-ok-apply checkmark"),
        ("left", "go-previous"), ("right", "go-next"), ("up", "go-up"), ("down", "go-down"),
        ("lock", "lock system-lock-screen"), ("power", "system-shutdown"), ("restart", "system-reboot view-refresh"), ("sleep", "system-suspend"), ("logout", "system-log-out"),
        ("play", "media-playback-start"), ("pause", "media-playback-pause"), ("halt", "media-playback-stop"), ("next", "media-skip-forward"), ("previous", "media-skip-backward"), ("record", "media-record"),
        ("copy", "edit-copy"), ("clipboard", "edit-paste"), ("bin", "edit-delete trash-empty"), ("dropper", "color-picker"), ("sun", "brightness-high brightness-low video-display-brightness"),
        ("keyboard", "configure-shortcuts input-keyboard-battery input-keyboard-brightness input-keyboard-color input-keyboard-virtual-on input-keyboard-virtual-off input-keyboard-virtual-show input-keyboard-virtual-hide"),
        ("mouse", "input-mouse-battery"), ("phone", "phone-battery kdeconnect-tray"), ("topbar", "configure-toolbars"), ("swap", "edit-find-replace"), ("funnel", "preferences-desktop-filter"),
        ("newfolder", "folder-new"), ("awake", "system-suspend-inhibited"), ("restart-dot", "update-low update-medium update-high"), ("check-ring", "update-none"),
        ("download", "download"), ("openfolder", "document-open document-open-folder"), ("clock", "document-open-recent"), ("house", "go-home"),
    ):
        add("actions", names, symbol(G[glyph]))

    # The same pairs for apps and devices.
    for glyph, names in (
        ("bin", "user-trash user-trash-full folder-trash"), ("openfolder", "folder-open"), ("monitor", "krfb computer monitor video-display preferences-desktop-display-randr"),
        ("doc", "applications-office x-office-document graphics-viewer-document"), ("note", "audio-x-generic elisa"), ("film", "applications-multimedia"),
        ("people", "system-users preferences-system-users"), ("globe", "network-workgroup applications-network internet-web-browser applications-internet"),
        ("server", "network-server"), ("disk", "drive drive-partition drive-harddisk drive-harddisk-root"), ("stick", "drive-removable-media drive-removable-media-usb drive-removable-media-usb-pendrive media-removable"), ("disc", "drive-optical media-optical"), ("card", "media-flash"),
        ("phone", "phone smartphone kdeconnect kdeconnect-tray"), ("tablet", "tablet computer-apple-ipad"), ("laptop", "computer-laptop"), ("printer", "printer"), ("mouse", "input-mouse"), ("keyboard", "input-keyboard input-keyboard-virtual preferences-desktop-keyboard-shortcut"),
        ("headphones", "audio-headphones audio-headset"), ("speaker", "audio-speakers audio-card"), ("gamepad", "input-gamepad applications-games"),
        ("terminal", "utilities-terminal yakuake"), ("settings", "applications-system preferences-system preferences-other"), ("grid", "applications-all"), ("wrench", "applications-utilities applications-accessories"),
        ("code", "applications-development"), ("palette", "applications-graphics color-management"), ("flask", "applications-science applications-engineering applications-education-science"), ("cap", "applications-education"),
        ("mail", "internet-mail kmail"), ("search", "preferences-system-search"), ("clipboard", "klipper"), ("nightlight", "redshift-status-on"), ("note-paper", "knotes"), ("ruler", "applications-education-mathematics"), ("camera", "camera-photo camera-web"), ("restart", "system-software-update system-upgrade"), ("bell", "preferences-desktop-notification"), ("bluetooth", "preferences-system-bluetooth preferences-system-bluetooth-activated"), ("wifi", "preferences-system-network network-wireless-hotspot"),
        ("shield", "preferences-security"), ("access", "preferences-desktop-accessibility"), ("language", "preferences-desktop-locale"), ("prism", "preferences-desktop-theme-global"), ("smile", "preferences-desktop-emoticons"),
        ("windows", "preferences-system-windows-move"), ("scanner", "preferences-devices-scanner"), ("puzzle", "preferences-plugin"), ("lock", "plasmavault"), ("folder", "system-file-manager"), ("pen", "kate"),
    ):
        add("actions", " ".join(f"{n}-symbolic" for n in names.split()), symbol(G[glyph]))


# --- index, output, self-check --------------------------------------------------------
CONTEXTS = {"apps": "Applications", "places": "Places", "devices": "Devices", "mimetypes": "MimeTypes", "status": "Status", "actions": "Actions"}


def index(name, packs, up=""):
    text = (f"[Icon Theme]\nName={name}\nComment=Liquid glass icons. Apps with their own logo come from the macOS-style theme you have installed, then Papirus or Breeze\n"
            f"Inherits={packs},hicolor\nExample=folder\nFollowsColorScheme=true\nDirectories={','.join(f'{up}{d}/scalable' for d in CONTEXTS)}\n")
    for d, context in CONTEXTS.items():
        text += f"\n[{up}{d}/scalable]\nContext={context}\nSize=64\nMinSize=16\nMaxSize=512\nType=Scalable\n"
    path = OUT.parent / name.replace(" ", "") / "index.theme"
    path.parent.mkdir(exist_ok=True)
    path.write_text(text)


def check():
    on_disk = {f"{f.parent.parent.name}/{f.stem}": f for f in OUT.rglob("*.svg*")}
    assert set(on_disk) == set(FILES) | {f"places/{n}" for n in KEEP}, set(on_disk) ^ set(FILES)
    names = [k.split("/")[1] for k in on_disk]
    assert len(names) == len(set(names)), [n for n in names if names.count(n) > 1]
    for name, f in on_disk.items():
        assert not f.is_symlink(), f"{name}: install.sh would drop a symlink"
        assert f.stat().st_size < 4096, f"{name} is {f.stat().st_size} bytes"
        text = gzip.decompress(f.read_bytes()).decode() if f.suffix == ".svgz" else f.read_text()
        root = ET.fromstring(text)
        ids = {e.get("id") for e in root.iter()}
        assert set(re.findall(r"url\(#(\w+)\)", text)) <= ids, f"{name}: missing gradient"


def shadowed():
    """Breeze names that KIconLoader would now answer with a shorter name of ours. Read the list before adding a short name."""
    ours, hits = {k.split("/")[1] for k in FILES} | KEEP, {}
    for name in sorted({f.stem for f in BREEZE.rglob("*.svg")} - ours):
        base = name
        while "-" in base:
            base = base.rsplit("-", 1)[0]
            if base in ours:
                hits.setdefault(base, []).append(name[len(base):])
                break
    for base, rest in hits.items():
        print(base, *rest)


if __name__ == "__main__":
    apps()
    places()
    devices()
    mimetypes()
    symbols()
    if "--shadowed" in sys.argv:
        sys.exit(shadowed())
    for d in CONTEXTS:
        for old in (OUT / d / "scalable").glob("*.svg*"):
            if old.stem not in KEEP:
                old.unlink()
    for name, art in FILES.items():
        line_art = "current-color-scheme" in art
        f = OUT / f"{name.replace('/', '/scalable/')}.svg{'z' if line_art else ''}"
        f.parent.mkdir(parents=True, exist_ok=True)
        f.write_bytes(gzip.compress(art.encode(), mtime=0) if line_art else art.encode())
    index("Hyaline", "MacTahoe-dark,WhiteSur-dark,Papirus-Dark,breeze-dark")
    # The same drawings; only the packs behind it differ, so there is no second copy of the files.
    index("Hyaline Light", "MacTahoe-light,WhiteSur-light,Papirus-Light,breeze", "../Hyaline/")
    check()
    print(f"{len(set(FILES.values()))} drawings, {len(FILES)} names, {sum(f.stat().st_size for f in OUT.rglob("*.svg*")) // 1024} KB")
