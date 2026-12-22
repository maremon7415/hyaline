// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Effects
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore

// Soft smoke behind a desktop widget without a card, so white text stays readable. Faint on dark wallpapers, stronger on bright ones.
RectangularShadow {
    id: shade

    required property Item applet
    readonly property bool carded: Boolean(applet.plasmoid.effectiveBackgroundHints & PlasmaCore.Types.StandardBackground)
    // The desktop above this widget, found through its parents: Plasma hands widgets no other way to it.
    readonly property var wallpaper: {
        let item = applet;
        while (item && !item.wallpaper) {
            item = item.parent;
        }
        return item?.wallpaper ?? null;
    }

    // Next to the applet, not in it: Plasma draws a dark copy of everything inside, and cuts it at the edge.
    parent: applet.parent
    x: applet.x - 4 // no anchors: the applet gets its parent later
    y: applet.y - 4
    width: applet.width + 8
    height: applet.height + 8
    z: -2
    blur: 46
    radius: 34
    color: "#0b0f1a"
    opacity: carded ? 0 : look.bright > 0.5 ? look.bright * 0.42 : 0.2
    visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: Kirigami.Units.longDuration * 2 } }

    Kirigami.ImageColors {
        id: look
        readonly property real bright: palette.length === 0 ? 0 : 0.299 * average.r + 0.587 * average.g + 0.114 * average.b
        source: shade.wallpaper
    }
    Connections {
        target: shade.wallpaper
        function onAccentColorChanged() { look.update(); } // Plasma's own signal for "the picture changed"
    }
}
