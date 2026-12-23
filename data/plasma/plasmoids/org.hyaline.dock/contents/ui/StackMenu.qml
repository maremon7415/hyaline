// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import "../../../../../hyaline/kit"

GlassMenu {
    id: menu

    required property var dock
    required property int slot

    popupDirection: Qt.TopEdge
    Component.onCompleted: {
        const host = dock, row = slot;
        items = [
            { text: i18n("Show Files"), glyph: "down", act: () => host.activate(row, 0) },
            { text: i18n("Open Folder"), glyph: "folder", act: () => Qt.openUrlExternally(host.stackFolder) }
        ];
    }
    onClosed: dock.menuGone(menu)
}
