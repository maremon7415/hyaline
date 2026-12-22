// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC

// Icon toggles, label opens details (when there are any).
RowLayout {
    id: row

    property string glyph
    property string title
    property string subtitle
    property bool on: false
    property bool hasDetails: false
    property color tint: Kirigami.Theme.highlightColor
    signal toggled
    signal opened

    spacing: 10

    GlyphButton {
        glyph: row.glyph
        on: row.on
        onTint: row.tint
        size: 34
        text: row.title
        Accessible.checkable: true
        Accessible.checked: row.on
        onClicked: row.toggled()
    }
    PC.AbstractButton {
        id: label
        Layout.fillWidth: true
        Layout.fillHeight: true
        hoverEnabled: true
        focusPolicy: row.hasDetails ? Qt.StrongFocus : Qt.NoFocus
        Accessible.name: row.hasDetails ? i18n("%1 details", row.title) : row.title
        Keys.onReturnPressed: click()
        onClicked: row.hasDetails ? row.opened() : row.toggled()

        background: Rectangle {
            radius: 9
            color: Shared.ink(Kirigami.Theme.textColor, label.hovered ? 0.07 : 0)
            border.width: label.visualFocus ? 2 : 0
            border.color: Kirigami.Theme.focusColor
        }
        contentItem: RowLayout {
            spacing: 4
            ColumnLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 4
                spacing: -1
                PC.Label {
                    Layout.fillWidth: true
                    text: row.title
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                PC.Label {
                    Layout.fillWidth: true
                    visible: text.length > 0
                    text: row.subtitle
                    textFormat: Text.PlainText
                    font.pixelSize: 11
                    opacity: 0.65
                    elide: Text.ElideRight
                }
            }
            Kirigami.Icon {
                visible: row.hasDetails
                implicitWidth: 13
                implicitHeight: 13
                source: "hyaline-chevron-right-symbolic"
                isMask: true
                color: Kirigami.Theme.textColor
                opacity: 0.5
            }
        }
    }
}
