// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick

// A bead of one colour. Ringed when it is the chosen one.
DropButton {
    id: swatch

    property color fill
    property bool on: false

    implicitWidth: 34
    implicitHeight: 34
    padding: 0
    tint: "transparent"
    hoverTint: "transparent"
    strength: 0
    Accessible.name: text
    Accessible.checkable: true
    Accessible.checked: on

    contentItem: Item {
        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            radius: width / 2
            color: "transparent"
            border.width: 2
            border.color: swatch.fill
            opacity: swatch.on ? 1 : 0
            scale: swatch.on ? 1 : 0.8
            Behavior on opacity { NumberAnimation { duration: 120 } }
            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
        }
        Drop {
            anchors.fill: parent
            anchors.margins: 4
            tint: swatch.hovered ? Qt.lighter(swatch.fill, 1.1) : swatch.fill
        }
    }
    Tip {
        text: swatch.text
        shown: (swatch.hovered || swatch.visualFocus) && !swatch.down
    }
}
