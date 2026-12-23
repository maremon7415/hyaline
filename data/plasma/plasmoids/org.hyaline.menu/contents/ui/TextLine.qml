// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC
import "../../../../../hyaline/kit"

// A setting that is typed. It counts when Return is pressed or the field is left.
Line {
    id: line

    property string value
    property string placeholder
    signal written(string value)

    PC.TextField {
        id: field
        Layout.preferredWidth: 230
        implicitHeight: 32
        leftPadding: 12
        rightPadding: 12
        maximumLength: 200
        placeholderText: line.placeholder
        Accessible.name: line.title
        font.pixelSize: 12
        background: Rectangle {
            radius: height / 2
            color: Shared.well(Kirigami.Theme.textColor, 0.28)
            border.width: field.activeFocus ? 2 : 1
            border.color: field.activeFocus ? Kirigami.Theme.focusColor : Shared.ink(Kirigami.Theme.textColor, 0.08)
        }
        onEditingFinished: if (text.trim() !== line.value) line.written(text.trim())
        Component.onCompleted: text = line.value
    }
    onValueChanged: if (!field.activeFocus) field.text = value
}
