// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Shapes
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami
import "../../../../../hyaline/kit"

// The played part is water: it ripples while the music runs and lies flat when it stops.
T.Slider {
    id: bar

    property color tint: Kirigami.Theme.highlightColor
    property bool rippling: false
    property bool near: false // the pointer is on the widget
    property bool endless: false // a stream without a length: only the water
    readonly property real wavelength: 26
    property real swell: rippling ? 2.6 : 0
    property real drift: 0

    implicitHeight: 20
    hoverEnabled: true
    enabled: !endless
    transform: Jelly { body: bar; down: bar.pressed; amount: 0.5 }
    Behavior on swell { NumberAnimation { duration: Kirigami.Units.longDuration * 2; easing.type: Easing.OutCubic } }

    onRipplingChanged: drifting = 80
    onToChanged: drifting = 80 // the next song

    // One pixel a step: a slow drift that costs eight frames a second instead of sixty. Each of them still redraws
    // the whole desktop, so after ten seconds the wave rests until the pointer comes back.
    property int drifting: 0
    Timer {
        interval: 125
        repeat: true
        running: bar.rippling && Shared.lively && (bar.near || bar.hovered || bar.drifting > 0)
        onTriggered: {
            bar.drift = (bar.drift + 1) % bar.wavelength;
            bar.drifting = Math.max(0, bar.drifting - 1);
        }
    }

    background: Item {
        id: track
        readonly property real played: bar.endless ? width : bar.handle.x + bar.handle.width / 2

        Rectangle {
            x: track.played
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - x
            height: 4
            radius: 2
            color: Kirigami.Theme.textColor
            opacity: 0.32
        }
        Item {
            width: track.played
            height: parent.height
            clip: true
            Shape {
                x: bar.drift - bar.wavelength
                width: track.width + bar.wavelength
                height: parent.height
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeWidth: 4
                    strokeColor: bar.tint
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    joinStyle: ShapePath.RoundJoin
                    PathPolyline {
                        path: Array.from({ length: Math.ceil((track.width + bar.wavelength) / 2) + 1 }, (_, i) =>
                            Qt.point(i * 2, track.height / 2 + bar.swell * Math.sin(i * 4 * Math.PI / bar.wavelength)))
                    }
                }
            }
        }
    }
    handle: Drop {
        visible: !bar.endless
        x: bar.visualPosition * (bar.width - width)
        anchors.verticalCenter: parent.verticalCenter
        width: 16
        height: 16
        tint: "white"
        scale: bar.pressed ? 1.25 : bar.hovered || bar.visualFocus ? 1 : 0.75
        Behavior on scale { NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
        Rectangle {
            anchors.fill: parent
            anchors.margins: -2
            visible: bar.visualFocus
            radius: height / 2
            color: "transparent"
            border.width: 2
            border.color: Kirigami.Theme.focusColor
        }
    }
}
