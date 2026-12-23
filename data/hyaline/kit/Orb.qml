// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC

// Liquid gauge. The surface sloshes when the level moves, then settles and stops drawing.
Item {
    id: orb

    property real value: 0 // 0..100
    property string label
    property string caption: Math.round(value)
    property color tint: Kirigami.Theme.highlightColor
    property int diameter: 54
    property bool calm: false // level jumps, waves only on demand: for always-visible widgets
    property color edge: "transparent" // behind the ball and the label, where nothing else keeps them readable

    implicitWidth: diameter
    implicitHeight: diameter + (label ? 20 : 0)
    Accessible.role: Accessible.StaticText
    Accessible.name: i18n("%1 %2%", label, Math.round(value))

    function stir(amount) {
        if (Shared.lively) {
            settle.stop();
            rise.to = Math.max(ball.slosh, Math.min(1, amount));
            roll.from = ball.phase % (2 * Math.PI);
            roll.to = roll.from + 4 * Math.PI;
            settle.start();
        }
    }
    onValueChanged: {
        const jump = Math.abs(value / 100 - ball.level);
        if (!calm && jump > 0.04) { // small drift glides, it does not make waves
            stir(0.25 + jump * 4);
        }
    }

    Rectangle {
        visible: orb.edge.a > 0
        anchors.fill: ball
        anchors.margins: 1
        radius: width / 2
        antialiasing: true
        color: orb.edge
    }
    ShaderEffect {
        id: ball
        property real level: Math.max(0, Math.min(1, orb.value / 100))
        property real phase: 0
        property real slosh: 0.12
        readonly property real px: width * Screen.devicePixelRatio
        property color tint: orb.tint
        width: orb.diameter
        height: orb.diameter
        anchors.horizontalCenter: parent.horizontalCenter
        blending: true
        fragmentShader: Qt.resolvedUrl("orb.frag.qsb")
        Behavior on level {
            enabled: !orb.calm
            NumberAnimation { duration: Kirigami.Units.longDuration * 4; easing.type: Easing.OutBack; easing.overshoot: 1.4 }
        }
        ParallelAnimation {
            id: settle
            SequentialAnimation {
                NumberAnimation { id: rise; target: ball; property: "slosh"; duration: 220; easing.type: Easing.OutQuad }
                NumberAnimation { target: ball; property: "slosh"; to: 0.12; duration: 2400; easing.type: Easing.OutQuad }
            }
            NumberAnimation { id: roll; target: ball; property: "phase"; duration: 2620; easing.type: Easing.OutCubic }
        }
        HoverHandler {
            onHoveredChanged: if (hovered) orb.stir(0.7)
        }
        TapHandler {
            id: tap
            onTapped: orb.stir(1)
        }
        transform: Jelly { body: ball; down: tap.pressed }
    }
    PC.Label {
        anchors.centerIn: ball
        text: orb.caption
        color: "white"
        style: Text.Raised
        styleColor: Qt.rgba(0, 0, 0, 0.55)
        font.pixelSize: Math.round(orb.diameter * 0.27)
        font.weight: Font.Bold
        font.features: { "tnum": 1 }
    }
    PC.Label {
        visible: orb.label.length > 0
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        text: orb.label
        style: orb.edge.a > 0 ? Text.Raised : Text.Normal
        styleColor: orb.edge
        font.pixelSize: 11
        opacity: orb.edge.a > 0 ? 0.9 : 0.7
    }
}
