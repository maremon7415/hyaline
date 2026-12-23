// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.kirigami as Kirigami
import "../../../../../hyaline/kit"

// One icon with its dot. Lives twice: at rest in the panel, and on the stage that draws the wave.
Item {
    id: icon

    required property var row
    required property int slot
    property alias source: face.source
    property bool running: false
    property bool starting: false
    property bool attention: false
    property int badge: 0 // unread notifications
    property real progress: -1 // of a copy or download, 0 to 1

    readonly property var dock: row.dock
    readonly property bool held: dock.dragSlot === slot
    readonly property bool lifting: hop.running || slide.running
    property real shift: 0
    property real lift: 0
    property int hops: 0
    property int oldSlot: slot

    function bounce() {
        if (row.stage && dock.animated && Shared.dockBounce && !hop.running) {
            hops = 0;
            hop.start();
        }
    }
    function glide(from) {
        if (row.stage && dock.animated) {
            shift = from;
            slide.restart();
        }
    }

    width: dock.iconSize
    height: row.height
    x: (held ? dock.pointer : row.wave.c[slot] + shift) - width / 2
    z: held ? 1 : 0

    onStartingChanged: if (starting) bounce()
    onAttentionChanged: if (attention) bounce()
    Component.onCompleted: if (starting || attention) bounce()
    onLiftingChanged: dock.lifts += lifting ? 1 : -1
    Component.onDestruction: if (lifting) --dock.lifts
    onSlotChanged: {
        if (dock.reordering) {
            glide(shift + row.wave.c[oldSlot] - row.wave.c[slot]);
        }
        oldSlot = slot;
    }
    onHeldChanged: if (!held && !dock.reordering) glide(dock.pointer - row.wave.c[slot])

    Connections {
        target: icon.dock
        function onHop(slot) {
            if (slot === icon.slot) {
                icon.bounce();
            }
        }
    }

    // Real time on purpose, like the springs: a jump at half its duration reads as a twitch.
    SequentialAnimation {
        id: hop
        NumberAnimation { target: icon; property: "lift"; to: icon.dock.iconSize * 0.5; duration: 290; easing.type: Easing.OutQuad }
        NumberAnimation { target: icon; property: "lift"; to: 0; duration: 290; easing.type: Easing.InQuad }
        onFinished: {
            // An app that wants attention jumps a few times, then only its dot keeps asking.
            if (icon.starting || (icon.attention && ++icon.hops < 4)) {
                start();
            }
        }
    }
    SpringAnimation {
        id: slide
        target: icon
        property: "shift"
        to: 0
        spring: 5
        damping: 0.42
        epsilon: 0.2
    }

    Kirigami.Icon {
        id: face
        // The stage loads the icon at its largest size and scales down, so it is sharp at the top of the wave.
        readonly property real quality: icon.row.stage ? icon.dock.geo.peak : 1
        anchors.horizontalCenter: parent.horizontalCenter
        y: icon.dock.ground - height - icon.lift
        width: Math.round(icon.dock.iconSize * quality)
        height: width
        roundToIconSize: false
        animated: false
        fallback: "application-x-executable"
        transformOrigin: Item.Bottom
        scale: icon.row.wave.s[icon.slot] * icon.dock.iconSize / width
        opacity: icon.dock.pressedSlot === icon.slot && !icon.held ? 0.6 : 1

        Rectangle { // dark under the bar, so it shows on any icon
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height * 0.76
            visible: icon.progress >= 0
            width: Math.round(parent.width * 0.78)
            height: Math.max(4, Math.round(parent.height * 0.11))
            radius: height / 2
            color: Qt.rgba(0, 0, 0, 0.62)
            Rectangle {
                readonly property int edge: Math.max(1, Math.round(parent.height * 0.2))
                x: edge
                y: edge
                height: parent.height - 2 * edge
                width: Math.max(height, (parent.width - 2 * edge) * Math.max(0, Math.min(1, icon.progress)))
                radius: height / 2
                color: "white"
            }
        }
        Rectangle { // in the icon, so it swells and hops with it
            x: parent.width - width * 0.82
            y: -height * 0.12
            visible: icon.badge > 0
            width: Math.max(height, number.implicitWidth + height * 0.5)
            height: Math.round(parent.width * 0.38)
            radius: height / 2
            color: "#e5342b"
            border.width: Math.max(1, height * 0.05)
            border.color: Qt.rgba(1, 1, 1, 0.35)
            Text {
                id: number
                anchors.centerIn: parent
                text: icon.badge > 99 ? "99+" : icon.badge
                color: "white"
                font.family: Kirigami.Theme.defaultFont.family
                font.pixelSize: Math.max(7, parent.height * 0.66)
                font.weight: Font.Bold
            }
        }
    }
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        y: icon.dock.ground + Math.max(2, Math.round(icon.dock.iconSize * 0.055))
        visible: icon.running && (Shared.dockMark !== "none" || icon.attention)
        height: Math.max(3, Math.round(icon.dock.iconSize * 0.07))
        width: Shared.dockMark === "line" ? Math.round(icon.dock.iconSize * 0.36) : height
        radius: height / 2
        color: icon.attention ? Kirigami.Theme.neutralTextColor : Kirigami.Theme.textColor
        opacity: icon.attention ? 1 : 0.85
    }
}
