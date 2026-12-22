// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Shapes

// Filled line of the last `capacity` samples, newest at the right.
Item {
    id: spark

    property color tint
    property int capacity: 40
    property var samples: Array(capacity).fill(0) // a flat baseline until there is history
    property real floor: 1024 // smallest full-scale value, so idle noise stays flat
    readonly property real peak: Math.max(floor, ...samples)

    function push(v) {
        samples = samples.concat(Number(v) || 0).slice(-capacity);
    }
    function points(closed) {
        const step = width / (capacity - 1);
        const start = width - (samples.length - 1) * step;
        const line = samples.map((v, i) => Qt.point(start + i * step, height - 2 - (height - 4) * v / peak));
        return closed && line.length ? [Qt.point(start, height), ...line, Qt.point(width, height)] : line;
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: -1
            fillGradient: LinearGradient {
                y1: 0
                y2: spark.height
                GradientStop { position: 0; color: Qt.alpha(spark.tint, 0.45) }
                GradientStop { position: 1; color: Qt.alpha(spark.tint, 0.02) }
            }
            PathPolyline { path: spark.points(true) }
        }
        ShapePath {
            strokeWidth: 1.8
            strokeColor: spark.tint
            fillColor: "transparent"
            joinStyle: ShapePath.RoundJoin
            capStyle: ShapePath.RoundCap
            PathPolyline { path: spark.points(false) }
        }
    }
}
