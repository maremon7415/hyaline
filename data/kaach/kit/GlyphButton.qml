// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.kirigami as Kirigami

// Round icon bead. `text` is the accessible name and tooltip.
DropButton {
    id: button

    property string glyph
    property int size: 36
    property int glyphSize: Math.round(size * 0.5)
    property bool on: false
    property bool plain: false
    property color onTint: Kirigami.Theme.highlightColor

    implicitWidth: size
    implicitHeight: size
    tint: on ? onTint : Shared.ink(Kirigami.Theme.textColor, plain ? 0 : 0.10)
    hoverTint: on ? Qt.lighter(onTint, 1.12) : Shared.ink(Kirigami.Theme.textColor, plain ? 0.10 : 0.20)
    strength: plain && !hovered && !down ? 0 : 1

    Accessible.name: text

    Tip {
        text: button.text
        shown: (button.hovered || button.visualFocus) && !button.down
    }

    contentItem: Item {
        Glyph {
            anchors.centerIn: parent
            width: button.glyphSize
            height: button.glyphSize
            name: button.glyph
            color: button.on ? Shared.over(button.onTint) : Kirigami.Theme.textColor
        }
    }
}
