// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick

// Squash while pressed, wobble back on release. Volume stays the same, like a drop.
Scale {
    id: jelly

    required property Item body
    property bool down: false
    property real amount: 1
    property real squash: down && Shared.water ? 1 : 0

    origin.x: body.width / 2
    origin.y: body.height / 2
    // The same few pixels on every size, so wide tiles do not balloon.
    xScale: 1 + squash * amount * Math.min(0.09, 5 / Math.max(1, body.width))
    yScale: 1 - squash * amount * Math.min(0.12, 5 / Math.max(1, body.height))

    Behavior on squash {
        enabled: Shared.lively
        SpringAnimation { spring: 5.5; damping: 0.20; mass: 0.9; epsilon: 0.004 }
    }
}
