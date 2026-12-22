// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.plasma.components as PC
import "../../../../../hyaline/kit"

DropButton {
    id: button
    implicitHeight: 32
    implicitWidth: label.implicitWidth + 28
    Accessible.name: text
    contentItem: PC.Label {
        id: label
        text: button.text
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        font.pixelSize: 12
        font.weight: Font.DemiBold
        elide: Text.ElideRight
    }
}
