#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Draws the Hyaline mouse pointers: SVG for KWin, bitmaps in Xcursor format for everything else.

python3 tools/build_cursors.py            write data/icons/Hyaline-cursors
python3 tools/build_cursors.py --sheet F  also draw every pointer on one PNG

Needs rsvg-convert and ImageMagick.
"""
import json
import math
import shutil
import struct
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "data/icons/Hyaline-cursors"
BOX = 32  # drawing area; the pointer in it is 24 high, which is what "size 24" means
SIZES = (24, 32, 48)
FRAMES, DELAY = 24, 40


def path(d):
    return f'<path d="{d}"/>'


def line(d, w=2.6):
    return f'<path d="{d}" class="line" stroke-width="{w}"/>'


def bar(x, y, w, h, r, turn=""):
    return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}"{turn}/>'


def rot(angle, x, y):
    return f' transform="rotate({angle} {x} {y})"'


ARROW = path("M5 3.600v18.300l4.500-4.200 3.100 7.100 3.500-1.500-3.100-7h6.200z")
SMALL = path("M4 3v14.200l3.500-3.300 2.400 5.500 2.700-1.200-2.400-5.400h4.800z")
HAND = (bar(11.2, 3.500, 4.200, 16, 2.100) + bar(15, 10, 3.900, 9, 1.950) + bar(18.500, 10.800, 3.800, 9, 1.900)
        + bar(21.900, 12.200, 3.500, 9, 1.750) + bar(11.2, 14.500, 14.2, 12.300, 5) + bar(5.600, 15.800, 11.500, 4.100, 2.050, rot(42, 11.350, 17.850)))
PALM = bar(9.500, 14, 15, 12.500, 5.500)
OPEN = PALM + "".join(bar(x, y, 3.700, 12, 1.850, rot(a, x + 1.850, 18)) for x, y, a in ((9.700, 7.200, -7), (13.300, 4.800, -2), (16.900, 5.200, 3), (20.400, 7.600, 9))) \
    + bar(3.900, 14.800, 10.500, 3.900, 1.950, rot(40, 9.150, 16.750))
FIST = PALM + "".join(bar(x, y, 3.900, 8, 1.950) for x, y in ((9.500, 10.500), (13.200, 9.700), (16.900, 9.900), (20.600, 11.200))) + bar(7, 15.500, 8, 4, 2, rot(35, 11, 17.500))


def double(angle):  # a double arrow through the middle
    return f'<g transform="rotate({angle} 16 16)">' + path("M4 16l6-5.600v3.700h12v-3.700l6 5.600-6 5.600v-3.700H10v3.700z") + "</g>"


def split(angle):
    return (f'<g transform="rotate({angle} 16 16)">' + bar(14.700, 6, 2.600, 20, 1.300)
            + path("M4 16l5-4.700v3.400h3.500v2.600H9v3.400z") + path("M28 16l-5-4.700v3.400h-3.500v2.600H23v3.400z") + "</g>")


def single(angle):
    return f'<g transform="rotate({angle} 16 16)">' + path("M16 4.500l7.500 8.500h-5v14h-5V13h-5z") + "</g>"


def edge(angle):  # an arrow against the side that is being moved
    return f'<g transform="rotate({angle} 16 16)">' + bar(7, 5, 18, 2.800, 1.400) + path("M16 10l6.500 7h-4.200v9.500h-4.600V17H9.500z") + "</g>"


FOUR = path("M16 3.500l4.700 5h-3.200v6h6v-3.200l5 4.700-5 4.700v-3.200h-6v6h3.200l-4.700 5-4.700-5h3.200v-6h-6v3.200l-5-4.700 5-4.700v3.200h6v-6h-3.200z")
IBEAM = line("M11.500 5.500c2.500 0 4.500 1 4.500 3v15c0 2-2 3-4.500 3M20.500 5.500c-2.500 0-4.500 1-4.500 3M20.500 26.500c-2.500 0-4.500-1-4.500-3", 2.200)
CROSS = line("M16 4.500v9M16 18.500v9M4.500 16h9M18.500 16h9", 2.200)
LENS = '<circle cx="14" cy="14" r="8.200" class="line" stroke-width="2.8"/>' + line("M20.200 20.200l6.300 6.300", 3.800)


def badge(colour, mark):  # a glass bead at the lower right of a small arrow
    return (f'<circle cx="21.500" cy="21.500" r="6.300" fill="{colour}" stroke="#fff" stroke-width="1.400"/>'
            f'<path d="{mark}" fill="none" stroke="#fff" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>')


def drop(cx, cy, r, turn):  # a glass drop with a light that runs around inside
    big = 2 * math.pi * (r - 1.700)
    return (f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="url(#glass)" stroke="#fff" stroke-width="1.300"/>'
            f'<circle cx="{cx}" cy="{cy}" r="{r - 1.700:.2f}" fill="none" stroke="#fff" stroke-opacity=".18" stroke-width="2"/>'
            f'<circle cx="{cx}" cy="{cy}" r="{r - 1.700:.2f}" fill="none" stroke="#8fd0ff" stroke-width="2" stroke-linecap="round" '
            f'stroke-dasharray="{big * .3:.2f} {big:.2f}" transform="rotate({turn:.1f} {cx} {cy})"/>'
            f'<ellipse cx="{cx - r * .18:.2f}" cy="{cy - r * .42:.2f}" rx="{r * .34:.2f}" ry="{r * .17:.2f}" fill="#fff" fill-opacity=".55" transform="rotate(-24 {cx} {cy})"/>')


def spin(cx, cy, r):
    return [drop(cx, cy, r, 360 * i / FRAMES) for i in range(FRAMES)]


GREEN, RED, BLUE = "#2fb558", "#e5484d", "#3b82f6"
# name: (ink shapes, extra on top or a list of frames, hot spot, other names)
POINTERS = {
    "default": (ARROW, "", (5, 4), "arrow left_ptr top_left_arrow size-bdiag size-fdiag size-hor size-ver x-cursor wayland-cursor X_cursor"),
    "right_ptr": (f'<g transform="matrix(-1 0 0 1 32 0)">{ARROW}</g>', "", (27, 4), "draft_large draft_small"),
    "pointer": (HAND, "", (13, 4), "hand1 hand2 pointing_hand 9d800788f1b08800ae810202380a0822 e29285e634086352946a0e7090d73106"),
    "text": (IBEAM, "", (16, 16), "ibeam xterm"),
    "vertical-text": (f'<g transform="rotate(90 16 16)">{IBEAM}</g>', "", (16, 16), ""),
    "crosshair": (CROSS, "", (16, 16), "cross tcross"),
    "cell": (path("M13.200 6h5.600v7.200H26v5.600h-7.200V26h-5.600v-7.200H6v-5.600h7.200z"), "", (16, 16), "plus"),
    "openhand": (OPEN, "", (16, 15), "grab"),
    "dnd-move": (FIST, "", (16, 15), "closedhand grabbing move 4498f0e0c1937ffe01fd06f973665830 9081237383d90e509aa00f00170e968f fcf21c00b30f7e3f83fe0dfd12e71cff"),
    "fleur": (FOUR, "", (16, 16), "size_all all-scroll"),
    "size_hor": (double(0), "", (16, 16), "e-resize ew-resize w-resize h_double_arrow sb_h_double_arrow left_side right_side"),
    "size_ver": (double(90), "", (16, 16), "n-resize ns-resize s-resize v_double_arrow sb_v_double_arrow top_side bottom_side 00008160000006810000408080010102"),
    "size_fdiag": (double(45), "", (16, 16), "nw-resize se-resize nwse-resize top_left_corner bottom_right_corner"),
    "size_bdiag": (double(-45), "", (16, 16), "ne-resize sw-resize nesw-resize top_right_corner bottom_left_corner"),
    "col-resize": (split(0), "", (16, 16), "split_h"),
    "row-resize": (split(90), "", (16, 16), "split_v"),
    "up-arrow": (single(0), "", (16, 5), "center_ptr"),
    "right-arrow": (single(90), "", (27, 16), ""),
    "down-arrow": (single(180), "", (16, 27), ""),
    "left-arrow": (single(-90), "", (5, 16), ""),
    "zoom-in": (LENS + line("M14 10.800v6.400M10.800 14h6.400", 2), "", (14, 14), ""),
    "zoom-out": (LENS + line("M10.800 14h6.400", 2), "", (14, 14), ""),
    "color-picker": (path("M20.300 4.900a4 4 0 0 1 5.700 5.700l-3 3 .9.900-2.300 2.300-1-1L11 25.400 6.500 27l-1.500-1.500L6.600 21l9.600-9.600-1-1 2.300-2.300.9.900z"), "", (6, 26), ""),
    "pencil": (path("M21.500 4.500l6 6L12 26l-7.500 1.500L6 20z"), "", (5, 27), "draft"),
    "copy": (SMALL, badge(GREEN, "M21.500 18.500v6M18.500 21.500h6"), (4, 3), "dnd-copy 1081e37283d90000800003c07f3ef6bf 6407b0e94181790501fd1e167b474872 b66166c04f8c3109214a4fbd64a50fc8"),
    "alias": (SMALL, badge(BLUE, "M19 24l5-5M20 18.800h4.200V23"), (4, 3), "link 3085a0e285430894940527032f8b26df 640fb0e74195791501fd1ed57b41487f a2a266d0498c3104214a47bd64ab0fc8"),
    "help": (SMALL, badge(BLUE, "M19.500 20a2.100 2.100 0 1 1 3 1.900c-.7.300-1 .7-1 1.300M21.500 25.200v.05"), (4, 3), "whats_this question_arrow left_ptr_help 5c6cd98b3f3ebcb1f9c7f1c204630408 d9ce0ab605698f320427677b458ad60b"),
    "context-menu": (SMALL, '<rect x="14.500" y="15.500" width="12.500" height="12.500" rx="3" fill="url(#glass)" stroke="#fff" stroke-width="1.400"/>'
                     '<path d="M17.800 19.500h6M17.800 22h6M17.800 24.500h3.800" stroke="#fff" stroke-width="1.300" stroke-linecap="round"/>', (4, 3), ""),
    "no-drop": (SMALL, badge(RED, "M18.900 24.100l5.200-5.200"), (4, 3), "dnd-no-drop dnd-none forbidden 03b6e0fcb3499374a867c041f52298f0"),
    "not-allowed": ("", f'<circle cx="16" cy="16" r="9.200" fill="#0d1120" fill-opacity=".35" stroke="#fff" stroke-width="6.200"/>'
                    f'<path d="M9.500 9.500l13 13" stroke="#fff" stroke-width="6.200"/><circle cx="16" cy="16" r="9.200" fill="none" stroke="{RED}" stroke-width="3.400"/>'
                    f'<path d="M9.700 9.700l12.600 12.600" stroke="{RED}" stroke-width="3.400"/>', (16, 16), "circle crossed_circle pirate"),
    "progress": (SMALL, spin(21.500, 21.500, 6.300), (4, 3), "half-busy left_ptr_watch 00000000000000020006000e7e9ffc3f 08e8e1c95fe2fc01f976f1e063a24ccd 3ecb610c1bf2410f44200f48c40d3599"),
    "wait": ("", spin(16, 16, 10.500), (16, 16), "watch"),
}


def svg(ink, top):
    # The same shapes three times: a soft shadow, a white rim that joins them into one, and the ink.
    def layer(fill, rim, extra=""):
        lines = ink.replace('class="line" stroke-width="', f'fill="none" stroke="{fill}" class="')
        for w in (2, 2.2, 2.6, 2.8, 3.8):
            lines = lines.replace(f'class="{w}"', f'stroke-width="{w + rim:g}"')
        return f'<g fill="{fill}" stroke="{fill}" stroke-width="{rim or .4}" stroke-linejoin="round" stroke-linecap="round"{extra}>{lines}</g>'
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{BOX}" height="{BOX}" viewBox="0 0 {BOX} {BOX}">'
            '<defs><linearGradient id="ink" gradientUnits="userSpaceOnUse" x1="6" y1="3" x2="20" y2="28"><stop offset="0" stop-color="#333c66"/><stop offset="1" stop-color="#0a0d1a"/></linearGradient>'
            '<radialGradient id="glass" cx=".35" cy=".25" r=".95"><stop offset="0" stop-color="#4a5796"/><stop offset="1" stop-color="#0d1224"/></radialGradient>'
            '<filter id="soft" x="-.3" y="-.3" width="1.600" height="1.600"><feGaussianBlur stdDeviation=".9"/></filter></defs>'
            + (layer("#000", 2.4, ' opacity=".28" transform="translate(0 1.100)" filter="url(#soft)"') + layer("#fff", 2.6) + layer("url(#ink)", 0) if ink else "")
            + top + "</svg>\n")


def bitmap(file, size):
    """Premultiplied BGRA pixels, as Xcursor wants them."""
    side = round(size * BOX / 24)
    png = subprocess.run(["rsvg-convert", "-w", str(side), "-h", str(side), str(file)], check=True, capture_output=True).stdout
    raw = subprocess.run(["magick", "png:-", "-depth", "8", "rgba:-"], input=png, check=True, capture_output=True).stdout
    out = bytearray(len(raw))
    for i in range(0, len(raw), 4):
        r, g, b, a = raw[i:i + 4]
        out[i:i + 4] = bytes((b * a // 255, g * a // 255, r * a // 255, a))
    return side, bytes(out)


def xcursor(images):
    """images: (nominal size, side, hot x, hot y, delay, pixels)"""
    head = struct.pack("<4sIII", b"Xcur", 16, 0x10000, len(images))
    at, toc, body = 16 + 12 * len(images), b"", b""
    for size, side, x, y, delay, pixels in images:
        toc += struct.pack("<III", 0xfffd0002, size, at + len(body))
        body += struct.pack("<IIIIIIIII", 36, 0xfffd0002, size, 1, side, side, x, y, delay) + pixels
    return head + toc + body


def main():
    shutil.rmtree(OUT, ignore_errors=True)
    scalable, classic = OUT / "cursors_scalable", OUT / "cursors"
    classic.mkdir(parents=True)
    (OUT / "index.theme").write_text("[Icon Theme]\nName=Hyaline\nComment=Dark glass pointers with a white rim\nInherits=breeze_cursors\n")

    jobs = []
    for name, (ink, top, hot, _) in POINTERS.items():
        folder = scalable / name
        folder.mkdir(parents=True)
        frames = top if isinstance(top, list) else [top]
        files = [f"{name}-{i + 1:02d}.svg" if len(frames) > 1 else f"{name}.svg" for i in range(len(frames))]
        for file, frame in zip(files, frames):
            (folder / file).write_text(svg(ink, frame))
        delay = {"delay": DELAY} if len(frames) > 1 else {}
        (folder / "metadata.json").write_text(json.dumps([{"filename": f, **delay, "hotspot_x": hot[0], "hotspot_y": hot[1], "nominal_size": 24} for f in files], indent=1) + "\n")
        # Every second frame is enough for the few apps that still read bitmaps.
        jobs.append((name, hot, [folder / f for f in files[::2]]))

    def bitmaps(job):
        name, hot, files = job
        images = []
        for size in SIZES:
            for file in files:
                side, pixels = bitmap(file, size)
                images.append((size, side, round(hot[0] * size / 24), round(hot[1] * size / 24), DELAY * 2 if len(files) > 1 else 0, pixels))
        (classic / name).write_bytes(xcursor(images))
    with ThreadPoolExecutor(4) as pool:
        list(pool.map(bitmaps, jobs))

    names = set(POINTERS)
    for name, (*_, others) in POINTERS.items():
        for other in others.split():
            assert other not in names, other
            names.add(other)
            (classic / other).symlink_to(name)
            (scalable / other).symlink_to(name)
    total = sum(f.stat().st_size for f in OUT.rglob("*") if f.is_file() and not f.is_symlink())
    print(f"{len(POINTERS)} pointers, {len(names)} names, {total // 1024} KB")

    if "--sheet" in sys.argv:
        sheet = sys.argv[sys.argv.index("--sheet") + 1]
        with tempfile.TemporaryDirectory() as tmp:
            shots = []
            for name, _, files in jobs:
                shots.append(f"{tmp}/{name}.png")
                subprocess.run(["rsvg-convert", "-w", "96", "-h", "96", str(files[len(files) // 3]), "-o", shots[-1]], check=True)
            for i, ground in enumerate(("#1d2333", "#f4f5f8")):
                subprocess.run(["magick", "montage", *shots, "-tile", "11x", "-geometry", "+6+6", "-background", ground, f"{tmp}/s{i}.png"], check=True)
            subprocess.run(["magick", f"{tmp}/s0.png", f"{tmp}/s1.png", "-append", sheet], check=True)


if __name__ == "__main__":
    main()
