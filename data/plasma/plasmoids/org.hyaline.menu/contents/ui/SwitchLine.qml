// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import "../../../../../hyaline/kit"

Line {
    id: line

    property bool on
    signal flipped(bool on)

    Toggle {
        id: toggle
        name: line.title
        // a click breaks a plain binding, this one comes back with every change
        onFlipped: on => line.flipped(on)
        Component.onCompleted: checked = Qt.binding(() => line.on)
    }
    onOnChanged: toggle.checked = on
}
