// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC
import "../../../../../hyaline/kit"

// What a list shows when it has nothing: a still bead, one line, one hint.
ColumnLayout {
    id: empty

    property string glyph
    property string title
    property string hint
    property bool shown: false

    opacity: shown ? 1 : 0
    visible: opacity > 0
    spacing: 4
    Behavior on opacity { OpacityAnimator { duration: Kirigami.Units.longDuration } }

    Drop {
        Layout.alignment: Qt.AlignHCenter
        Layout.bottomMargin: 6
        implicitWidth: 56
        implicitHeight: 56
        Glyph { anchors.centerIn: parent; size: 24; name: empty.glyph; opacity: 0.85 }
    }
    PC.Label {
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        text: empty.title
        font.pixelSize: 13
        font.weight: Font.DemiBold
    }
    PC.Label {
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        text: empty.hint
        font.pixelSize: 11
        opacity: 0.6
    }
}
