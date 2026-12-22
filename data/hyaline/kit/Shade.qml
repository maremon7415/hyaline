// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Effects
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore

// A soft glow behind a desktop widget without a card, so its text stays readable: smoke under white text, milk under dark.
// Faint where the wallpaper already helps, stronger where it does not.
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
    readonly property bool dark: Kirigami.Theme.textColor.hslLightness > 0.5
    readonly property real against: dark ? look.bright : 1 - look.bright
    color: dark ? "#0b0f1a" : "#ffffff"
    opacity: carded ? 0 : against > 0.5 ? against * (dark ? 0.42 : 0.72) : dark ? 0.2 : 0.34
    visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: Kirigami.Units.longDuration * 2 } }

    // Plasma puts a dark copy of the widget under it. Under dark text that only blurs the letters, so there it turns white.
    Binding {
        target: {
            let box = shade.applet.parent;
            while (box && !box.background) {
                box = box.parent;
            }
            return box?.background?.children.find(c => c.samples !== undefined) ?? null;
        }
        property: "color"
        value: Qt.rgba(1, 1, 1, 0.45)
        when: target !== null && !shade.dark
    }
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
