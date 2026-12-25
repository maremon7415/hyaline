#!/usr/bin/env python3
"""Repo self-check: metadata parses, SVGs are well formed, and every glyph the QML names exists."""
import json
import re
import xml.etree.ElementTree as ET
from pathlib import Path

root = Path(__file__).resolve().parent.parent
glyphs = {p.name[len("hyaline-"):-len("-symbolic.svg")] for p in root.glob("data/icons/hicolor/scalable/actions/*.svg")}

for f in root.glob("data/**/*.json"):
    json.loads(f.read_text())
for f in root.glob("data/**/*.svg"):
    ET.parse(f)

# Qt moves a window off a monitor that goes away and never back, so every overlay has to name its screen.
overlays = [f for f in root.glob("data/**/*.qml") if "LayerShell.Window.scope:" in f.read_text()]
lost = [f.name for f in overlays if f.read_text().count("LayerShell.Window.scope:") != f.read_text().count("LayerShell.Window.screen:")]
assert overlays and not lost, f"overlay windows without LayerShell.Window.screen: {lost}"

used = set()
for f in root.glob("data/plasma/plasmoids/**/*.qml"):
    text = f.read_text()
    used |= set(re.findall(r'"hyaline-([\w-]+)-symbolic"', text))
    # every string literal on a `glyph:` line or returned by glyphFor()
    for line in text.splitlines():
        if re.search(r"glyph:|Glyph:|return ", line):
            used |= {s for s in re.findall(r'"([a-z]+(?:-[a-z0-9]+)*)"', line) if s in glyphs or "glyph:" in line and line.count('"') == 2}
missing = used - glyphs
assert not missing, f"glyphs used but not generated: {sorted(missing)}"
assert len(used) > 25, "glyph scan found suspiciously few names"
print(f"ok: {len(used)} glyphs used, {len(glyphs)} available")
