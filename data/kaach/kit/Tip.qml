// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC

// Name label that swells out of the thing it names. Put it inside a control and bind `shown` to its hover.
Loader {
    id: tip

    property string text
    property bool shown: false
    property bool ready: false

    onShownChanged: {
        ready = false;
        if (shown && text.length > 0) {
            wait.restart();
        } else {
            wait.stop();
        }
    }
    active: false // most buttons are never hovered, so build nothing until then

    Timer {
        id: wait
        interval: 220
        onTriggered: tip.active = tip.ready = true
    }

    sourceComponent: T.ToolTip {
        id: bubble

        readonly property bool animated: Kirigami.Units.longDuration > 1

        parent: tip.parent
        visible: tip.ready
        text: tip.text
        x: Math.round((parent.width - width) / 2)
        y: -height - 7
        margins: 6
        timeout: -1
        padding: 0
        leftPadding: 13
        rightPadding: 13
        implicitWidth: Math.min(280, Math.ceil(contentItem.implicitWidth) + 26)
        implicitHeight: 30
        transformOrigin: Item.Bottom

        contentItem: PC.Label {
            text: bubble.text
            textFormat: Text.PlainText
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
            font.pixelSize: 12
            font.weight: Font.DemiBold
        }
        // Popups inside a popup have no blur behind them, so the glass is nearly solid to stay readable.
        background: Drop {
            tint: Qt.alpha(Qt.lighter(Kirigami.Theme.backgroundColor, 1.35), 0.95)
        }
        enter: Transition {
            enabled: bubble.animated
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 110 }
            SpringAnimation { property: "scale"; from: 0.35; to: 1; spring: 5.5; damping: 0.26; epsilon: 0.004 }
        }
        exit: Transition {
            enabled: bubble.animated
            NumberAnimation { property: "opacity"; to: 0; duration: 90 }
            NumberAnimation { property: "scale"; to: 0.6; duration: 90; easing.type: Easing.InQuad }
        }
    }
}
