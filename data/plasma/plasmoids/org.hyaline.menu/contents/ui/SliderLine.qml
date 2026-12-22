// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PC
import "../../../../../hyaline/kit"

Line {
    id: line

    property real amount
    property real from: 0
    property real to: 1
    property real step: 0.05
    property string glyph
    property string reading // the value in words
    signal chosen(real amount)

    PC.Label {
        text: line.reading
        font.pixelSize: 12
        font.features: { "tnum": 1 }
        opacity: 0.75
    }
    LevelSlider {
        id: slider
        Layout.preferredWidth: 210
        implicitHeight: 30
        name: line.title
        glyph: line.glyph
        from: line.from
        to: line.to
        stepSize: line.step
        snapMode: LevelSlider.SnapAlways
        onMoved: line.chosen(value)
        Component.onCompleted: value = line.amount
    }
    onAmountChanged: if (!slider.pressed) slider.value = amount
}
