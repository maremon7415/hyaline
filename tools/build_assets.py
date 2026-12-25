#!/usr/bin/env python3
"""Generates every static asset in data/ (glyphs, Plasma theme SVGs, colours, shaders, wallpaper).

Run after changing a design token below; the output is committed so users never need this.
"""
import json
import random
import re
import shutil
import subprocess
import tempfile
from pathlib import Path
from types import SimpleNamespace

DATA = Path(__file__).resolve().parent.parent / "data"

# --- design tokens -----------------------------------------------------------
DARK = SimpleNamespace(
    BASE="22,24,31",        # glass tint and window background
    VIEW="28,31,39",        # text areas, lists
    RAISED="42,46,57",      # buttons
    TEXT="238,241,247", MUTED="154,162,178", ACCENT="79,157,255",
    RED="255,99,92", AMBER="255,190,71", GREEN="61,206,109", VISITED="176,148,255",
    VIEW2="32,35,44", RAISED2="50,55,68")   # the second colour of striped lists and pressed buttons
LIGHT = SimpleNamespace(
    BASE="244,246,250", VIEW="255,255,255", RAISED="228,232,240",
    TEXT="24,27,36", MUTED="88,96,113", ACCENT="20,104,224",
    RED="204,44,40", AMBER="152,88,0", GREEN="20,122,58", VISITED="118,72,208",
    VIEW2="247,249,252", RAISED2="216,221,232")
BASE, VIEW, RAISED, TEXT, MUTED, ACCENT, RED, AMBER, GREEN = (
    getattr(DARK, k) for k in "BASE VIEW RAISED TEXT MUTED ACCENT RED AMBER GREEN".split())
R_POPUP, R_DOCK, R_TIP, R_BAR = 18, 20, 10, 17


def write(path, text):
    p = DATA / path
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_text(text)


# --- glyphs: 24px grid, 1.8 stroke -------------------------------------------
def arcs(n):
    """Wi-Fi fan with n lit bars out of 3."""
    rows = ["M8.5 15.8a5 5 0 0 1 7 0", "M5.4 12.4a9.4 9.4 0 0 1 13.2 0", "M2.3 9a13.8 13.8 0 0 1 19.4 0"]
    out = '<circle cx="12" cy="19" r="1.5" fill="currentColor" stroke="none"/>'
    return out + "".join(f'<path d="{d}" opacity="{1 if i < n else .3}"/>' for i, d in enumerate(rows))


SPEAKER = '<path d="M11 5.5 6.8 9H4a1 1 0 0 0-1 1v4a1 1 0 0 0 1 1h2.8l4.2 3.5z" fill="currentColor"/>'
SLASH = '<path d="M4 4l16 16"/>'
BELL = '<path d="M6 16.5V11a6 6 0 0 1 12 0v5.5l1.5 1.5h-15z"/><path d="M10 20.8a2.2 2.2 0 0 0 4 0"/>'
CLOUD = 'M7 18.500a4.500 4.500 0 0 1-.4-9 6 6 0 0 1 11.500 1.300A3.900 3.900 0 0 1 17.500 18.500z'
MOON = '<path d="M20 14.2A8.3 8.3 0 0 1 9.8 4 8.3 8.3 0 1 0 20 14.2z"/>'


def p(*ds):
    return "".join(f'<path d="{d}"/>' for d in ds)


GLYPHS = {
    "logo": '<path d="M9.5 4.2 3.9 9.8a3 3 0 0 0 0 4.3l5.6 5.7a3 3 0 0 0 4.2 0" opacity=".55"/>'
            '<path d="M13.4 5.6 9 10a2.8 2.8 0 0 0 0 4l4.4 4.4a2.8 2.8 0 0 0 4 0l4-4.4a2.8 2.8 0 0 0 0-4l-4-4.4a2.8 2.8 0 0 0-4 0z" fill="currentColor"/>',
    "wifi-0": arcs(0), "wifi-1": arcs(1), "wifi-2": arcs(2), "wifi-3": arcs(3),
    "wifi-off": arcs(0) + SLASH,
    "ethernet": p("M12 3v6", "M5 15v-3a2 2 0 0 1 2-2h10a2 2 0 0 1 2 2v3", "M12 9v6")
                + "".join(f'<rect x="{x}" y="15" width="4.6" height="4.6" rx="1.2"/>' for x in (2.7, 9.7, 16.7)),
    "bluetooth": p("M7 7.5l10 9-5 4.5V3l5 4.5-10 9"),
    "volume-0": SPEAKER, "volume-1": SPEAKER + p("M14.5 9.6a3.6 3.6 0 0 1 0 4.8"),
    "volume-2": SPEAKER + p("M14.5 9.6a3.6 3.6 0 0 1 0 4.8", "M17.2 7a7.2 7.2 0 0 1 0 10"),
    "volume-muted": SPEAKER + p("M15 9.5l5 5", "M20 9.5l-5 5"),
    "mic": '<rect x="9" y="3" width="6" height="11" rx="3"/>' + p("M5.5 11.5a6.5 6.5 0 0 0 13 0", "M12 18v3"),
    "mic-off": '<rect x="9" y="3" width="6" height="11" rx="3"/>' + p("M5.5 11.5a6.5 6.5 0 0 0 13 0", "M12 18v3") + SLASH,
    "sun": '<circle cx="12" cy="12" r="4" fill="currentColor"/>'
           + p("M12 2.5v2", "M12 19.5v2", "M2.5 12h2", "M19.5 12h2", "M5.3 5.3l1.4 1.4", "M17.3 17.3l1.4 1.4", "M18.7 5.3l-1.4 1.4", "M6.7 17.3l-1.4 1.4"),
    "contrast": '<circle cx="12" cy="12" r="8.500"/><path d="M12 7a5 5 0 0 1 0 10z" fill="currentColor"/>',
    "nightlight": MOON, "bell": BELL, "bell-off": BELL + SLASH,
    "awake": p("M5 9h11v6a4 4 0 0 1-4 4H9a4 4 0 0 1-4-4z", "M16 10.5h1.5a2.5 2.5 0 0 1 0 5H16", "M8.5 3v2.5", "M12.5 3v2.5"),
    "plane": p("M10.5 13.5 3 11l1.3-1.3 7 .3 4.6-4.6c1-1 2.6-1.4 3.2-.8s.2 2.200-.8 3.200L13.700 12.400l.3 7L12.700 20.700z"),
    "gauge": p("M4.200 17.500a9 9 0 1 1 15.600 0", "M12 13.500l4-4.500") + '<circle cx="12" cy="14" r="1.400" fill="currentColor"/>',
    "leaf": p("M5 19c0-9 5-13.500 15-14 .5 9-4 14.500-11 14.500-1.500 0-3-.5-4-1.500z", "M4 21c2-5 5-8 9.500-10.500"),
    "bolt": '<path d="M13 3 5.500 13.500h5L10 21l8-11h-5.500z" fill="currentColor"/>',
    "camera": p("M4 9V6a2 2 0 0 1 2-2h3", "M15 4h3a2 2 0 0 1 2 2v3", "M20 15v3a2 2 0 0 1-2 2h-3", "M9 20H6a2 2 0 0 1-2-2v-3") + '<circle cx="12" cy="12" r="3"/>',
    "dropper": p("M13 7.500 16.500 4a2.500 2.500 0 0 1 3.500 3.500L16.500 11", "M11.500 6l6.500 6.500", "M13.500 8 5 16.500V19h2.500L16 10.500"),
    "clipboard": '<rect x="5" y="5" width="14" height="16" rx="2.500"/><rect x="9" y="3" width="6" height="4" rx="1.500" fill="currentColor"/>' + p("M9 12h6", "M9 16h4"),
    "lock": '<rect x="5" y="10.500" width="14" height="10" rx="2.500"/>' + p("M8 10.500V8a4 4 0 0 1 8 0v2.500"),
    "sleep": MOON + p("M15 4h4.500L15 9h4.500"),
    "restart": p("M19.500 12a7.500 7.500 0 1 1-2.200-5.300L20 9", "M20 4v5h-5"),
    "power": p("M12 3v8", "M7 6.500a7.700 7.700 0 1 0 10 0"),
    "logout": p("M10 4H7a2 2 0 0 0-2 2v12a2 2 0 0 0 2 2h3", "M10 12h10", "M16.500 8.500 20 12l-3.500 3.500"),
    "settings": p("M4 8h8", "M18 8h2", "M4 16h2", "M12 16h8") + '<circle cx="15" cy="8" r="2.600"/><circle cx="9" cy="16" r="2.600"/>',
    "search": '<circle cx="10.500" cy="10.500" r="6.500"/>' + p("M15.500 15.500 20.500 20.500"),
    "play": '<path d="M8 5.200v13.600a.8.8 0 0 0 1.200.7l10.600-6.800a.8.8 0 0 0 0-1.400L9.200 4.500A.8.8 0 0 0 8 5.200z" fill="currentColor"/>',
    "pause": '<rect x="6.500" y="5" width="3.600" height="14" rx="1.200" fill="currentColor"/><rect x="13.900" y="5" width="3.600" height="14" rx="1.200" fill="currentColor"/>',
    "next": '<path d="M5 6v12l9-6z" fill="currentColor"/>' + p("M18 6v12"),
    "previous": '<path d="M19 6v12l-9-6z" fill="currentColor"/>' + p("M6 6v12"),
    "chevron-left": p("M14.500 5.500 8 12l6.500 6.500"), "chevron-right": p("M9.500 5.500 16 12l-6.500 6.500"),
    "check": p("M5 12.500l4.500 4.500L19 7.500"),
    "note": p("M8 18V6l11-2v12") + '<circle cx="5.500" cy="18" r="2.500" fill="currentColor"/><circle cx="16.500" cy="16" r="2.500" fill="currentColor"/>',
    "calculator": '<rect x="5" y="3" width="14" height="18" rx="2.500"/>' + p("M8.500 7.500h7", "M8.700 12h.1", "M12 12h.1", "M15.300 12h.1", "M8.700 16.500h.1", "M12 16.500h.1", "M15.300 16.500h.1"),
    "folder": p("M3 18V7a2 2 0 0 1 2-2h4l2.500 2.500H19a2 2 0 0 1 2 2V18a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z"),
    "terminal": '<rect x="3" y="4.500" width="18" height="15" rx="2.500"/>' + p("M7 9.500l3 2.500-3 2.500", "M12.500 15H17"),
    "monitor": '<rect x="3" y="4" width="18" height="12.500" rx="2.500"/>' + p("M12 16.500V20", "M8 20h8"),
    "bag": p("M5 8h14l1 11a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2z", "M8.500 11V7a3.500 3.500 0 0 1 7 0v4"),
    "cloud": p(CLOUD),
    "cloud-sun": p("M9 3v1.500", "M3 9h1.500", "M4.800 4.800l1 1", "M13.200 4.800l-1 1", "M6.200 11.200A3.500 3.500 0 1 1 12 7.600") + f'<g transform="translate(4.500 4.500) scale(.8)"><path d="{CLOUD}" fill="currentColor"/></g>',
    "cloud-moon": f'<g transform="translate(10 0) scale(.5)">{MOON}</g>' + f'<g transform="translate(1 4.500) scale(.86)"><path d="{CLOUD}" fill="currentColor"/></g>',
    "rain": f'<g transform="translate(0 -3.500)">{p(CLOUD)}</g>' + p("M8 18l-1 3", "M12.500 18l-1 3", "M17 18l-1 3"),
    "snow": f'<g transform="translate(0 -3.500)">{p(CLOUD)}</g>' + p("M8 19h.1", "M12 18.500h.1", "M16 19h.1", "M10 21.500h.1", "M14 21.500h.1"),
    "storm": f'<g transform="translate(0 -3.500)">{p(CLOUD)}</g>' + '<path d="M13 13l-3.500 5H12l-1 4 3.800-5.500H12.200z" fill="currentColor"/>',
    "fog": f'<g transform="translate(0 -4)">{p(CLOUD)}</g>' + p("M5 18h14", "M8 21.200h8"),
    "dot": '<circle cx="12" cy="12" r="9" fill="currentColor"/>',
    "drive": p("M8 9V3.500h8V9") + '<rect x="6" y="9" width="12" height="11.500" rx="2.600"/>' + p("M11 5.800v.4", "M13 5.800v.4"),
    "eject": p("M12 5l6.500 8.500h-13z", "M5.500 18.500h13"),
    "trash": p("M4.5 7h15M9.5 7V4.8a1 1 0 0 1 1-1h3a1 1 0 0 1 1 1V7", "M6.5 7l.8 11.6a1.6 1.6 0 0 0 1.6 1.5h6.2a1.6 1.6 0 0 0 1.6-1.5L17.5 7", "M10.2 11v5M13.8 11v5"),
    "plus": p("M12 5v14", "M5 12h14"), "close": p("M6 6l12 12", "M18 6 6 18"),
    "down": p("M12 4v15", "M6 13l6 6 6-6"), "up": p("M12 20V5", "M6 11l6-6 6 6"),
    "pin": p("M12 21s7-6.200 7-11.500a7 7 0 0 0-14 0C5 14.800 12 21 12 21z") + '<circle cx="12" cy="9.500" r="2.400"/>',
    "palette": p("M12 3a9 9 0 0 0 0 18c1.400 0 2-.9 2-1.900 0-1.300-1-1.600-1-2.700s.8-1.900 2-1.900h2.500A3.500 3.500 0 0 0 21 11c0-4.500-4-8-9-8z")
               + "".join(f'<circle cx="{x}" cy="{y}" r="1.300" fill="currentColor" stroke="none"/>' for x, y in ((7.6, 12), (9.4, 7.8), (14, 7.2))),
    "dock": '<rect x="2.500" y="13" width="19" height="7.500" rx="3"/>' + "".join(f'<rect x="{x}" y="15.300" width="2.900" height="2.900" rx=".9" fill="currentColor" stroke="none"/>' for x in (5.5, 10.55, 15.6)) + p("M12 3.500v5.500", "M9.500 6.700 12 9.200l2.500-2.500"),
    "topbar": '<rect x="2.500" y="4" width="19" height="16" rx="3"/><rect x="8" y="6.300" width="8" height="3.400" rx="1.700" fill="currentColor" stroke="none"/>',
    "window": '<rect x="3" y="4.500" width="18" height="15" rx="3"/>' + p("M3 9.500h18") + "".join(f'<circle cx="{x}" cy="7" r=".9" fill="currentColor" stroke="none"/>' for x in (6, 8.7, 11.4)),
    "drop": p("M12 3s6.500 6.800 6.500 11.400a6.500 6.500 0 0 1-13 0C5.500 9.800 12 3 12 3z", "M8.800 14.600a3.300 3.300 0 0 0 2.700 3.200"),
    "widgets": '<rect x="3.500" y="3.500" width="7.200" height="7.200" rx="2"/><rect x="13.300" y="3.500" width="7.200" height="17" rx="2"/><rect x="3.500" y="13.300" width="7.200" height="7.200" rx="2"/>',
    "clock": '<circle cx="12" cy="12" r="8.500"/>' + p("M12 7v5l3.300 2"),
    "calendar": '<rect x="3.500" y="5" width="17" height="15.500" rx="3"/>' + p("M3.500 10h17", "M8 3v3.500", "M16 3v3.500"),
    "branch": '<circle cx="7" cy="5.500" r="2.300"/><circle cx="7" cy="18.500" r="2.300"/><circle cx="17" cy="8" r="2.300"/>' + p("M7 7.800v8.400", "M17 10.300c0 3.200-3 3.700-6 3.900-2.200.2-4 .7-4 2"),
    "heatmap": "".join(f'<rect x="{3.5 + 6 * (i % 3)}" y="{3.5 + 6 * (i // 3)}" width="5" height="5" rx="1.500" fill="currentColor" stroke="none" opacity="{o}"/>' for i, o in enumerate((1, .35, .7, .35, 1, .35, .7, .7, 1))),
    "battery": '<rect x="2.500" y="7.500" width="16.500" height="9" rx="2.800"/><rect x="5" y="10" width="7.500" height="4" rx="1" fill="currentColor" stroke="none"/>' + p("M21.600 10.800v2.400"),
    "pencil": p("M4 20l1-4.500L16.200 4.300a2 2 0 0 1 2.900 0l.6.600a2 2 0 0 1 0 2.900L8.500 19z", "M14 6.500l3.500 3.500"),
    "prism": p("M12 4.500 4.500 18.500h15z", "M2.500 13.500l6-2", "M15 11l6.500 1", "M15.800 13.300l5.200 2.200"),
    "laptop": '<rect x="4.500" y="5" width="15" height="10.500" rx="2"/>' + p("M2.500 19h19"),
    "mouse": '<rect x="7" y="3" width="10" height="18" rx="5"/>' + p("M12 7v3.200"),
    "keyboard": '<rect x="2.500" y="6.500" width="19" height="11.500" rx="2.500"/>' + p("M6.500 10.300h.1", "M10.200 10.300h.1", "M13.900 10.300h.1", "M17.500 10.300h.1", "M8.500 14.200h7"),
    "headphones": p("M4 16v-3.500a8 8 0 0 1 16 0V16") + "".join(f'<rect x="{x}" y="13.500" width="4" height="7" rx="1.700" fill="currentColor"/>' for x in (3, 17)),
    "gamepad": p("M7.500 7h9a5 5 0 0 1 4.900 4.100l.9 4.700a2.300 2.300 0 0 1-4.100 1.700L16 15H8l-2.200 2.500a2.300 2.300 0 0 1-4.100-1.700l.9-4.700A5 5 0 0 1 7.500 7z", "M8 9.500v3", "M6.500 11h3", "M15.800 11h.1"),
    "phone": '<rect x="6.500" y="2.500" width="11" height="19" rx="2.800"/>' + p("M11 5.300h2"),
    "phone-ring": '<rect x="8" y="4" width="8" height="16" rx="2.200"/>' + p("M4.800 8.500v7", "M19.200 8.500v7", "M2 10.500v3", "M22 10.500v3"),
    "file-send": p("M13 3H7.500a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h9a2 2 0 0 0 2-2V8.500z", "M12 17.500v-6.500", "M9.300 13.500 12 10.800l2.700 2.700"),
    "photo": '<rect x="3" y="4.500" width="18" height="15" rx="3"/><circle cx="8.300" cy="9.500" r="1.500" fill="currentColor"/>' + p("M4 17.500l4.800-4.300 3.200 2.800 3.500-4 5 4.700"),
    "stop": '<path d="M8 3h8l5 5v8l-5 5H8l-5-5V8z"/>' + p("M9 9l6 6", "M15 9l-6 6"),
}


def glyphs():
    for name, body in GLYPHS.items():
        write(f"icons/hicolor/scalable/actions/hyaline-{name}-symbolic.svg",
              '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" '
              'stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" '
              f'color="#fff">{body}</svg>\n')


def trash():
    """The dock's only non-app icon, drawn as a frosted can so it sits with the glass."""
    can = '<path d="M13 17h38l-3.600 38a6 6 0 0 1-6 5.400H22.600a6 6 0 0 1-6-5.400z" fill="url(#b)" stroke="#fff" stroke-opacity=".55" stroke-width="1.200"/>'
    ribs = "".join(f'<path d="M{a} 25l{b} 27" stroke="#fff" stroke-opacity=".5" stroke-width="2.400" stroke-linecap="round"/>' for a, b in ((23.5, 1.7), (32, 0), (40.5, -1.7)))
    lid = '<rect x="10" y="11" width="44" height="6.500" rx="3.200" fill="#eef3ff" fill-opacity=".92"/><path d="M26 11V8.500A2.500 2.500 0 0 1 28.500 6h7A2.500 2.500 0 0 1 38 8.500V11" fill="none" stroke="#eef3ff" stroke-width="3"/>'
    paper = '<path d="M18 17l4-9 9 3 6-6 9 12z" fill="#fff"/><path d="M24 17l7-6 4 6z" fill="#cfdcf5"/>'
    head = ('<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64"><defs><linearGradient id="b" x1="0" y1="0" x2="0" y2="1">'
            '<stop offset="0" stop-color="#dfe9ff" stop-opacity=".62"/><stop offset="1" stop-color="#8fa6d6" stop-opacity=".62"/></linearGradient></defs>')
    write("icons/Hyaline/places/scalable/user-trash.svg", f"{head}{can}{ribs}{lid}</svg>\n")
    write("icons/Hyaline/places/scalable/user-trash-full.svg", f"{head}{paper}{can}{ribs}</svg>\n")


# --- Plasma FrameSvg ----------------------------------------------------------
def css(t):
    return ('<defs><style id="current-color-scheme" type="text/css">'
            f'.ColorScheme-Background{{color:rgb({t.BASE});}}.ColorScheme-Text{{color:rgb({t.TEXT});}}'
            f'.ColorScheme-Highlight{{color:rgb({t.ACCENT});}}</style></defs>')


class Sheet:
    """Collects FrameSvg elements, laid out left to right so nothing overlaps."""
    theme = "Hyaline"
    tokens = DARK

    def __init__(self):
        self.x, self.out, self.defs = 10, [], []

    def add(self, id_, w, h, body):
        self.out.append(f'<g id="{id_}" transform="translate({self.x} 10)">{body}</g>')
        self.x += w + 10

    def hint(self, id_, w=1, h=1):
        self.add(id_, w, h, f'<rect width="{w}" height="{h}" fill="#f0f"/>')

    def frame(self, prefix, r, fill, margins, cls="Background", rim=(0, 0), bottom=None, mask=False):
        """rim = (top alpha, bottom alpha) of the 1px inner highlight."""
        pre = prefix + "-" if prefix else ""
        t, b = rim
        # "Smoke" is a fixed mid grey: it lifts dark backgrounds and dims white ones, so white marks stay visible.
        fixed = {"Smoke": "#8a92a4", "Shade": "#000"} if self.tokens is DARK else {"Smoke": "#eef2f9", "Shade": "#fff"}
        fixed = fixed.get(cls)
        paint = f'fill="{fixed}" fill-opacity="{fill}"' if fixed else f'class="ColorScheme-{cls}" fill="currentColor" fill-opacity="{fill}"'
        e = 16  # edge tile length
        gid = f"g{len(self.defs)}"
        if t or b:
            self.defs.append(f'<linearGradient id="{gid}t" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity="{t}"/><stop offset="1" stop-color="#fff" stop-opacity="{b}"/></linearGradient>')
        ring = f"M0 {r}A{r} {r} 0 0 1 {r} 0V1A{r-1} {r-1} 0 0 0 1 {r}Z"
        for name, sx, sy in (("topleft", 1, 1), ("topright", -1, 1), ("bottomleft", 1, -1), ("bottomright", -1, -1)):
            tf = f'transform="translate({0 if sx > 0 else r} {0 if sy > 0 else r}) scale({sx} {sy})"'
            glow = f"url(#{gid}t)" if sy > 0 else "#fff"
            body = f'<path {tf} d="M0 {r}A{r} {r} 0 0 1 {r} 0V{r}Z" {paint}/>'
            if t or b:
                body += f'<path {tf} d="{ring}" fill="{glow}"' + ("" if sy > 0 else f' fill-opacity="{b}"') + "/>"
            self.add(pre + name, r, r, body)
        for name, w, h, rx, ry, rw, rh, a in (("top", e, r, 0, 0, e, 1, t), ("bottom", e, r, 0, r - 1, e, 1, b),
                                              ("left", r, e, 0, 0, 1, e, b), ("right", r, e, r - 1, 0, 1, e, b)):
            body = f'<rect width="{w}" height="{h}" {paint}/>'
            if a:
                body += f'<rect x="{rx}" y="{ry}" width="{rw}" height="{rh}" fill="#fff" fill-opacity="{a}"/>'
            if name == "bottom" and bottom:
                body += bottom
            self.add(pre + name, w, h, body)
        self.add(pre + "center", e, e, f'<rect width="{e}" height="{e}" {paint}/>')
        if mask:
            self.frame(pre + "mask", r, 1, None)
        if margins is not None:
            for side, m in zip(("top", "right", "bottom", "left"), margins):
                w, h = (1, m) if side in ("top", "bottom") else (m, 1)
                self.hint(f"{pre}hint-{side}-margin", w, h)

    def shadow(self, s, r, alpha):
        """Soft drop shadow of size s around a frame with corner radius r, hollow inside the curve."""
        alpha *= .5 if self.tokens is LIGHT else 1  # on a bright desktop the same shadow looks like dirt
        R = s + r
        stops = lambda lo: "".join(
            f'<stop offset="{lo + (1 - lo) * i / 8:.4f}" stop-opacity="{alpha * (1 - i / 8) ** 2.4:.4f}"/>' for i in range(9))
        cut = f'<stop offset="{r / R - .001:.4f}" stop-opacity="0"/>'
        self.defs.append(f'<radialGradient id="shc" gradientUnits="userSpaceOnUse" cx="{R}" cy="{R}" r="{R}">{cut}{stops(r / R)}</radialGradient>')
        self.defs.append(f'<linearGradient id="shs" gradientUnits="userSpaceOnUse" x1="0" y1="{s}" x2="0" y2="0">{stops(0)}</linearGradient>')
        for name, tf in (("topleft", ""), ("topright", f"translate({R} 0) scale(-1 1)"),
                         ("bottomleft", f"translate(0 {R}) scale(1 -1)"), ("bottomright", f"translate({R} {R}) scale(-1 -1)")):
            self.add("shadow-" + name, R, R, f'<rect width="{R}" height="{R}" fill="url(#shc)" transform="{tf}"/>')
        for name, w, h, tf in (("top", 16, s, ""), ("bottom", 16, s, f"translate(0 {s}) scale(1 -1)"),
                               ("left", s, 16, "matrix(0 1 1 0 0 0)"), ("right", s, 16, f"matrix(0 1 -1 0 {s} 0)")):
            self.add("shadow-" + name, w, h, f'<rect width="16" height="{s}" fill="url(#shs)" transform="{tf}"/>')
        self.add("shadow-center", 16, 16, '<rect width="16" height="16" fill-opacity="0"/>')
        for side in ("top", "right", "bottom", "left"):
            w, h = (1, s) if side in ("top", "bottom") else (s, 1)
            self.hint(f"shadow-hint-{side}-margin", w, h)

    def save(self, *paths):
        svg = (f'<svg xmlns="http://www.w3.org/2000/svg" width="{self.x}" height="120" viewBox="0 0 {self.x} 120">'
               f'{css(self.tokens)}<defs>{"".join(self.defs)}</defs>{"".join(self.out)}</svg>\n')
        for path in paths:
            write(f"plasma/desktoptheme/{self.theme}/{path}", svg)


def panel(solid=False, shade=.30):
    s = Sheet()
    if not solid:
        # Top bar: no surface of its own. The engine colours it while attached, kit/BarShape.qml draws "pill" while it floats.
        s.frame("north", R_BAR, .04, (2, 10, 2, 10), cls="Shade", mask=True)
        s.frame("pill", R_BAR, shade, None, cls="Shade", rim=(.46, .16))
    else:
        s.frame("north", 2, 1, (2, 10, 2, 10), mask=True)
    # Dock and any other edge: a floating capsule. At the bottom it is bare glass, the dock lays "smoke" or "slab" on it.
    for prefix in ("south", "west", "east", ""):
        s.frame(prefix, R_DOCK, 1 if solid else .02 if prefix == "south" else .30, (6, 8, 6, 8), cls="Background" if solid else "Smoke", rim=(.60, .22), mask=True)
    s.frame("smoke", R_DOCK, 1, None, cls="Smoke")
    s.frame("slab", R_DOCK, 1, None, cls="Background", rim=(.30, .12))
    for side in ("top", "right", "bottom", "left"):
        s.hint(f"floating-hint-{side}-margin", 8, 8)
        s.hint(f"thick-hint-{side}-margin", 4, 4)
    s.add("floating-center", 16, 16, '<rect width="16" height="16" fill-opacity="0"/>')
    s.add("thick-center", 16, 16, '<rect width="16" height="16" fill-opacity="0"/>')
    s.shadow(20, R_DOCK, .30)
    return s


def popup(fill, r, margin, shadow):
    s = Sheet()
    s.frame("", r, fill, (margin,) * 4, rim=(.58, .18), mask=True)
    s.shadow(shadow, r, .42)
    return s


def tasks():
    s = Sheet()
    # The bottom edge is stretched across the icon, so the running mark is a short centred bar.
    r = 13
    dot = lambda c, a: f'<rect x="4" y="{r - 3}" width="8" height="3" rx="1.5" fill="rgb({c})" fill-opacity="{a}"/>'
    t = s.tokens
    for name, fill, bottom in (("normal", 0, dot(t.TEXT, .45)), ("minimized", 0, dot(t.TEXT, .22)), ("hover", .10, None),
                               ("focus", .13, dot(t.ACCENT, 1)), ("attention", .16, dot(t.AMBER, 1)), ("progress", .22, None)):
        s.frame(name, r, fill, (5, 5, 5, 5), cls="Text", bottom=bottom)
    s.hint("hint-stretch-borders")
    s.save("widgets/tasks.svg")


def tabbar():
    """Also drawn behind a panel applet while its popup is open, so it must stay a soft fill, not a line."""
    s = Sheet()
    for side in ("north", "south", "east", "west"):
        s.frame(f"{side}-active-tab", 14, .07, (4, 4, 4, 4), cls="Text")
    s.save("widgets/tabbar.svg")


# Glass looks offered in "Customize Hyaline": popup, widget and tooltip tint, then the top bar's shade. The dock has its own setting.
# App windows get theirs from hyaline/look.sh, the titlebar from the same place.
# The light ones are denser: dark text over somebody's dark window needs more milk than white text needs smoke.
LOOKS = {"Hyaline": (DARK, .38, .60, .55, .30),
         "HyalineClear": (DARK, .20, .42, .42, .12),
         "HyalineTinted": (DARK, .70, .82, .80, .56),
         "HyalineLight": (LIGHT, .58, .68, .74, .46),
         "HyalineLightClear": (LIGHT, .40, .52, .60, .30),
         "HyalineLightTinted": (LIGHT, .80, .86, .88, .70)}


def plasma_theme(name, tokens, sheet, card, tip, shade):
    Sheet.theme, Sheet.tokens = name, tokens
    panel(shade=shade).save("widgets/panel-background.svg", "translucent/widgets/panel-background.svg")
    panel(solid=True).save("solid/widgets/panel-background.svg", "opaque/widgets/panel-background.svg")
    popup(sheet, R_POPUP, 12, 40).save("dialogs/background.svg", "translucent/dialogs/background.svg")
    popup(.97, R_POPUP, 12, 40).save("solid/dialogs/background.svg", "opaque/dialogs/background.svg")
    popup(card, R_POPUP, 12, 24).save("widgets/background.svg", "translucent/widgets/background.svg")
    # the "transparent background" button of a widget; without this file Breeze's grey box shows up
    popup(card / 3, R_POPUP, 12, 10).save("widgets/translucentbackground.svg", "translucent/widgets/translucentbackground.svg")
    popup(tip, R_TIP, 8, 18).save("widgets/tooltip.svg", "translucent/widgets/tooltip.svg")
    popup(.97, R_TIP, 8, 18).save("solid/widgets/tooltip.svg", "opaque/widgets/tooltip.svg")
    tasks()
    tabbar()
    write(f"plasma/desktoptheme/{name}/metadata.json", json.dumps({
        "KPlugin": {"Id": name, "Name": re.sub(r"(?<!^)(?=[A-Z])", " ", name), "Description": "Liquid glass panels and popups",
                    "License": "GPL-3.0-or-later", "Version": "0.4.0", "Category": ""},
        "X-Plasma-API": "5.0"}, indent=4) + "\n")
    write(f"plasma/desktoptheme/{name}/plasmarc",
          "[AdaptiveTransparency]\nenabled=false\n\n[BlurBehindEffect]\nenabled=true\n\n[ContrastEffect]\nenabled=false\n")


# --- colours ------------------------------------------------------------------
def foregrounds(t):
    return {"ForegroundActive": t.ACCENT, "ForegroundInactive": t.MUTED, "ForegroundLink": t.ACCENT, "ForegroundNegative": t.RED,
            "ForegroundNeutral": t.AMBER, "ForegroundNormal": t.TEXT, "ForegroundPositive": t.GREEN, "ForegroundVisited": t.VISITED,
            "DecorationFocus": t.ACCENT, "DecorationHover": t.ACCENT}


def colours(name, t):
    sets = {"Window": (t.BASE, t.VIEW), "View": (t.VIEW, t.VIEW2), "Button": (t.RAISED, t.RAISED2), "Tooltip": (t.VIEW, t.BASE),
            "Complementary": (t.BASE, t.VIEW), "Header": (t.BASE, t.VIEW), "Selection": ("41,113,212", "52,130,232")}
    out = [f"[General]\nColorScheme={name}\nName={name.replace('Hyaline', 'Hyaline ')}\nshadeSortColumn=true\n",
           "[KDE]\ncontrast=2\n",
           f"[WM]\nactiveBackground={t.BASE}\nactiveBlend={t.TEXT}\nactiveForeground={t.TEXT}\n"
           f"inactiveBackground={t.BASE}\ninactiveBlend={t.MUTED}\ninactiveForeground={t.MUTED}\n"]
    scheme = name
    for name, (normal, alt) in sets.items():
        c = foregrounds(t)
        if name == "Selection":
            c.update(ForegroundNormal="255,255,255", ForegroundActive="255,255,255", ForegroundInactive="214,229,250", ForegroundLink="255,255,255")
        lines = [f"BackgroundNormal={normal}", f"BackgroundAlternate={alt}"] + [f"{k}={v}" for k, v in c.items()]
        out.append(f"[Colors:{name}]\n" + "\n".join(sorted(lines)) + "\n")
    for name, amount in (("Disabled", ".35"), ("Inactive", "0")):
        out.append(f"[ColorEffects:{name}]\nColor={t.BASE}\nColorAmount=0\nColorEffect=0\nContrastAmount={amount}\nContrastEffect=1\nIntensityAmount=0\nIntensityEffect=0\n")
    write(f"color-schemes/{scheme}.colors", "\n".join(out))


# --- wallpaper: folded sheets of light, so the glass has edges to bend ---------
def wallpaper(folder, sky, shade, depth, sheets):
    rnd = random.Random(11)
    w, h = 2560, 1440
    grads, body = "", ""
    for i, (left, mid, right) in enumerate(sheets):
        y0 = 120 + i * 185
        pts = [(x, y0 + rnd.uniform(-120, 120) + (w / 2 - x) * .16) for x in range(-400, w + 800, 640)]
        d = f"M{pts[0][0]} {pts[0][1]:.0f}"
        for a, b in zip(pts, pts[1:]):
            mx = (a[0] + b[0]) / 2
            d += f"C{mx} {a[1]:.0f} {mx} {b[1]:.0f} {b[0]} {b[1]:.0f}"
        shape = f"{d}L{w + 800} {h + 900}L-400 {h + 900}Z"
        grads += (f'<linearGradient id="c{i}"><stop offset=".05" stop-color="{left}"/><stop offset=".5" stop-color="{mid}"/><stop offset=".9" stop-color="{right}"/></linearGradient>'
                  f'<linearGradient id="d{i}" gradientUnits="userSpaceOnUse" x1="0" y1="{y0 - 120}" x2="90" y2="{y0 + 330}">'
                  '<stop offset="0" stop-color="#fff" stop-opacity=".16"/><stop offset=".3" stop-color="'
                  f'{shade}" stop-opacity="0"/><stop offset="1" stop-color="{shade}" stop-opacity="{depth}"/></linearGradient>')
        body += (f'<path d="{shape}" fill="url(#c{i})"/><path d="{shape}" fill="url(#d{i})"/>'
                 f'<path d="{d}" fill="none" stroke="#fff" stroke-opacity=".22" stroke-width="2"/>')
    svg = (f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}"><defs>{grads}</defs>'
           f'<rect width="{w}" height="{h}" fill="{sky}"/>{body}</svg>')
    out = DATA / f"wallpapers/Hyaline/contents/{folder}/2560x1440.jpg"
    out.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile("w", suffix=".svg") as f:
        f.write(svg)
        f.flush()
        png = subprocess.run(["rsvg-convert", f.name], check=True, capture_output=True).stdout
    subprocess.run(["magick", "png:-", "-seed", "1", "-attenuate", ".12", "+noise", "Gaussian", "-quality", "92", str(out)], input=png, check=True)
    write("wallpapers/Hyaline/metadata.json", json.dumps({"KPlugin": {"Id": "Hyaline", "Name": "Hyaline", "License": "CC-BY-SA-4.0",
                                                                    "Authors": [{"Name": "Hyaline contributors"}]}}, indent=4) + "\n")


def launcher():
    """The dock's app launcher: droplets of colour on a pane of milk glass."""
    colours = ("#ff6f69", "#ffb347", "#ffe066", "#5fd98a", "#4f9dff", "#56cde2", "#b094ff", "#ff8fc7", "#9fb0cc")
    dots = "".join(f'<rect x="{13.5 + 13.5 * (i % 3)}" y="{13.5 + 13.5 * (i // 3)}" width="10" height="10" rx="3.600" fill="{c}"/>'
                   f'<rect x="{15.5 + 13.5 * (i % 3)}" y="{14.6 + 13.5 * (i // 3)}" width="6" height="2.400" rx="1.200" fill="#fff" fill-opacity=".55"/>'
                   for i, c in enumerate(colours))
    write("icons/hicolor/scalable/apps/hyaline-apps.svg",
          '<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64"><defs><linearGradient id="g" x1="0" y1="0" x2="0" y2="1">'
          '<stop offset="0" stop-color="#fbfdff"/><stop offset="1" stop-color="#ccd8ee"/></linearGradient></defs>'
          '<rect x="4" y="4" width="56" height="56" rx="13.500" fill="url(#g)"/>'
          f'<rect x="4.600" y="4.600" width="54.800" height="54.800" rx="13" fill="none" stroke="#fff" stroke-opacity=".8" stroke-width="1.200"/>{dots}</svg>\n')
    # and the icon of "Customize Hyaline": a drop holding the accent colours
    write("icons/hicolor/scalable/apps/hyaline-customize.svg",
          '<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64"><defs><linearGradient id="g" x1="0" y1="0" x2="1" y2="1">'
          '<stop offset="0" stop-color="#4f9dff"/><stop offset=".5" stop-color="#8d6bff"/><stop offset="1" stop-color="#ff6bb0"/></linearGradient>'
          '<linearGradient id="d" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity=".98"/><stop offset="1" stop-color="#fff" stop-opacity=".62"/></linearGradient></defs>'
          '<rect x="4" y="4" width="56" height="56" rx="13.500" fill="url(#g)"/>'
          '<rect x="4.600" y="4.600" width="54.800" height="54.800" rx="13" fill="none" stroke="#fff" stroke-opacity=".45" stroke-width="1.200"/>'
          '<path d="M32 13s13 13.500 13 23.500a13 13 0 0 1-26 0C19 26.500 32 13 32 13z" fill="url(#d)"/>'
          '<path d="M24.500 37a7.500 7.500 0 0 0 6 7" fill="none" stroke="#8d6bff" stroke-opacity=".75" stroke-width="2.600" stroke-linecap="round"/></svg>\n')


def shaders():
    qsb = shutil.which("qsb") or "/usr/lib/qt6/bin/qsb"
    out = DATA / "hyaline/kit"
    out.mkdir(parents=True, exist_ok=True)
    for src in (DATA.parent / "shaders").glob("*.frag"):
        subprocess.run([qsb, "--glsl", "100 es,120,150,300 es", "-o", str(out / f"{src.name}.qsb"), str(src)], check=True)


if __name__ == "__main__":
    glyphs()
    launcher()
    trash()
    for look in LOOKS.items():
        plasma_theme(look[0], *look[1])
    colours("HyalineDark", DARK)
    colours("HyalineLight", LIGHT)
    shaders()
    # back to front: left, middle, right colour. Plasma shows "images_dark" while the colour scheme is dark.
    wallpaper("images_dark", "#141c52", "#0a0f2c", .45, [
        ("#1b2a7a", "#2b2a92", "#4a2a96"), ("#2447c4", "#4a3fd0", "#7b3fc4"), ("#2f7bf0", "#6a55e6", "#b04fc0"), ("#49b4f5", "#8a7af5", "#ee6a8c"),
        ("#2f8cf0", "#a065ea", "#ff8f7a"), ("#1d5fd8", "#6b4fd8", "#e0607e"), ("#163fa6", "#4437ac", "#8a3f9e"), ("#0f2768", "#25277c", "#43246e")])
    wallpaper("images", "#dfe9fb", "#6f86c9", .30, [
        ("#cfe2ff", "#d9dcff", "#ecd9fb"), ("#b5d6ff", "#c9c8ff", "#e6c6f5"), ("#9ccbff", "#bdb8fb", "#efbfe2"), ("#a9dcff", "#c4bcff", "#ffc4cf"),
        ("#8fc6ff", "#c8b2fb", "#ffc9b8"), ("#86b8fb", "#b1a6f5", "#f7b3c4"), ("#7ba6ee", "#a19bea", "#d9a6dc"), ("#7194dc", "#928fdc", "#b795cf")])
