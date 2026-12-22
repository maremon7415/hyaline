// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC

// Slide-in list used for networks, Bluetooth devices and sound outputs.
// Rows come from `delegateModel`; `describe(model)` maps one to {glyph, title, subtitle, on, busy}.
ColumnLayout {
    id: list

    property string title
    property var delegateModel
    property var describe
    property string emptyText
    signal back
    signal picked(var entry)
    signal settingsRequested

    spacing: 6

    RowLayout {
        Layout.fillWidth: true
        spacing: 2
        GlyphButton { plain: true; size: 28; glyph: "chevron-left"; text: i18n("Back"); onClicked: list.back() }
        PC.Label {
            Layout.fillWidth: true
            text: list.title
            font.pixelSize: 14
            font.weight: Font.DemiBold
        }
        GlyphButton { plain: true; size: 28; glyph: "settings"; text: i18n("More settings"); onClicked: list.settingsRequested() }
    }
    ListView {
        id: view
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        spacing: 2
        reuseItems: true
        boundsBehavior: Flickable.StopAtBounds
        model: list.delegateModel

        PC.Label {
            anchors.centerIn: parent
            width: parent.width - 20
            visible: view.count === 0
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: list.emptyText
            opacity: 0.6
            font.pixelSize: 12
        }
        delegate: DropButton {
            id: item
            required property var model
            required property int index
            readonly property var info: list.describe(model)

            width: ListView.view.width
            implicitHeight: 42
            Accessible.name: info.title
            onClicked: list.picked(model)
            onVisualFocusChanged: if (visualFocus) view.positionViewAtIndex(index, ListView.Contain)

            radius: 12
            tint: "transparent"
            hoverTint: Shared.ink(Kirigami.Theme.textColor, 0.09)
            strength: hovered || down ? 0.7 : 0
            contentItem: RowLayout {
                spacing: 9
                Kirigami.Icon {
                    Layout.leftMargin: 6
                    implicitWidth: 17
                    implicitHeight: 17
                    source: "hyaline-" + item.info.glyph + "-symbolic"
                    isMask: true
                    color: item.info.on ? Shared.mark(Kirigami.Theme.highlightColor, Kirigami.Theme.textColor) : Kirigami.Theme.textColor
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: -1
                    PC.Label { Layout.fillWidth: true; text: item.info.title; textFormat: Text.PlainText; font.pixelSize: 13; elide: Text.ElideRight }
                    PC.Label { Layout.fillWidth: true; visible: text.length > 0; text: item.info.subtitle; font.pixelSize: 11; opacity: 0.6; elide: Text.ElideRight }
                }
                Kirigami.Icon {
                    Layout.rightMargin: 6
                    visible: item.info.on
                    implicitWidth: 15
                    implicitHeight: 15
                    source: "hyaline-check-symbolic"
                    isMask: true
                    color: Kirigami.Theme.highlightColor
                }
            }
        }
    }
}
