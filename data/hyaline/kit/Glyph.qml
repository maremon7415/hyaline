// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.kirigami as Kirigami

Kirigami.Icon {
    property string name
    property int size: 18
    implicitWidth: size
    implicitHeight: size
    source: "hyaline-" + name + "-symbolic"
    isMask: true
    color: Kirigami.Theme.textColor
}
