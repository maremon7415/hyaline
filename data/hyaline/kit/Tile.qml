// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC

DropButton {
    id: tile

    property string glyph
    property string title
    property bool on: false
    property color onTint: Kirigami.Theme.highlightColor
    readonly property bool tall: height > 88
    readonly property color ink: on ? Shared.over(onTint) : Kirigami.Theme.textColor

    Layout.fillWidth: true
    Layout.fillHeight: true
    // Drop keeps 2px free for its ripple; push that outside so tiles line up with cards.
    topInset: -2
    bottomInset: -2
    leftInset: -2
    rightInset: -2
    radius: 17
    tint: on ? Qt.alpha(onTint, 0.92) : Shared.ink(Kirigami.Theme.textColor, 0.075)
    hoverTint: on ? Qt.lighter(onTint, 1.08) : Shared.ink(Kirigami.Theme.textColor, 0.14)
    Accessible.name: title
    Accessible.checkable: true
    Accessible.checked: on

    contentItem: GridLayout {
        columns: tile.tall ? 1 : 2
        columnSpacing: 7
        rowSpacing: 0
        Glyph {
            Layout.leftMargin: tile.tall ? 12 : 9
            Layout.topMargin: tile.tall ? 12 : 0
            Layout.alignment: tile.tall ? Qt.AlignTop : Qt.AlignVCenter
            size: tile.tall ? 22 : 18
            name: tile.glyph
            color: tile.ink
        }
        PC.Label {
            Layout.fillWidth: true
            Layout.leftMargin: tile.tall ? 12 : 0
            Layout.rightMargin: 6
            Layout.bottomMargin: tile.tall ? 11 : 0
            Layout.alignment: tile.tall ? Qt.AlignBottom : Qt.AlignVCenter
            text: tile.title
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
            lineHeight: 0.92
            font.pixelSize: 12
            font.weight: Font.DemiBold
            color: tile.ink
        }
    }
}
