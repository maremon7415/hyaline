// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.kirigami as Kirigami

// The desktop's own wallpaper, and a drop of glass that fills with light while Plasma starts.
// Nothing moves between two stages, so a slow computer keeps its power for logging in.
Rectangle {
    id: root

    property string picture: "images_dark"
    property alias veil: veil.color
    property int stage // set by ksplashqml: 1 when the screen appears, 6 when the desktop is ready
    readonly property url share: Qt.resolvedUrl("../../../../../")
    readonly property bool lively: Kirigami.Units.longDuration > 1

    color: "#16181f"

    Image {
        id: wallpaper
        anchors.fill: parent
        source: root.share + "wallpapers/Hyaline/contents/" + root.picture + "/2560x1440.jpg"
        sourceSize: Qt.size(root.width, 0)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        opacity: status === Image.Ready ? 1 : 0
        Behavior on opacity {
            enabled: root.lively
            OpacityAnimator { duration: 500 }
        }
    }
    Rectangle {
        id: veil // clears as the drop fills, until this is the desktop you are about to see
        anchors.fill: parent
        color: "#0b0d14"
        opacity: 0.55 - 0.35 * drop.level
    }

    ShaderEffect {
        id: drop

        property real level: Math.min(1, root.stage / 6) * 0.86
        property real phase: 0
        property real slosh: 0
        readonly property real px: width * Screen.devicePixelRatio
        readonly property color tint: "#4f9dff"

        anchors.centerIn: parent
        width: Kirigami.Units.gridUnit * 9
        height: width
        blending: true
        fragmentShader: root.share + "hyaline/kit/orb.frag.qsb"
        opacity: wallpaper.status === Image.Loading ? 0 : 1

        Behavior on opacity {
            enabled: root.lively
            OpacityAnimator { duration: 500 }
        }
        Behavior on level {
            enabled: root.lively
            NumberAnimation { duration: 1100; easing.type: Easing.OutCubic }
        }
        onLevelChanged: if (root.lively && !wave.running) wave.restart()

        ParallelAnimation {
            id: wave
            NumberAnimation { target: drop; property: "phase"; from: 0; to: Math.PI * 2; duration: 1500 }
            SequentialAnimation {
                NumberAnimation { target: drop; property: "slosh"; to: 0.8; duration: 350; easing.type: Easing.OutQuad }
                NumberAnimation { target: drop; property: "slosh"; to: 0; duration: 1150; easing.type: Easing.InOutQuad }
            }
        }

        Image {
            anchors.centerIn: parent
            width: Math.round(parent.width * 0.46)
            height: width
            sourceSize: Qt.size(width, height)
            source: root.share + "icons/hicolor/scalable/actions/hyaline-logo-symbolic.svg"
            asynchronous: true
        }
    }
}
