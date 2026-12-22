// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC

PC.AbstractButton {
    id: button

    property color tint: Shared.ink(Kirigami.Theme.textColor, 0.10)
    property color hoverTint: Qt.tint(tint, Shared.ink(Kirigami.Theme.textColor, 0.10))
    property real radius: height / 2
    property real strength: 1

    hoverEnabled: true
    opacity: enabled ? 1 : 0.4
    transform: Jelly { body: button; down: button.down }
    onPressed: surface.splash(pressX, pressY)
    // Keyboard activation has no pointer position.
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Space || event.key === Qt.Key_Return) {
            surface.splash(width / 2, height / 2);
        }
        if (event.key === Qt.Key_Return) {
            button.clicked();
            event.accepted = true;
        } else {
            event.accepted = false;
        }
    }

    background: Drop {
        id: surface
        radius: button.radius
        tint: button.hovered ? button.hoverTint : button.tint
        strength: button.strength
        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            visible: button.visualFocus
            radius: button.radius
            color: "transparent"
            border.width: 2
            border.color: Kirigami.Theme.focusColor
        }
    }
}
