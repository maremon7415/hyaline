// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.kirigami as Kirigami
import "../../../../../hyaline/kit"

// One place in the bar: the hover bead, the press wobble and the name, the same for every icon.
MouseArea {
    id: cell

    property string label
    property bool active: false // its menu or popup is open
    default property alias face: holder.data

    implicitWidth: 28
    height: parent?.height ?? 0
    hoverEnabled: true
    activeFocusOnTab: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    Accessible.role: Accessible.Button
    Accessible.name: label
    Accessible.onPressAction: Keys.returnPressed(null)
    Keys.onSpacePressed: event => Keys.returnPressed(event)
    onPressed: event => bead.splash(event.x - bead.x, event.y - bead.y)

    Drop {
        id: bead
        anchors.centerIn: parent
        width: parent.width - 1
        height: Math.min(26, parent.height - 4)
        radius: 9
        tint: Qt.alpha(Kirigami.Theme.textColor, cell.active ? 0.22 : 0.12)
        strength: cell.active || cell.containsMouse || cell.activeFocus ? 1 : 0
        opacity: strength
        visible: opacity > 0
    }
    Item {
        id: holder
        anchors.centerIn: parent
        width: 18
        height: 18
        transform: Jelly { body: holder; down: cell.pressed; amount: 1.3 }
    }
}
