#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Generates the Plasma controls (buttons, fields, sliders, switches, list rows) of every glass look.

They are what stock popups, the volume bar and the lock screen's password field are made of.
Colours go through the colour scheme classes, so the accent chosen in System Settings applies.
"""
from build_assets import LOOKS, Sheet

R = 10
NONE = (.001,) * 4  # KSvg takes the corner size for a margin of exactly 0
KNOB = "#fafbfe"


class Controls(Sheet):
    def ring(self, prefix, r):
        """2px accent outline, 2px outside of the control (the margin hints say so)."""
        colour = 'class="ColorScheme-Highlight" fill="currentColor"'
        path = f"M0 {r}A{r} {r} 0 0 1 {r} 0V2A{r - 2} {r - 2} 0 0 0 2 {r}Z"
        for name, sx, sy in (("topleft", 1, 1), ("topright", -1, 1), ("bottomleft", 1, -1), ("bottomright", -1, -1)):
            self.add(f"{prefix}-{name}", r, r, f'<rect width="{r}" height="{r}" fill-opacity="0"/>'
                     f'<path transform="translate({0 if sx > 0 else r} {0 if sy > 0 else r}) scale({sx} {sy})" d="{path}" {colour}/>')
        for name, w, h, x, y in (("top", 16, r, 0, 0), ("bottom", 16, r, 0, r - 2), ("left", r, 16, 0, 0), ("right", r, 16, r - 2, 0)):
            line = f'<rect x="{x}" y="{y}" width="{16 if w == 16 else 2}" height="{16 if h == 16 else 2}" {colour}/>'
            self.add(f"{prefix}-{name}", w, h, f'<rect width="{w}" height="{h}" fill-opacity="0"/>{line}')
        self.add(f"{prefix}-center", 16, 16, '<rect width="16" height="16" fill-opacity="0"/>')
        for side in ("top", "right", "bottom", "left"):
            self.hint(f"{prefix}-hint-{side}-margin", 2, 2)

    def disc(self, id_, size, r, attrs):
        self.add(id_, size, size, f'<rect width="{size}" height="{size}" fill-opacity="0"/><circle cx="{size / 2}" cy="{size / 2}" r="{r}" {attrs}/>')

    def knob(self, prefix, size, r):
        """White bead with its soft shadow, hover halo and focus ring."""
        gid = f"k{len(self.defs)}"
        self.defs.append(f'<radialGradient id="{gid}"><stop offset=".55" stop-opacity=".45"/><stop offset="1" stop-opacity="0"/></radialGradient>')
        self.disc(f"{prefix}shadow", size + 6, size / 2 + 3, f'fill="url(#{gid})"')
        self.disc(f"{prefix}focus", size + 4, r + 2, 'class="ColorScheme-Highlight" fill="none" stroke="currentColor" stroke-width="2"')


def button():
    s, m = Controls(), (6, 6, 6, 6)
    s.frame("normal", R, .10, m, cls="Text", rim=(.34, .10))
    s.frame("mask-normal", R, 1, None)
    s.frame("hover", R, .08, NONE, cls="Text")
    s.frame("pressed", R, .62, m, cls="Highlight", rim=(.42, .16))
    s.frame("toolbutton-hover", R, .11, (4, 4, 4, 4), cls="Text")
    s.frame("toolbutton-pressed", R, .20, (4, 4, 4, 4), cls="Text", rim=(.26, .10))
    s.ring("focus", R + 2)
    s.ring("toolbutton-focus", R + 2)
    s.save("widgets/button.svg")


def lineedit():
    s = Controls()
    s.frame("base", R, .28, (6, 6, 6, 6), cls="Shade", rim=(.10, .18))
    s.frame("hover", R, .05, NONE, cls="Text")
    s.ring("focus", R + 2)
    s.ring("focusframe", R + 2)
    s.save("widgets/lineedit.svg")


def bars():
    s = Controls()
    s.frame("bar-inactive", 3, .20, None, cls="Text")
    s.frame("bar-active", 3, 1, None, cls="Highlight")
    s.hint("hint-bar-size", 6, 6)
    s.save("widgets/bar_meter_horizontal.svg")

    s = Controls()
    s.frame("groove", 3, .20, None, cls="Text")
    s.frame("groove-highlight", 3, 1, None, cls="Highlight")
    for way in ("horizontal", "vertical"):
        s.disc(f"{way}-slider-handle", 20, 9, f'fill="{KNOB}"')
        s.disc(f"{way}-slider-hover", 20, 9, 'fill="#fff"')
        s.knob(f"{way}-slider-", 20, 9)
    s.hint("hint-handle-size", 20, 20)
    s.save("widgets/slider.svg")


def switch():
    s = Controls()
    s.frame("inactive", 11, .22, None, cls="Text")
    s.frame("active", 11, 1, None, cls="Highlight")
    for state, r in (("", 9), ("-hover", 9), ("-pressed", 9.6)):
        s.disc(f"handle{state}", 22, r, f'fill="{KNOB if not state else "#fff"}"')
    s.knob("handle-", 22, 9)
    s.hint("hint-bar-size", 40, 22)
    s.save("widgets/switch.svg")


def rows():
    s, m = Controls(), (6, 6, 6, 6)
    s.frame("normal", 9, 0, m, cls="Text")
    s.frame("hover", 9, .10, m, cls="Text")
    s.frame("pressed", 9, .55, m, cls="Highlight", rim=(.34, .10))
    s.frame("section", 9, .06, m, cls="Text")
    s.add("separator", 40, 1, '<rect width="40" height="1" class="ColorScheme-Text" fill="currentColor" fill-opacity=".12"/>')
    s.save("widgets/listitem.svg")

    s = Controls()
    s.frame("normal", 9, 0, None, cls="Text")
    s.frame("hover", 9, .12, None, cls="Text")
    s.frame("selected", 9, .55, None, cls="Highlight", rim=(.34, .10))
    s.frame("selected+hover", 9, .65, None, cls="Highlight", rim=(.40, .12))
    s.save("widgets/viewitem.svg")


if __name__ == "__main__":
    for Sheet.theme, (Sheet.tokens, *_) in LOOKS.items():
        for part in (button, lineedit, bars, switch, rows):
            part()
