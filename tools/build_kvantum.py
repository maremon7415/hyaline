#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Generates data/hyaline/Kvantum/Hyaline: the glass inside Qt and KDE app windows.

Hyaline.* is the light theme and HyalineDark.* the dark one: the widget style "kvantum" loads the first,
"kvantum-dark" the second, both with theme=Hyaline.

Run after changing a token here or in build_assets.py; the output is committed.
"""
import xml.etree.ElementTree as ET
from types import SimpleNamespace

from build_assets import DARK, LIGHT, Sheet, write

FILL = "41,113,212"     # accent dark enough for white text
WHITE = "255,255,255"
R_MENU, R_TIP, R_CTL, R_ITEM = 14, 10, 14, 9   # the menu radius is also its top and bottom padding, Kvantum has one number for both
SHADOW, TIP_SHADOW = 22, 12

# systemsettings: its pages are opaque QtQuick, so glass would show only in the button row.
OPAQUE = ("systemsettings,kcmshell6,vlc,mpv,smplayer,smplayer2,dragonplayer,dragon,kaffeine,kmplayer,haruna,celluloid,kamoso,kdenlive,shotcut,avidemux,"
          "avidemux3_qt5,avidemux3_qt6,subtitlecomposer,obs,spectacle,flameshot,ksnip,peek,krita,digikam,VirtualBox,VirtualBoxVM,"
          "virt-manager,looking-glass-client,QtCreator,qtcreator,lyx,trojita,plasmashell,ksplashqml,kscreenlocker_greet")


# What differs between the looks. `ink` draws hairlines, separators and grips: white on dark glass, the text colour on milk.
# The dark WINDOW is the most see-through tint that keeps TEXT at 4.5:1 over a white wallpaper; light is checked over black.
SKINS = {
    "HyalineDark": SimpleNamespace(
        **vars(DARK), dark=True, ink=WHITE,
        WINDOW=.64, WINDOW_IDLE=.64, CONTENT=.34, MENU=.66, TIP=.72,
        cap={"normal": (WHITE, .07, (.30, .09)), "focused": (WHITE, .14, (.38, .13)), "pressed": (WHITE, .22, (.20, .16)),
             "toggled": (WHITE, .20, (.36, .14)), "default": (FILL, .96, (.42, .12))},
        field=(("0,0,0", .20, (.10, .16)), ("0,0,0", .28)),
        seg={"normal": (WHITE, .05, (.07, .07)), "focused": (WHITE, .10, (.12, .08)), "pressed": (WHITE, .18, (.30, .10)), "toggled": (WHITE, .18, (.36, .12))},
        pane=(.08, .08), group=(WHITE, .04, (.10, .06)),
        sel={"focused": (WHITE, .08), "pressed": (FILL, .96), "toggled": (WHITE, .16), "toggled-inactive": (WHITE, .12), "pressed-inactive": (WHITE, .16)},
        popup_rim=(.52, .20), popup_glow=.13, popup_shadow=.40, item_rim=(.34, .10),
        sep=.13, tear=.3, bar=(.16, .10), line=.10, vline=.14, grip=.22, split=(.09, .30, .45), thumb=(.34, .52, .62),
        rail=.18, knob_shadow=.22, knob_rim=0, tick=.35, track=.14, dim=.28, dial=(WHITE, .10, .2), dial_dot=WHITE,
        box=((.10, .42), (.18, .62)), box_fill=None,
        alt=(WHITE, .035), shades=("42,46,57", "84,90,106", "62,67,81", "12,13,18", "50,54,66"),
        inactive="72,80,98", link="138,189,255", visited="196,174,255"),
    "Hyaline": SimpleNamespace(
        **vars(LIGHT), dark=False, ink=LIGHT.TEXT,
        WINDOW=.74, WINDOW_IDLE=.74, CONTENT=.62, MENU=.86, TIP=.92,
        cap={"normal": (WHITE, .82, (.12, .24)), "focused": (WHITE, 1, (.18, .32)), "pressed": (LIGHT.TEXT, .12, (.24, .14)),
             "toggled": (LIGHT.TEXT, .14, (.24, .16)), "default": (FILL, .24, (.34, .48))},  # pale: its text stays dark
        field=((WHITE, .86, (.22, .14)), (WHITE, 1)),
        seg={"normal": (LIGHT.TEXT, .05, (.05, .05)), "focused": (LIGHT.TEXT, .09, (.07, .07)), "pressed": (WHITE, .80, (.14, .26)), "toggled": (WHITE, .96, (.12, .26))},
        pane=(.12, .12), group=(WHITE, .42, (.08, .12)),
        # a row picked in a list without the keyboard focus: apps write dark text on it, so it is pale
        sel={"focused": (LIGHT.TEXT, .06), "pressed": (FILL, .96), "toggled": (FILL, .20), "toggled-inactive": (LIGHT.TEXT, .10), "pressed-inactive": (LIGHT.TEXT, .14)},
        popup_rim=(.10, .18), popup_glow=.60, popup_shadow=.22, item_rim=(.20, .30),
        sep=.12, tear=.28, bar=(.10, .06), line=.10, vline=.13, grip=.24, split=(.10, .26, .40), thumb=(.30, .46, .56),
        rail=.16, knob_shadow=.20, knob_rim=.20, tick=.30, track=.12, dim=.22, dial=(WHITE, .90, .24), dial_dot=LIGHT.ACCENT,
        box=((.92, .38), (1, .55)), box_fill=WHITE,
        alt=(LIGHT.TEXT, .035), shades=("228,232,240", "255,255,255", "238,241,246", "150,157,172", "202,208,220"),
        inactive="214,219,229", link="14,86,190", visited="104,56,192"),
}


def paint(rgb, a):
    return f'fill="rgb({rgb})" fill-opacity="{a}"'


def hexa(rgb, a=1):
    """Kvantum spells translucent colours #RRGGBBAA."""
    return "#" + "".join(f"{int(c):02x}" for c in rgb.split(",")) + ("" if a == 1 else f"{round(a * 255):02x}")


class Theme(Sheet):
    def __init__(self, m):
        super().__init__()
        self.m = m
        soft = (m.TEXT, .72)
        self.tones = {"normal": soft, "focused": (m.TEXT, 1), "pressed": (m.TEXT, 1), "toggled": (m.TEXT, 1), "disabled": (m.TEXT, .28)}

    def tile(self, id_, w, h, body=""):
        # Kvantum scales an element by its bounding box, so the empty rect pins the size.
        self.add(id_, w, h, f'<rect width="{w}" height="{h}" fill-opacity="0"/>{body}')

    def nine(self, name, r, fill=None, rim=(0, 0), line=1, inset=(0, 0), centre=True, rim_rgb=None, shadow=None, glow=0):
        """Rounded surface cut in 9. rim = (top, bottom) alpha of the edge light; inset = empty (x, y) border;
        glow = light bent inwards by a thick glass edge."""
        rim_rgb = rim_rgb or self.m.ink
        ix, iy = inset
        s, alpha = shadow or (0, 0)
        ix, iy = ix + s, iy + s
        w, h, e = r + ix, r + iy, 16
        top, low = rim
        gid = f"g{len(self.defs)}"
        self.defs.append(f'<linearGradient id="{gid}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="rgb({rim_rgb})" stop-opacity="{top}"/>'
                         f'<stop offset="1" stop-color="rgb({rim_rgb})" stop-opacity="{low}"/></linearGradient>')
        if s:
            fade = [(i / 8, alpha * (1 - i / 8) ** 2.4) for i in range(9)]
            self.defs.append(f'<radialGradient id="{gid}c" gradientUnits="userSpaceOnUse" cx="{w}" cy="{h}" r="{w}">'
                             + "".join(f'<stop offset="{(r + s * p) / w:.4f}" stop-opacity="{a:.4f}"/>' for p, a in fade) + "</radialGradient>")
            self.defs.append(f'<linearGradient id="{gid}s" gradientUnits="userSpaceOnUse" x1="0" y1="{s}" x2="0" y2="0">'
                             + "".join(f'<stop offset="{p}" stop-opacity="{a:.4f}"/>' for p, a in fade) + "</linearGradient>")
        if glow:
            fade = [(i / 6, glow * (1 - i / 6) ** 2) for i in range(7)]
            self.defs.append(f'<radialGradient id="{gid}e" gradientUnits="userSpaceOnUse" cx="{w}" cy="{h}" r="{r}">'
                             + "".join(f'<stop offset="{1 - p:.4f}" stop-color="#fff" stop-opacity="{a:.4f}"/>' for p, a in reversed(fade)) + "</radialGradient>")
            self.defs.append(f'<linearGradient id="{gid}l" gradientUnits="userSpaceOnUse" x1="0" y1="{iy}" x2="0" y2="{h}">'
                             + "".join(f'<stop offset="{p:.4f}" stop-color="#fff" stop-opacity="{a:.4f}"/>' for p, a in fade) + "</linearGradient>")
        disc = f"M{ix} {h}A{r} {r} 0 0 1 {w} {iy}V{h}Z"
        ring = f"M{ix} {h}A{r} {r} 0 0 1 {w} {iy}V{iy + line}A{r - line} {r - line} 0 0 0 {ix + line} {h}Z"
        for pos, sx, sy in (("topleft", 1, 1), ("topright", -1, 1), ("bottomleft", 1, -1), ("bottomright", -1, -1)):
            tf = f'transform="translate({0 if sx > 0 else w} {0 if sy > 0 else h}) scale({sx} {sy})"'
            body = f'<path {tf} d="M0 0H{w}V{iy}A{r} {r} 0 0 0 {ix} {h}H0Z" fill="url(#{gid}c)"/>' if s else ""
            body += f'<path {tf} d="{disc}" {fill}/>' if fill else ""
            body += f'<path {tf} d="{disc}" fill="url(#{gid}e)"/>' if glow else ""
            if any(rim):
                body += f'<path {tf} d="{ring}" ' + (f'fill="url(#{gid})"/>' if sy > 0 else f"{paint(rim_rgb, low)}/>")
            self.tile(f"{name}-{pos}", w, h, body)
        for pos, bw, bh, tf in (("top", e, h, ""), ("bottom", e, h, f"translate(0 {h}) scale(1 -1)"),
                                ("left", w, e, "matrix(0 1 1 0 0 0)"), ("right", w, e, f"matrix(0 1 -1 0 {w} 0)")):
            i, d = (iy, h) if pos in ("top", "bottom") else (ix, w)
            a = top if pos == "top" else low
            body = f'<rect width="{e}" height="{s}" fill="url(#{gid}s)"/>' if s else ""
            body += f'<rect y="{i}" width="{e}" height="{d - i}" {fill}/>' if fill else ""
            body += f'<rect y="{i}" width="{e}" height="{d - i}" fill="url(#{gid}l)"/>' if glow else ""
            body += f'<rect y="{i}" width="{e}" height="{line}" {paint(rim_rgb, a)}/>' if a else ""
            self.tile(f"{name}-{pos}", bw, bh, f'<g transform="{tf}">{body}</g>')
        if centre:
            self.tile(name, e, e, f'<rect width="{e}" height="{e}" {fill}/>' if fill else "")

    def surface(self, name, r, small=4, states=None, **kw):
        """A control: `expand-` pieces give the real radius, the plain ones serve places too tight for it."""
        for state, (rgb, a, rim) in states.items():
            fill = paint(rgb, a)
            suffix = f"-{state}" if state else ""
            self.nine(name + suffix, small, fill, rim, **kw)
            self.nine(f"expand-{name}{suffix}", r, fill, rim, **kw)

    def ring(self, name, r):
        self.nine(name, 4, None, (1, 1), line=2, centre=False, rim_rgb=self.m.ACCENT)
        self.nine(f"expand-{name}", r, None, (1, 1), line=2, rim_rgb=self.m.ACCENT)

    def icon(self, name, d, width=1.8, tones=None):
        for state, (rgb, a) in (tones or self.tones).items():
            self.tile(f"{name}-{state}", 16, 16, f'<path d="{d}" fill="none" stroke="rgb({rgb})" stroke-opacity="{a}" stroke-width="{width}" '
                      'stroke-linecap="round" stroke-linejoin="round"/>')


CHEVRON = {"up": "M4 10l4-4 4 4", "down": "M4 6l4 4 4-4", "left": "M10 4l-4 4 4 4", "right": "M6 4l4 4-4 4"}


def svg(theme, m):
    t = Theme(m)
    ink = m.ink
    full = lambda rgb, a: f'<rect width="16" height="16" {paint(rgb, a)}/>'
    t.tile("window-normal", 16, 16, full(m.BASE, 1))
    t.tile("glass-normal", 16, 16, full(m.BASE, m.WINDOW))
    t.tile("glass-normal-inactive", 16, 16, full(m.BASE, m.WINDOW_IDLE))

    # buttons, combo boxes, toolbar groups
    t.surface("cap", R_CTL, states=m.cap)
    t.ring("cap-focus", R_CTL)
    t.tile("button-default-indicator", 8, 8)
    plain, (rgb, a) = m.field
    t.surface("field", R_CTL, states={"normal": plain})
    t.surface("field", R_CTL, states={"focused": (rgb, a, (.95, .95))}, line=2, rim_rgb=m.ACCENT)

    # tabs: a joined track with a raised segment
    t.surface("seg", R_CTL, states=m.seg)
    t.ring("seg-focus", R_CTL)

    # containers
    t.nine("pane-normal", 8, None, m.pane)
    t.surface("group", 12, small=6, states={"normal": m.group})
    t.surface("sel", R_ITEM, states={state: (rgb, a, (0, 0)) for state, (rgb, a) in m.sel.items()})

    # menus and tooltips; the shadow pieces carry the frame too
    for name, r, a, depth in (("menu", R_MENU, m.MENU, SHADOW), ("tip", R_TIP, m.TIP, TIP_SHADOW)):
        t.nine(f"{name}-normal", r, paint(m.BASE, a), m.popup_rim, glow=m.popup_glow)
        t.nine(f"{name}-shadow", r, paint(m.BASE, a), m.popup_rim, shadow=(depth, m.popup_shadow), glow=m.popup_glow)
        for side in ("top", "bottom", "left", "right"):
            t.tile(f"{name}-shadow-hint-{side}", *((16, depth) if side in ("top", "bottom") else (depth, 16)))
    for state in ("focused", "pressed", "toggled"):
        t.nine(f"item-{state}", R_ITEM, paint(FILL, .96), m.item_rim, inset=(6, 0), glow=.10, rim_rgb=WHITE)
        t.nine(f"expand-item-{state}", R_ITEM, paint(FILL, .96), m.item_rim, inset=(6, 0), glow=.10, rim_rgb=WHITE)
    t.tile("item-separator", 200, 11, f'<rect x="9" y="5" width="182" height="1" {paint(ink, m.sep)}/>')
    t.tile("item-tearoff-normal", 20, 8, f'<rect x="4" y="3.5" width="12" height="1" {paint(ink, m.tear)}/>')
    t.surface("bar", 6, states={state: (ink, m.bar[state == "focused"], (0, 0)) for state in ("pressed", "toggled", "focused")})

    # headers, separators
    t.tile("header-normal", 16, 16)
    line = lambda a: f'<rect width="16" height="1" y="15" {paint(ink, a)}/>'
    t.tile("header-normal-bottom", 16, 16, line(m.line))
    for pos in ("top", "left", "right", "topleft", "topright"):
        t.tile(f"header-normal-{pos}", 16, 16)
    for pos in ("bottomleft", "bottomright"):
        t.tile(f"header-normal-{pos}", 16, 16, line(m.line))
    t.tile("header-separator", 4, 24, f'<rect x="1.5" y="6" width="1" height="12" {paint(ink, m.vline)}/>')
    t.tile("tool-separator", 8, 24, f'<rect x="3.5" y="5" width="1" height="14" {paint(ink, m.vline)}/>')
    t.tile("tool-handle", 8, 24, f'<rect x="3" y="7" width="2" height="10" rx="1" {paint(ink, m.grip)}/>')
    for state, a in zip(("normal", "focused", "pressed"), m.split):
        t.tile(f"split-{state}", 1, 16, f'<rect width="1" height="16" {paint(ink, a)}/>')
    t.tile("splitgrip-normal", 1, 7)
    t.tile("grip-normal", 16, 16)
    t.tile("size-normal", 13, 13)

    # scrollbar, slider, progress: thin pills
    for state, a in zip(("normal", "focused", "pressed"), m.thumb):
        t.nine(f"thumb-{state}", 3, paint(ink, a), inset=(2, 2), centre=False)
    t.nine("rail-normal", 2, paint(ink, m.rail), centre=False)
    t.nine("rail-toggled", 2, paint(m.ACCENT, 1), centre=False)
    knob = lambda a: (f'<rect x="1" y="1.5" width="16" height="24" rx="8" {paint("0,0,0", m.knob_shadow)}/>'
                      f'<rect x="1.5" y="1" width="15" height="24" rx="7.5" {paint("250,251,254", a)}/>'
                      + (f'<rect x="1.5" y="1" width="15" height="24" rx="7.5" fill="none" stroke="rgb({ink})" stroke-opacity="{m.knob_rim}"/>' if m.knob_rim else ""))
    for state, a in (("normal", .95), ("focused", 1), ("pressed", 1), ("disabled", .35)):
        t.tile(f"knob-{state}", 18, 26, knob(a))
    t.tile("rail-tick-normal", 5, 1, f'<rect width="5" height="1" {paint(ink, m.tick)}/>')
    t.nine("track-normal", 3, paint(ink, m.track))
    t.nine("track-fill-normal", 3, paint(m.ACCENT, 1))
    t.nine("track-fill-disabled", 3, paint(ink, m.dim))

    checks(t)
    for d, path in CHEVRON.items():
        t.icon(f"arrow-{d}", path)
    t.icon("updown", "M5 6.200l3-3 3 3M5 9.800l3 3 3-3", 1.6)
    t.icon("spin-up", "M4.500 10l3.500-3.500 3.500 3.500")
    t.icon("spin-down", "M4.500 6l3.500 3.500 3.500-3.500")
    t.icon("spin-plus", "M8 4v8M4 8h8", 1.6)
    t.icon("spin-minus", "M4 8h8", 1.6)
    t.icon("tree-plus", CHEVRON["right"])
    t.icon("tree-minus", CHEVRON["down"])
    cross = "M5 5l6 6M11 5l-6 6"
    t.icon("tab-close", cross, 1.5)
    t.tile("tab-tear", 2, 16)
    for name, d in (("close", cross), ("maximize", "M4.500 4.500h7v7h-7z"), ("restore", "M6 6V4h6v6h-2M4 6h6v6H4z"), ("minimize", "M4 8h8"), ("shade", CHEVRON["up"])):
        t.icon(f"mdi-{name}", d, 1.5)
    t.tile("mdi-menu-normal", 16, 16)
    t.tile("dial", 40, 40, f'<circle cx="20" cy="20" r="17" {paint(*m.dial[:2])}/><circle cx="20" cy="20" r="16.500" fill="none" stroke="{"#fff" if m.dark else f"rgb({ink})"}" stroke-opacity="{str(m.dial[2]).lstrip("0")}"/>')
    t.tile("dial-notches", 40, 40)
    t.tile("dial-handle", 8, 8, f'<circle cx="4" cy="4" r="3" {paint(m.dial_dot, .95)}/>')
    t.tile("dial-focus", 40, 40, f'<circle cx="20" cy="20" r="18.500" fill="none" stroke="rgb({m.ACCENT})" stroke-width="2"/>')
    t.nine("focus", 6, None, (1, 1), line=2, centre=False, rim_rgb=m.ACCENT)
    if not m.dark:  # the submenu arrow sits on the accent row
        t.icon("item-right", CHEVRON["right"], tones={**t.tones, "focused": (WHITE, 1), "pressed": (WHITE, 1), "toggled": (WHITE, 1)})

    write(f"hyaline/Kvantum/Hyaline/{theme}.svg", f'<svg xmlns="http://www.w3.org/2000/svg" width="{t.x}" height="220" viewBox="0 0 {t.x} 220">'
          f'<!-- SPDX-License-Identifier: GPL-3.0-or-later; generated by tools/build_kvantum.py --><defs>{"".join(t.defs)}</defs>{"".join(t.out)}</svg>\n')


def checks(t):
    tick = '<path d="M4.600 8.300l2.500 2.500 4.500-5.400" fill="none" stroke="#fff" stroke-width="1.900" stroke-linecap="round" stroke-linejoin="round"/>'
    dash = '<path d="M5 8h6" stroke="#fff" stroke-width="2" stroke-linecap="round"/>'
    dot = f'<circle cx="8" cy="8" r="2.800" {paint(WHITE, 1)}/>'
    m = t.m
    stroke = "#fff" if m.dark else f"rgb({m.ink})"
    for kind, rx, on in (("check", 4.5, tick), ("radio", 8, dot)):
        for state, (a, rim) in zip(("normal", "focused"), m.box):
            off = (f'<rect width="16" height="16" rx="{rx}" {paint(m.box_fill or WHITE, a)}/>'
                   f'<rect x=".5" y=".5" width="15" height="15" rx="{rx - .5}" fill="none" stroke="{stroke}" stroke-opacity="{rim}"/>')
            lit = f'<rect width="16" height="16" rx="{rx}" {paint(FILL if state == "normal" else "60,135,236", 1)}/>'
            t.tile(f"{kind}-{state}", 16, 16, off)
            t.tile(f"{kind}-checked-{state}", 16, 16, lit + on)
            if kind == "check":
                t.tile(f"{kind}-tristate-{state}", 16, 16, lit + dash)
    # On the accent row of a menu the filled box would vanish, so menus use bare marks.
    # a light menu needs dark marks until the accent row is under them
    mark = lambda on, state: on if m.dark or state == "focused" else on.replace("#fff", stroke).replace(f"rgb({WHITE})", stroke)
    for state in ("normal", "focused"):
        for kind, on in (("check", tick), ("radio", dot)):
            t.tile(f"menu-{kind}-{state}", 16, 16)
            t.tile(f"menu-{kind}-checked-{state}", 16, 16, mark(on, state))
        t.tile(f"menu-check-tristate-{state}", 16, 16, mark(dash, state))


def config(theme, m):
    sizes = lambda key, *v: "\n".join(f"{key}.{side}={n}" for side, n in zip(("top", "bottom", "left", "right"), v if len(v) == 4 else v * 4))
    text = lambda **c: "\n".join(f"text.{k.replace('_', '.')}.color={v}" for k, v in c.items())
    main, soft, idle = hexa(m.TEXT), hexa(m.TEXT, .86), hexa(m.TEXT, .78)
    lit = "#ffffff" if m.dark else main    # text on a button or a raised tab
    part = lambda name, frame=None, inside=None, *rest: "\n".join((
        f"[{name}]", *(() if name == "PanelButtonCommand" else ("inherits=PanelButtonCommand",)),
        f"frame={'true' if frame else 'false'}", *((f"frame.element={frame}",) if frame else ()),
        f"interior={'true' if inside else 'false'}", *((f"interior.element={inside}",) if inside else ()), *rest)) + "\n"
    cap = ("frame.expansion=32", sizes("frame", 4))
    out = [f"""[%General]
author=Hyaline contributors
comment=Liquid glass for app windows
x11drag=menubar_and_primary_toolbar
composite=true
translucent_windows=true
blurring=true
popup_blurring=true
opaque={OPAQUE}
reduce_window_opacity=0
reduce_menu_opacity=0
menu_shadow_depth={SHADOW}
tooltip_shadow_depth={TIP_SHADOW}
menu_blur_radius={R_MENU}
tooltip_blur_radius={R_TIP}
spread_menuitems=true
menu_separator_height=11
submenu_overlap=4
alt_mnemonic=true
animate_states=true
left_tabs=false
center_doc_tabs=true
joined_inactive_tabs=true
attach_active_tab=false
mirror_doc_tabs=false
bold_active_tab=false
group_toolbar_buttons=true
toolbar_item_spacing=0
toolbar_interior_spacing=4
toolbar_separator_thickness=10
center_toolbar_handle=true
toolbutton_style=0
merge_menubar_with_toolbar=true
menubar_mouse_tracking=true
combo_as_lineedit=true
combo_menu=true
combo_focus_rect=true
hide_combo_checkboxes=true
inline_spin_indicators=true
inline_spin_separator=false
vertical_spin_indicators=false
spin_button_width=20
scroll_width=10
scroll_min_extent=40
scroll_arrows=false
scrollbar_in_view=true
transient_scrollbar=true
transient_groove=false
slider_width=4
slider_handle_width=18
slider_handle_length=26
check_size=16
progressbar_thickness=6
textless_progressbar=false
spread_progressbar=true
spread_header=true
groupbox_top_label=true
tree_branch_line=false
fill_rubberband=true
remove_extra_frames=true
splitter_width=1
layout_spacing=6
layout_margin=10
small_icon_size=16
button_icon_size=16
toolbar_icon_size=22
respect_DE=true

[GeneralColors]
window.color={hexa(m.BASE, m.WINDOW)}
base.color={hexa(m.VIEW, m.CONTENT)}
alt.base.color={hexa(*m.alt)}
button.color={hexa(m.shades[0])}
light.color={hexa(m.shades[1])}
mid.light.color={hexa(m.shades[2])}
dark.color={hexa(m.shades[3])}
mid.color={hexa(m.shades[4])}
highlight.color={hexa(FILL)}
inactive.highlight.color={hexa(m.inactive)}
text.color={main}
window.text.color={main}
button.text.color={main}
disabled.text.color={hexa(m.TEXT, .58)}
tooltip.base.color={hexa(m.VIEW)}
tooltip.text.color={main}
highlight.text.color=#ffffff{"" if m.dark else chr(10) + "inactive.highlight.text.color=" + main}
link.color={hexa(m.link)}
link.visited.color={hexa(m.visited)}
progress.indicator.text.color=#ffffff

[Hacks]
transparent_dolphin_view=false
transparent_ktitle_label=true
transparent_menutitle=true
transparent_arrow_button=true
transparent_pcmanfm_sidepane=true
blur_translucent=true
respect_darkness=true
force_size_grip=false
disabled_icon_opacity=45
normal_default_pushbutton=true
single_top_toolbar=false
no_selection_tint=true
"""]
    out += [
        part("PanelButtonCommand", "cap", "cap", "frame.expandedElement=cap", *cap, "focusFrame=true", "indicator.element=arrow", "indicator.size=10",
             "text.margin=true", sizes("text.margin", 3, 3, 8, 8), "text.iconspacing=5", "text.shadow=false", "min_height=+0.2font",
             text(normal=lit, focus=lit, press=lit, toggle=lit, normal_inactive=soft, toggle_inactive=soft)),
        part("PanelButtonTool", "cap", "cap", sizes("text.margin", 3, 3, 4, 4)),
        part("ToolbarButton", "cap", "cap"),
        part("Dock"), part("DockTitle", None, None, "text.bold=true", text(normal=soft, focus=main)),
        part("IndicatorSpinBox", "field", "field", "frame.expandedElement=field", "indicator.element=spin", "indicator.size=10"),
        part("RadioButton", None, "radio", text(normal=main, focus=main)),
        part("CheckBox", None, "check", text(normal=main, focus=main)),
        part("Focus", "focus", None, sizes("frame", 2)),
        part("GenericFrame", "pane", None, sizes("frame", 1), "frame.expansion=0"),
        part("LineEdit", "field", "field", "frame.expandedElement=field", sizes("text.margin", 3, 3, 8, 8)),
        part("DropDownButton", None, None, "indicator.element=arrow-down"),
        "[IndicatorArrow]\nindicator.element=arrow\nindicator.size=10\n",
        part("ToolboxTab", None, None, text(normal=soft, press=main, focus=main)),
        part("Tab", "seg", "seg", "frame.expandedElement=seg", "indicator.element=tab", "indicator.size=14", sizes("text.margin", 3, 3, 10, 10),
             "min_width=5font", text(normal=soft, focus=main, press=lit, toggle=lit, normal_inactive=idle, toggle_inactive=main)),
        part("TabFrame", "group", "group", sizes("frame", 6), "frame.expandedElement=group", "frame.expansion=24"),
        part("TabBarFrame"),
        part("TreeExpander", None, None, "indicator.element=tree", "indicator.size=11"),
        part("HeaderSection", "header", "header", sizes("frame", 1, 1, 2, 2), "frame.expansion=0",
             # wide on the right: Kvantum sizes list columns a little short, and the header is their minimum width
             sizes("text.margin", 3, 3, 6, 28),
             text(normal=soft, focus=main, press=main, toggle=main, normal_inactive=idle)),
        "[SizeGrip]\nindicator.element=size\n",
        part("Toolbar", None, None, "indicator.element=tool", "indicator.size=10", "text.margin=false", text(normal=main, focus=main, normal_inactive=soft)),
        part("Slider", "rail", None, sizes("frame", 2), "frame.expansion=0", "focusFrame=false"),
        part("SliderCursor", None, "knob"),
        part("Progressbar", "track", "track", sizes("frame", 3), "frame.expansion=0", "text.margin=false", text(normal=main, press=main, toggle=main, focus=main)),
        part("ProgressbarContents", "track-fill", "track-fill", sizes("frame", 3), "frame.expansion=0"),
        part("ItemView", "sel", "sel", "frame.expandedElement=sel", "frame.expansion=16", sizes("frame", 2), sizes("text.margin", 2, 2, 1, 1), "min_height=0",
             text(normal=main, focus=main, press="#ffffff", toggle="#ffffff" if m.dark else main, normal_inactive=main, press_inactive=main, toggle_inactive=main)),
        part("Splitter", None, "split", "indicator.element=splitgrip", "indicator.size=0"),
        part("Scrollbar", None, None, "indicator.size=0"),
        part("ScrollbarSlider", "thumb", None, sizes("frame", 5), "frame.expansion=0", "indicator.element=grip", "indicator.size=0"),
        part("ScrollbarGroove"),
        part("MenuItem", "item", "item", "frame.expandedElement=item", "frame.expansion=0", sizes("frame", 5, 5, 14, 14), sizes("text.margin", 0, 0, 4, 4),
             "text.iconspacing=9", "indicator.element=item", "indicator.size=10", text(normal=main, focus="#ffffff", press="#ffffff", toggle="#ffffff")),
        part("MenuBar"),
        part("MenuBarItem", "bar", "bar", "frame.expandedElement=bar", "frame.expansion=12", sizes("text.margin", 2, 2, 5, 5), "min_height=0",
             text(normal=main, focus=main, press=main, toggle=main)),
        part("TitleBar", None, None, "indicator.element=mdi", "indicator.size=14", text(normal=soft, focus=main)),
        part("ComboBox", "cap", "cap", "indicator.element=updown", "indicator.size=12"),
        part("Menu", "menu", "menu", sizes("frame", R_MENU), "frame.expansion=0", text(normal=main)),
        part("GroupBox", "group", "group", sizes("frame", 6), "frame.expandedElement=group", "frame.expansion=24", "text.bold=true", "text.margin=false", text(normal=main)),
        part("ToolTip", "tip", "tip", sizes("frame", R_TIP), "frame.expansion=0", "text.margin=false", text(normal=main)),
        part("StatusBar"),
    ]
    for name in ("Window", "Dialog"):
        out += [f"[{name}]\ninterior=true\ninterior.element=window\n", f"[{name}Translucent]\ninterior=true\ninterior.element=glass\n"]
    write(f"hyaline/Kvantum/Hyaline/{theme}.kvconfig", "# SPDX-License-Identifier: GPL-3.0-or-later\n# Generated by tools/build_kvantum.py\n" + "\n".join(out))


def contrast(fg, *layers, wall=255):
    """WCAG ratio of fg over (rgb, alpha) layers stacked on a plain grey wallpaper."""
    lum = lambda c: sum(k * (v / 255 / 12.92 if v <= 10 else ((v / 255 + .055) / 1.055) ** 2.4) for k, v in zip((.2126, .7152, .0722), c))
    rgb = lambda s: [int(v) for v in s.split(",")]
    back = [wall] * 3
    for colour, a in layers:
        back = [b * (1 - a) + c * a for b, c in zip(back, rgb(colour))]
    hi, lo = sorted((lum(rgb(fg)), lum(back)), reverse=True)
    return (hi + .05) / (lo + .05)


def check(name, m):
    import build_assets
    ids = [e.get("id") for e in ET.parse(build_assets.DATA / f"hyaline/Kvantum/Hyaline/{name}.svg").iter() if e.get("id")]
    assert len(ids) == len(set(ids)), "duplicate SVG ids"
    wall = 255 if m.dark else 0     # the backdrop that hurts most
    glass = (m.BASE, m.WINDOW)
    content = [glass, (m.VIEW, m.CONTENT)]
    pairs = [("window text", m.TEXT, [glass]), ("content text", m.TEXT, content), ("menu text", m.TEXT, [(m.BASE, m.MENU)]),
             ("tooltip text", m.TEXT, [(m.BASE, m.TIP)]), ("button text", WHITE if m.dark else m.TEXT, [glass, m.cap["normal"][:2]]),
             ("selected text", WHITE, [glass, (FILL, .96)])]
    if not m.dark:
        pairs += [("pressed button text", m.TEXT, [glass, m.cap["toggled"][:2]]), ("unfocused selection text", m.TEXT, content + [m.sel["toggled"]]),
                  ("default button text", m.TEXT, [glass, m.cap["default"][:2]]),
                  ("link", m.link, content), ("visited link", m.visited, content)]
    for what, fg, layers in pairs:
        ratio = contrast(fg, *layers, wall=wall)
        print(f"{name} {what}: {ratio:.2f}:1 over {'white' if wall else 'black'}")
        assert ratio >= 4.5, what


if __name__ == "__main__":
    for name, m in SKINS.items():
        svg(name, m)
        config(name, m)
        check(name, m)
