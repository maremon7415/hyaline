// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Shapes
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC
import "../../../../../hyaline/kit"

// What the pill says. Drawn in the bar, and again on the overlay while a drop leaves the pill.
Row {
    id: face

    required property var island
    readonly property string clockText: clock.text
    readonly property int unread: island.notifications.unreadNotificationsCount

    readonly property var said: island.reading ?? { icon: "", share: -1, text: "" }

    spacing: 9
    add: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Kirigami.Units.longDuration * 1.6 } }

    Row {
        visible: face.island.activity === "level"
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8
        Kirigami.Icon {
            anchors.verticalCenter: parent.verticalCenter
            visible: valid
            width: 16
            height: 16
            source: face.said.icon
            isMask: true
            color: Kirigami.Theme.textColor
        }
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            visible: face.said.share >= 0
            width: 96
            height: 5
            radius: 2.5
            color: Shared.ink(Kirigami.Theme.textColor, 0.22)
            Rectangle {
                width: Math.max(height, parent.width * Math.min(1, face.said.share))
                height: parent.height
                radius: parent.radius
                color: Shared.mark(Kirigami.Theme.highlightColor, Kirigami.Theme.textColor)
                Behavior on width { NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
            }
        }
        PC.Label {
            anchors.verticalCenter: parent.verticalCenter
            // as wide as "100%", so the bar is not laid out again with every step
            width: face.said.share >= 0 ? Math.max(implicitWidth, widest.advanceWidth) : Math.min(implicitWidth, 320)
            horizontalAlignment: face.said.share >= 0 ? Text.AlignRight : Text.AlignLeft
            text: face.said.text
            textFormat: Text.PlainText
            elide: Text.ElideRight
            font: clock.font
            TextMetrics { id: widest; font: clock.font; text: i18n("%1%", 100) }
        }
        Dot {}
    }
    Row {
        visible: face.island.activity === "media"
        anchors.verticalCenter: parent.verticalCenter
        spacing: 7
        Cover {
            anchors.verticalCenter: parent.verticalCenter
            width: 20
            height: 20
            radius: 6
            source: face.island.player?.artUrl ?? ""
        }
        PC.Label {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, 130)
            text: face.island.player?.track ?? ""
            textFormat: Text.PlainText
            elide: Text.ElideRight
            font.pixelSize: 12
            opacity: 0.85
        }
        // Decoration, not the real level. Stepped, so music costs a few small repaints a second and not sixty.
        Row {
            id: level
            property int beat: 0
            anchors.verticalCenter: parent.verticalCenter
            height: 12
            spacing: 2
            Timer {
                interval: 200
                repeat: true
                running: level.visible && Kirigami.Units.longDuration > 1
                onTriggered: level.beat++
            }
            Repeater {
                model: 4
                Rectangle {
                    required property int index
                    anchors.verticalCenter: parent.verticalCenter
                    width: 2
                    height: 3 + 9 * Math.abs(Math.sin(level.beat * (0.55 + index * 0.17) + index * 1.9))
                    radius: 1
                    color: Shared.mark(Kirigami.Theme.highlightColor, Kirigami.Theme.textColor)
                }
            }
        }
        Dot {}
    }
    Row {
        visible: face.island.activity === "job"
        anchors.verticalCenter: parent.verticalCenter
        spacing: 7
        Ring {
            value: face.island.jobPercent / 100
            color: Shared.mark(Kirigami.Theme.highlightColor, Kirigami.Theme.textColor)
        }
        PC.Label {
            anchors.verticalCenter: parent.verticalCenter
            text: i18n("%1%", face.island.jobPercent)
            font.pixelSize: 13
            font.weight: Font.DemiBold
            font.features: { "tnum": 1 }
        }
        Dot {}
    }
    Row {
        visible: face.island.activity === "focus"
        anchors.verticalCenter: parent.verticalCenter
        spacing: 7
        Ring {
            value: face.island.focusLeft / face.island.focusTotal
            color: face.island.resting ? Kirigami.Theme.positiveTextColor : Kirigami.Theme.neutralTextColor
        }
        PC.Label {
            anchors.verticalCenter: parent.verticalCenter
            text: face.island.focusText
            color: face.island.resting ? Kirigami.Theme.positiveTextColor : Kirigami.Theme.neutralTextColor
            font.pixelSize: 13
            font.weight: Font.DemiBold
            font.features: { "tnum": 1 }
        }
        Dot {}
    }
    PC.Label {
        visible: Shared.pillDate && face.island.activity !== "level"
        anchors.verticalCenter: parent.verticalCenter
        text: face.island.now.toLocaleDateString(Qt.locale(), "ddd d MMM")
        font.pixelSize: 13
        opacity: 0.75
    }
    PC.Label {
        id: clock
        anchors.verticalCenter: parent.verticalCenter
        text: Shared.time(face.island.now, Shared.pillSeconds)
        font.pixelSize: 13
        font.weight: Font.DemiBold
        font.features: { "tnum": 1 }
    }

    Rectangle {
        visible: face.unread > 0
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(height, count.implicitWidth + 8)
        height: 16
        radius: 8
        color: Shared.mark(Kirigami.Theme.highlightColor, Kirigami.Theme.textColor)
        PC.Label {
            id: count
            anchors.centerIn: parent
            text: face.unread > 99 ? "99+" : face.unread
            color: Shared.over(Shared.mark(Kirigami.Theme.highlightColor, Kirigami.Theme.textColor))
            font.pixelSize: 10
            font.weight: Font.Bold
            font.features: { "tnum": 1 }
        }
    }

    component Ring: Shape {
        id: ring
        property real value: 0
        property color color
        anchors.verticalCenter: parent.verticalCenter
        width: 16
        height: 16
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: 2.5
            strokeColor: Shared.ink(Kirigami.Theme.textColor, 0.18)
            fillColor: "transparent"
            PathAngleArc { centerX: 8; centerY: 8; radiusX: 6.5; radiusY: 6.5; startAngle: 0; sweepAngle: 360 }
        }
        ShapePath {
            strokeWidth: 2.5
            strokeColor: ring.color
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathAngleArc { centerX: 8; centerY: 8; radiusX: 6.5; radiusY: 6.5; startAngle: -90; sweepAngle: 360 * Math.max(0.01, Math.min(1, ring.value)) }
        }
    }
    component Dot: Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: 3
        height: 3
        radius: 1.5
        color: Kirigami.Theme.textColor
        opacity: 0.4
    }
}
