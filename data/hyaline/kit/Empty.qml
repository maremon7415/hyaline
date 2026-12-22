// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.kirigami as Kirigami
import QtQuick.Layouts
import org.kde.plasma.components as PC

// What a desktop widget shows when it has nothing: a bead, one line, one hint and perhaps the way out.
Item {
    id: empty

    property string glyph
    property string title
    property string hint
    property string action
    readonly property bool wide: width > height * 1.3 // the bead beside the words
    readonly property int align: wide ? Text.AlignLeft : Text.AlignHCenter
    signal acted

    GridLayout {
        anchors.centerIn: parent
        width: parent.width
        columns: empty.wide ? 2 : 1
        columnSpacing: 16
        rowSpacing: 10

        Drop {
            visible: empty.wide || empty.height > 170
            Layout.alignment: Qt.AlignCenter
            implicitWidth: empty.wide ? Math.min(76, empty.height * 0.6, empty.width * 0.28) : 64
            implicitHeight: implicitWidth
            tint: Shared.pane(Kirigami.Theme.textColor, 0.30)
            Glyph { anchors.centerIn: parent; size: parent.width * 0.42; name: empty.glyph }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 3
            PC.Label {
                Layout.fillWidth: true
                horizontalAlignment: empty.align
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
                text: empty.title
                font.pixelSize: 16
                font.weight: Font.DemiBold
            }
            PC.Label {
                Layout.fillWidth: true
                horizontalAlignment: empty.align
                wrapMode: Text.Wrap
                maximumLineCount: 3
                elide: Text.ElideRight
                visible: text.length > 0 && empty.height > 90
                text: empty.hint
                textFormat: Text.PlainText
                font.pixelSize: 12
                opacity: 0.85
            }
            WordButton {
                Layout.alignment: empty.wide ? Qt.AlignLeft : Qt.AlignHCenter
                Layout.topMargin: 7
                Layout.maximumWidth: empty.width
                visible: text.length > 0
                text: empty.action
                size: 30
                tint: Shared.pane(Kirigami.Theme.textColor, 0.30)
                onClicked: empty.acted()
            }
        }
    }
}
