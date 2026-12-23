// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kitemmodels as KItemModels
import org.kde.plasma.components as PC
import org.kde.plasma.core as PlasmaCore
import "../../../../../hyaline/kit"

// What was copied lately. A click puts it back on the clipboard. Pinned entries stay on top, also when the rest is cleared.
PlasmaCore.AppletPopup {
    id: popup

    required property var history // Klipper's own model, so Meta+V and this always agree
    property real closedAt: 0

    popupDirection: Qt.BottomEdge
    margin: 6
    animated: true
    hideOnWindowDeactivate: true
    onVisibleChanged: {
        if (visible) {
            find.text = "";
            sorted.invalidate();
            list.currentIndex = -1;
            requestActivate();
            find.forceActiveFocus();
        } else {
            closedAt = Date.now();
        }
    }
    Connections { // a sorted model puts a new entry last among equal ones, but sorting all of them keeps the order
        target: popup.history
        enabled: popup.visible
        function onRowsInserted() { Qt.callLater(sorted.invalidate); }
        function onDataChanged() { Qt.callLater(sorted.invalidate); }
    }
    function use(uuid) {
        history.moveToTop(uuid);
        visible = false;
    }

    mainItem: Item {
        implicitWidth: 330
        implicitHeight: Math.max(240, Math.min(430, 42 + list.contentHeight))
        width: implicitWidth
        height: implicitHeight

        ColumnLayout {
            anchors.fill: parent
            spacing: 8
            Keys.onEscapePressed: popup.visible = false

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                PC.TextField {
                    id: find
                    Layout.fillWidth: true
                    implicitHeight: 34
                    leftPadding: 34
                    placeholderText: i18n("Search clipboard")
                    font.pixelSize: 13
                    background: Drop {
                        radius: 11
                        tint: Shared.well(Kirigami.Theme.textColor, 0.22)
                        Glyph { x: 11; anchors.verticalCenter: parent.verticalCenter; size: 15; name: "search"; opacity: 0.7 }
                    }
                    Keys.onDownPressed: list.currentIndex = Math.min(list.count - 1, list.currentIndex + 1)
                    Keys.onUpPressed: list.currentIndex = Math.max(0, list.currentIndex - 1)
                    onAccepted: {
                        const row = list.itemAtIndex(Math.max(0, list.currentIndex));
                        if (row) popup.use(row.model.uuid);
                    }
                }
                GlyphButton {
                    size: 34
                    glyph: "trash"
                    text: i18n("Clear all but pinned")
                    enabled: list.count > 0
                    onClicked: popup.history.clearHistory()
                }
            }

            ListView {
                id: list
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 6
                boundsBehavior: Flickable.DragOverBounds
                model: KItemModels.KSortFilterProxyModel {
                    id: sorted
                    sourceModel: popup.history
                    filterRoleName: "display"
                    filterString: find.text.trim()
                    filterCaseSensitivity: Qt.CaseInsensitive
                    sortRoleName: "starred" // equal ones keep their order, the newest first
                    sortOrder: Qt.DescendingOrder
                }
                remove: Transition {
                    enabled: Shared.lively
                    NumberAnimation { properties: "opacity"; to: 0; duration: 130 }
                    NumberAnimation { properties: "scale"; to: 0.85; duration: 130 }
                }
                displaced: Transition {
                    enabled: Shared.lively
                    NumberAnimation { property: "y"; duration: 220; easing.type: Easing.OutCubic }
                }

                delegate: MouseArea {
                    id: row

                    required property var model
                    required property int index
                    readonly property bool picture: model.type === 4
                    readonly property bool pinned: model.starred === true
                    readonly property size full: model.imageSize ?? Qt.size(0, 0)
                    readonly property string words: String(model.display ?? "").trim()
                    readonly property var tone: /^#([0-9a-f]{6}|[0-9a-f]{3})$/i.test(words) ? words : null

                    width: list.width
                    height: picture ? 86 : Math.min(3, text.lineCount) * 17 + 19
                    hoverEnabled: true
                    Accessible.role: Accessible.Button
                    Accessible.name: picture ? i18n("Picture") : words
                    onClicked: popup.use(model.uuid)
                    onPressed: event => card.splash(event.x, event.y)

                    Drop {
                        id: card
                        anchors.fill: parent
                        radius: 12
                        tint: Shared.ink(Kirigami.Theme.textColor, row.containsMouse || row.ListView.isCurrentItem ? 0.16 : 0.07)
                        strength: row.containsMouse || row.ListView.isCurrentItem ? 1 : 0.5
                    }
                    Image {
                        visible: row.picture
                        anchors { fill: parent; margins: 8; rightMargin: 68 }
                        source: row.picture ? row.model.decoration : ""
                        sourceSize.height: 140
                        fillMode: Image.PreserveAspectFit
                        horizontalAlignment: Image.AlignLeft
                        asynchronous: true
                        cache: false
                    }
                    Rectangle { // a copied colour shows itself
                        id: chip
                        visible: row.tone !== null
                        x: 12
                        anchors.verticalCenter: parent.verticalCenter
                        width: 16
                        height: 16
                        radius: 5
                        color: row.tone ?? "transparent"
                        border.width: 1
                        border.color: Shared.ink(Kirigami.Theme.textColor, 0.35)
                    }
                    PC.Label {
                        id: text
                        visible: !row.picture
                        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: chip.visible ? 38 : 12; rightMargin: 68 }
                        text: row.words
                        textFormat: Text.PlainText
                        wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                        maximumLineCount: 3
                        elide: Text.ElideRight
                        lineHeightMode: Text.FixedHeight
                        lineHeight: 17
                        font.pixelSize: 13
                        font.family: /[{};=<>]|^\s*(git|sudo|cd|npm|pnpm) /.test(row.words) ? "monospace" : Kirigami.Theme.defaultFont.family
                    }
                    GlyphButton {
                        anchors { right: parent.right; rightMargin: 35; verticalCenter: parent.verticalCenter }
                        size: 26
                        plain: true
                        glyph: "pin"
                        on: row.pinned
                        onTint: "transparent"
                        text: row.pinned ? i18n("Unpin") : i18n("Pin")
                        opacity: row.pinned || row.containsMouse || hovered || visualFocus ? 1 : 0
                        onClicked: row.model.starred = !row.pinned
                    }
                    GlyphButton {
                        anchors { right: parent.right; rightMargin: 7; verticalCenter: parent.verticalCenter }
                        size: 26
                        plain: true
                        glyph: "close"
                        text: i18n("Remove")
                        opacity: row.containsMouse || hovered ? 1 : 0
                        onClicked: popup.history.remove(row.model.uuid)
                    }
                }
                Empty {
                    anchors.centerIn: parent
                    width: parent.width - 40
                    height: 170
                    visible: list.count === 0
                    glyph: "clipboard"
                    title: find.text ? i18n("Nothing found") : i18n("Nothing copied yet")
                    hint: find.text ? "" : i18n("Text and pictures you copy show up here.")
                }
            }
        }
    }
}
