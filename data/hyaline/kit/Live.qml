// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.kirigami as Kirigami

// For the part of a desktop widget that changes by itself. It lies over the widget, not in it: Plasma draws a blurred
// dark copy of everything inside, so there each change draws the copy again, and then the whole desktop a second time.
Item {
    id: live

    required property Item applet
    // Text in here has no such copy behind it, so it takes this as the colour of its raised style.
    readonly property color edge: Kirigami.Theme.textColor.hslLightness > 0.5 ? Qt.rgba(0, 0, 0, 0.45) : Qt.rgba(1, 1, 1, 0.45)

    parent: applet.parent
    x: applet.x // no anchors: the applet gets its parent later
    y: applet.y
    z: applet.z
    width: applet.width
    height: applet.height
}
