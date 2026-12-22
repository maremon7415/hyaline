// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.kirigami as Kirigami

// Album art, or a quiet placeholder when the player has none.
Kirigami.ShadowedImage {
    id: cover
    fillMode: Image.PreserveAspectCrop
    sourceSize: Qt.size(192, 192)
    color: Shared.ink(Kirigami.Theme.textColor, 0.10)

    Kirigami.Icon {
        anchors.centerIn: parent
        visible: cover.status !== Image.Ready
        width: Math.min(parent.width, parent.height) * 0.5
        height: width
        source: "hyaline-note-symbolic"
        isMask: true
        color: Kirigami.Theme.textColor
        opacity: 0.7
    }
}
