// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.kirigami as Kirigami

// The water surface behind every button. Costs nothing while still: the shader only
// re-runs when a property changes, and only a touch starts an animation.
ShaderEffect {
    id: drop

    property real radius: height / 2
    property color tint: Shared.ink(Kirigami.Theme.textColor, 0.10)
    property real strength: 1
    property real wave: 1
    readonly property vector2d size: Qt.vector2d(width, height)
    property vector2d touch: Qt.vector2d(0, 0)

    function splash(x, y) {
        touch = Qt.vector2d(x, y);
        if (Shared.lively) {
            ring.restart();
        }
    }

    blending: true
    fragmentShader: Qt.resolvedUrl("liquid.frag.qsb")

    NumberAnimation {
        id: ring
        target: drop
        property: "wave"
        from: 0.02
        to: 1
        duration: 850
        easing.type: Easing.OutQuad
    }
    Behavior on tint { ColorAnimation { duration: Kirigami.Units.longDuration } }
    Behavior on strength { NumberAnimation { duration: Kirigami.Units.shortDuration } }
}
