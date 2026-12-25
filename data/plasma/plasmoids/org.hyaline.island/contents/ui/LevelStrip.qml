// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick

// One side of the pill and the empty bar next to it. The wheel changes a level, and resting on the empty part shows it.
Item {
    id: strip

    required property Item pill
    required property var levels
    required property string kind
    required property bool before // left of the pill
    required property real gap // how wide the empty part is

    x: before ? -gap : pill.width / 2
    y: -12 // up to the screen edge, across the gap over a floating bar
    width: pill.width / 2 + gap
    height: pill.height + 24

    // The pill grows when it shows a level and may slide under the pointer, so its own half keeps the level but never starts it.
    readonly property bool outside: hover.hovered && (before ? hover.point.position.x < gap : hover.point.position.x > pill.width / 2)

    HoverHandler {
        id: hover
        onHoveredChanged: {
            if (!hovered && strip.levels.held === strip.kind) {
                strip.levels.held = "";
            }
        }
    }
    Timer { // not for a pointer that only passes by
        interval: 150
        running: strip.outside
        onTriggered: strip.levels.held = strip.kind
    }
    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => strip.levels.turn(strip.kind, event.angleDelta.y / 120)
    }
}
