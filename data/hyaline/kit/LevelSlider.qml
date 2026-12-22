// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami

// Thick capsule slider with the glyph riding inside the fill.
T.Slider {
    id: slider

    property string glyph
    property string name
    signal glyphClicked

    implicitHeight: 34
    from: 0
    to: 1
    stepSize: 0.05
    live: true
    hoverEnabled: true
    opacity: enabled ? 1 : 0.4
    Accessible.name: name
    Keys.onReturnPressed: glyphClicked()
    transform: Jelly { body: slider; down: slider.pressed; amount: 0.7 }
    onPressedChanged: fill.splash(fill.width - height / 2, height / 2)

    WheelHandler {
        onWheel: event => {
            slider.value += event.angleDelta.y / 120 * slider.stepSize; // touchpads send many tiny steps
            slider.moved();
        }
    }

    // Not inside the background: the slider itself would get the press before it.
    // A press here must not jump the level to zero: a click is the glyph's, a drag is the slider's.
    MouseArea {
        width: 31
        height: slider.height
        preventStealing: true
        property real startX
        onPressed: mouse => startX = mouse.x
        onPositionChanged: mouse => {
            if (!slider.pressed && Math.abs(mouse.x - startX) < 5) {
                return;
            }
            slider.pressed = true;
            slider.value = slider.valueAt((mapToItem(slider, mouse.x, 0).x - slider.height / 2) / (slider.width - slider.height));
            slider.moved();
        }
        onReleased: slider.pressed ? slider.pressed = false : slider.glyphClicked()
        onCanceled: slider.pressed = false
    }

    background: Rectangle {
        radius: height / 2
        color: Shared.well(Kirigami.Theme.textColor, 0.28)
        border.width: slider.visualFocus ? 2 : 1
        border.color: slider.visualFocus ? Kirigami.Theme.focusColor : Shared.ink(Kirigami.Theme.textColor, 0.08)

        Drop {
            id: fill
            anchors.verticalCenter: parent.verticalCenter
            width: slider.height + slider.visualPosition * (slider.width - slider.height)
            height: parent.height
            radius: height / 2
            tint: Qt.rgba(1, 1, 1, slider.hovered || slider.pressed ? 0.96 : 0.86)
            // Follows the pointer exactly while dragging, glides otherwise.
            Behavior on width {
                enabled: !slider.pressed
                NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic }
            }
        }
        Kirigami.Icon {
            x: 9
            anchors.verticalCenter: parent.verticalCenter
            width: 17
            height: 17
            source: "hyaline-" + slider.glyph + "-symbolic"
            isMask: true
            color: "#1a1d26"
        }
    }
    handle: Item {
        x: slider.visualPosition * (slider.width - width)
        width: slider.height
        height: slider.height
    }
}
