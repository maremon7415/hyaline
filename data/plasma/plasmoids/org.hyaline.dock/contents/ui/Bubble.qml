// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Shapes
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC
import "../../../../../hyaline/kit"

// Name label with a small tail, like the one over the macOS dock.
Item {
    id: bubble

    property alias text: label.text
    readonly property int body: height - 6

    width: Math.ceil(Math.min(label.implicitWidth, 260)) + 25
    height: 34

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: Qt.alpha(Kirigami.Theme.backgroundColor, 0.94)
            strokeColor: Shared.ink(Kirigami.Theme.textColor, 0.16)
            strokeWidth: 1
            startX: 9
            startY: 0.5
            PathLine { x: bubble.width - 9; y: 0.5 }
            PathArc { x: bubble.width - 0.5; y: 9; radiusX: 8.5; radiusY: 8.5 }
            PathLine { x: bubble.width - 0.5; y: bubble.body - 9 }
            PathArc { x: bubble.width - 9; y: bubble.body - 0.5; radiusX: 8.5; radiusY: 8.5 }
            PathLine { x: bubble.width / 2 + 7; y: bubble.body - 0.5 }
            PathLine { x: bubble.width / 2; y: bubble.height - 0.5 }
            PathLine { x: bubble.width / 2 - 7; y: bubble.body - 0.5 }
            PathLine { x: 9; y: bubble.body - 0.5 }
            PathArc { x: 0.5; y: bubble.body - 9; radiusX: 8.5; radiusY: 8.5 }
            PathLine { x: 0.5; y: 9 }
            PathArc { x: 9; y: 0.5; radiusX: 8.5; radiusY: 8.5 }
        }
    }
    PC.Label {
        id: label
        x: 12
        width: parent.width - 24
        height: bubble.body
        verticalAlignment: Text.AlignVCenter
        textFormat: Text.PlainText
        elide: Text.ElideRight
        font.pixelSize: 13
    }
}
