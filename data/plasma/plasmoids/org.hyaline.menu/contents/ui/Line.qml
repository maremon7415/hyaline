// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC

// One setting: what it is, an optional hint, and the control at the right.
Item {
    id: line

    property string title
    property string hint
    default property alias control: slot.data

    Layout.fillWidth: true
    implicitHeight: Math.max(46, words.implicitHeight + 16)

    Rectangle {
        anchors { top: parent.top; left: parent.left; right: parent.right; leftMargin: 12; rightMargin: 12 }
        visible: line.y > 0
        height: 1
        color: Kirigami.Theme.textColor
        opacity: 0.08
    }
    ColumnLayout {
        id: words
        anchors { left: parent.left; leftMargin: 12; right: slot.left; rightMargin: 14; verticalCenter: parent.verticalCenter }
        spacing: 1
        opacity: line.enabled ? 1 : 0.45
        PC.Label {
            Layout.fillWidth: true
            text: line.title
            font.pixelSize: 13
            wrapMode: Text.Wrap
        }
        PC.Label {
            Layout.fillWidth: true
            visible: text.length > 0
            text: line.hint
            font.pixelSize: 11
            opacity: 0.65
            wrapMode: Text.Wrap
        }
    }
    RowLayout {
        id: slot
        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
        spacing: 10
    }
}
