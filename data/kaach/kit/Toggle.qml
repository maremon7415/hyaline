// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami

// On/off switch: a bead of water in a channel. `name` is what a screen reader says.
// `checked` is only read from outside; act on `flipped`.
T.Switch {
    id: control

    property string name
    signal flipped(bool on)

    implicitWidth: 46
    implicitHeight: 28
    hoverEnabled: true
    opacity: enabled ? 1 : 0.4
    Accessible.name: name
    onToggled: {
        bead.splash(bead.width / 2, bead.height / 2);
        flipped(checked);
    }
    Keys.onReturnPressed: click()

    background: Drop {
        radius: height / 2
        tint: control.checked ? Qt.alpha(Kirigami.Theme.highlightColor, 0.95) : Shared.ink(Kirigami.Theme.textColor, control.hovered ? 0.20 : 0.13)
        strength: 0.6
        Rectangle {
            anchors.fill: parent
            anchors.margins: -1
            visible: control.visualFocus
            radius: height / 2
            color: "transparent"
            border.width: 2
            border.color: Kirigami.Theme.focusColor
        }
    }
    indicator: Drop {
        id: bead
        x: control.visualPosition * (control.width - width)
        // stretched while pressed, like a drop about to let go
        width: control.down && Shared.water ? 34 : 28
        height: 28
        radius: 14
        tint: Qt.rgba(1, 1, 1, 0.94)
        scale: 0.86
        Behavior on x { NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
        Behavior on width { NumberAnimation { duration: Kirigami.Units.shortDuration } }
    }
}
