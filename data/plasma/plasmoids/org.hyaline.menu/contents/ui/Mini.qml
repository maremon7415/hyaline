// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC
import "../../../../../hyaline/kit"

// A choice shown as a picture: a small glass window on the wallpaper, drawn with the values it stands for.
PC.AbstractButton {
    id: mini

    property bool on: false
    property real tint: 0.64
    property real corner: 18
    property bool dock: false // a row of icons at the bottom instead of a window
    property string leftDots
    property string rightDots

    readonly property url wallpaper: Qt.resolvedUrl("../../../../../wallpapers/Hyaline/contents/images/2560x1440.jpg")

    Layout.fillWidth: true
    implicitHeight: 116
    hoverEnabled: true
    Accessible.name: text
    Accessible.checkable: true
    Accessible.checked: on
    Keys.onReturnPressed: click()
    transform: Jelly { body: mini; down: mini.down }

    component Dots: Row {
        property string order
        spacing: 4
        Repeater {
            model: parent.order.split("").filter(c => "XIA".includes(c))
            Rectangle {
                required property string modelData
                width: 7
                height: 7
                radius: 3.5
                color: ({ X: "#ff635c", I: "#ffbe47", A: "#3dce6d" })[modelData]
            }
        }
    }

    background: Rectangle {
        radius: 14
        color: Shared.ink(Kirigami.Theme.textColor, mini.on ? 0.13 : mini.hovered ? 0.08 : 0)
        border.width: mini.on || mini.visualFocus ? 2 : 0
        border.color: mini.visualFocus ? Kirigami.Theme.focusColor : Kirigami.Theme.highlightColor
        Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }
    }
    contentItem: Item {
        Item {
            id: scene
            anchors { top: parent.top; left: parent.left; right: parent.right; margins: 7 }
            height: 78

            Kirigami.ShadowedImage {
                anchors.fill: parent
                radius: 8
                source: mini.wallpaper
                sourceSize.width: 420
                fillMode: Image.PreserveAspectCrop
            }
            Item {
                id: pane
                x: mini.dock ? 12 : 16
                y: mini.dock ? 42 : 12
                width: scene.width - 2 * x
                height: mini.dock ? 26 : scene.height - 22
                visible: !mini.dock || mini.tint >= 0
                layer.enabled: true
                layer.smooth: true
                layer.effect: MultiEffect {
                    maskEnabled: true
                    maskSource: shape
                    maskThresholdMin: 0.5
                    maskSpreadAtMin: 1
                }
                clip: true
                // Loaded tiny and stretched: a blur that costs nothing.
                Image {
                    x: -pane.x
                    y: -pane.y
                    width: scene.width
                    height: scene.height
                    source: mini.wallpaper
                    sourceSize.width: 26
                    smooth: true
                    fillMode: Image.PreserveAspectCrop
                }
                Rectangle {
                    anchors.fill: parent
                    color: Qt.alpha(Kirigami.Theme.backgroundColor, mini.tint)
                }
                Rectangle {
                    anchors.fill: parent
                    radius: shape.radius
                    color: "transparent"
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.35)
                }
                Dots { x: 9; y: 8; order: mini.leftDots }
                Dots { anchors.right: parent.right; anchors.rightMargin: 9; y: 8; order: mini.rightDots }
                Column {
                    visible: !mini.dock
                    x: 10
                    y: 25
                    spacing: 6
                    Repeater {
                        model: [0.62, 0.44]
                        Rectangle {
                            required property real modelData
                            width: (pane.width - 20) * modelData
                            height: 4
                            radius: 2
                            color: Kirigami.Theme.textColor
                            opacity: 0.55
                        }
                    }
                }
            }
            Row {
                anchors.centerIn: pane
                visible: mini.dock
                spacing: 5
                Repeater {
                    model: ["#4f9dff", "#8d6bff", "#f0883e", "#3dae5c"]
                    Rectangle { required property string modelData; width: 14; height: 14; radius: 4; color: modelData }
                }
            }
            Rectangle {
                id: shape
                width: pane.width
                height: pane.height
                radius: mini.corner * 0.62
                visible: false
                layer.enabled: true
            }
        }
        PC.Label {
            anchors { top: scene.bottom; topMargin: 6; left: parent.left; right: parent.right }
            horizontalAlignment: Text.AlignHCenter
            text: mini.text
            elide: Text.ElideRight
            font.pixelSize: 12
            font.weight: mini.on ? Font.Bold : Font.Normal
            opacity: mini.on ? 1 : 0.8
        }
    }
}
