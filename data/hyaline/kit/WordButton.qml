// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.plasma.components as PC

// Capsule with a word in it.
DropButton {
    id: button

    property int size: 28

    implicitHeight: size
    implicitWidth: contentItem.implicitWidth + size
    Accessible.name: text
    contentItem: PC.Label {
        text: button.text
        textFormat: Text.PlainText
        elide: Text.ElideRight
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        font.pixelSize: Math.round(button.size * 0.43)
        font.weight: Font.DemiBold
    }
}
