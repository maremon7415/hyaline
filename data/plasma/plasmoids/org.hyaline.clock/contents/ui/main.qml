// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.kirigami as Kirigami
import QtQuick.Layouts
import org.kde.plasma.clock as PlasmaClock
import org.kde.plasma.components as PC
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import "../../../../../hyaline/kit"

PlasmoidItem {
    id: root

    readonly property date now: clock.dateTime
    readonly property int seconds: now.getSeconds()
    readonly property int minutes: now.getHours() * 60 + now.getMinutes()
    readonly property color dayTint: minutes < 330 || minutes >= 1230 ? "#7d82ff" : minutes < 600 ? "#ffb35c" : minutes < 1020 ? "#4aa8ff" : "#ff8368"

    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: (Shared.widgetCards ? PlasmaCore.Types.DefaultBackground : PlasmaCore.Types.ShadowBackground) | PlasmaCore.Types.ConfigurableBackground
    Plasmoid.contextualActions: [CustomizeAction { part: "clock" }]

    Covered { id: covered }
    PlasmaClock.Clock {
        id: clock
        trackSeconds: Shared.clockSeconds && !covered.yes
    }

    fullRepresentation: Item {
        id: card

        readonly property bool wide: width > height * 1.5
        readonly property int dial: wide ? Math.min(height, width * 0.38) : Math.min(width, height * 0.6)

        Layout.minimumWidth: 130
        Layout.minimumHeight: 70
        Layout.preferredWidth: 320
        Layout.preferredHeight: 128

        Shade { applet: root }

        // The liquid is how much of the day has passed.
        Orb {
            id: orb
            x: card.wide ? (card.dial - width) / 2 : (card.width - width) / 2
            y: card.wide ? (card.height - height) / 2 : (card.dial - height) / 2
            diameter: Math.round(card.dial * 0.84)
            value: root.minutes / 14.4
            caption: ""
            tint: root.dayTint
            calm: true
            Accessible.name: i18n("%1% of the day has passed", Math.round(value))

            Repeater {
                model: 12
                Item {
                    id: tick
                    required property int index
                    anchors.fill: parent
                    rotation: index * 30
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: orb.diameter * 0.085
                        width: Math.max(1.2, orb.diameter * 0.016)
                        height: orb.diameter * (tick.index % 3 ? 0.035 : 0.075)
                        radius: width / 2
                        antialiasing: true
                        color: "white"
                        opacity: tick.index % 3 ? 0.55 : 0.95
                    }
                }
            }
            component Hand: Rectangle {
                id: hand
                property real reach
                property real turn
                property real thick: 0.036
                x: (orb.diameter - width) / 2
                y: orb.diameter / 2 - height + width / 2
                width: Math.max(2, orb.diameter * thick)
                height: orb.diameter * reach + width / 2
                radius: width / 2
                antialiasing: true
                color: "white"
                border.width: 0.5
                border.color: Qt.rgba(0, 0, 0, 0.25)
                transform: Rotation {
                    origin.x: hand.width / 2
                    origin.y: hand.height - hand.width / 2
                    angle: hand.turn
                }
            }
            Hand { reach: 0.20; thick: 0.052; turn: root.minutes / 2 }
            Hand { reach: 0.33; turn: root.minutes % 60 * 6 }
        }

        Column {
            id: words
            x: card.wide ? card.dial + 18 : 0
            anchors.verticalCenter: card.wide ? parent.verticalCenter : undefined
            anchors.bottom: card.wide ? undefined : parent.bottom
            width: card.width - x
            readonly property real room: card.wide ? card.height : card.height - card.dial - 4
            readonly property int align: card.wide ? Text.AlignLeft : Text.AlignHCenter

            readonly property string short: Shared.time(root.now, false)
            readonly property string half: short.includes(Qt.locale().amText) && Qt.locale().amText ? Qt.locale().amText : short.includes(Qt.locale().pmText) ? Qt.locale().pmText : ""
            // about the width of "22:58" and its seconds, so the size never changes with the minutes
            readonly property int big: Math.max(12, Math.min(room * 0.62, width / 3.7))

            Row {
                id: clockRow
                x: card.wide ? 0 : (words.width - width) / 2
                spacing: words.big * 0.12
                Accessible.role: Accessible.StaticText
                Accessible.name: words.short
                PC.Label {
                    id: time
                    lineHeight: 0.95
                    text: words.short.replace(words.half, "").trim()
                    font.pixelSize: words.big
                    font.weight: Font.Light
                    font.features: { "tnum": 1 }
                }
                Column {
                    id: side
                    anchors.verticalCenter: time.verticalCenter
                    PC.Label { // keeps the place of the seconds, which are drawn below
                        id: place
                        visible: Shared.clockSeconds
                        opacity: 0
                        text: "00"
                        font.pixelSize: words.big * 0.42
                        font.weight: Font.Medium
                        font.features: { "tnum": 1 }
                    }
                    PC.Label {
                        visible: text.length > 0
                        text: words.half
                        font.pixelSize: Math.max(9, words.big * 0.2)
                        font.weight: Font.DemiBold
                        opacity: 0.75
                    }
                }
            }
            PC.Label {
                width: parent.width
                height: words.room * 0.24
                horizontalAlignment: words.align
                text: root.now.toLocaleDateString(Qt.locale(), "dddd, d MMMM")
                font.pixelSize: 26
                fontSizeMode: Text.Fit
                minimumPixelSize: 9
                elide: Text.ElideRight
                opacity: 0.8
            }
        }

        // Everything that moves each second.
        Live {
            id: live
            applet: root
            visible: Shared.clockSeconds
            Accessible.ignored: true

            // One tick a second around the dial. Only the tick that lights up repaints.
            Repeater {
                model: Shared.clockSeconds ? 60 : 0
                Item {
                    id: second
                    required property int index
                    readonly property bool lit: index <= root.seconds
                    x: orb.x + (orb.width - card.dial) / 2
                    y: orb.y + (orb.height - card.dial) / 2
                    width: card.dial
                    height: card.dial
                    rotation: index * 6
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.max(1.5, card.dial * 0.014)
                        height: card.dial * 0.055
                        radius: width / 2
                        antialiasing: true
                        color: second.lit ? root.dayTint : Kirigami.Theme.textColor
                        opacity: second.lit ? 1 : 0.4
                    }
                }
            }
            PC.Label {
                x: words.x + clockRow.x + side.x + place.x
                y: words.y + clockRow.y + side.y + place.y
                text: String(root.seconds).padStart(2, "0")
                color: root.dayTint
                font: place.font
                style: Text.Raised
                styleColor: live.edge
            }
        }
    }
}
