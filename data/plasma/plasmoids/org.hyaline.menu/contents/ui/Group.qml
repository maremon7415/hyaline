// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PC
import "../../../../../hyaline/kit"

// Settings that belong together: a small heading and a pane of glass with one line each.
ColumnLayout {
    id: group

    property string title
    default property alias lines: rows.data

    Layout.fillWidth: true
    spacing: 6

    PC.Label {
        Layout.leftMargin: 14
        visible: text.length > 0
        text: group.title
        font.pixelSize: 12
        font.weight: Font.DemiBold
        opacity: 0.7
        Accessible.role: Accessible.Heading
    }
    Card {
        Layout.fillWidth: true
        implicitHeight: rows.implicitHeight + 8
        ColumnLayout {
            id: rows
            anchors.fill: parent
            anchors.margins: 4
            spacing: 0
        }
    }
}
