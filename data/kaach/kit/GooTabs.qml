// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC

// Segmented control whose marker stretches, necks and snaps to the next tab like a drop.
Rectangle {
    id: tabs

    property var labels: []
    property var badges: [] // a number per tab, 0 for none
    property int current: 0
    readonly property real cell: width / Math.max(1, labels.length)

    function go(i) {
        current = Math.max(0, Math.min(labels.length - 1, i));
        cells.itemAt(current).forceActiveFocus(Qt.TabFocusReason);
    }

    implicitHeight: 34
    radius: height / 2
    color: Shared.well(Kirigami.Theme.textColor, 0.26)
    border.width: 1
    border.color: Shared.ink(Kirigami.Theme.textColor, 0.07)
    Accessible.role: Accessible.PageTabList

    ShaderEffect {
        id: goo
        // animated in tab units, so laying out or resizing the bar never moves the marker
        property real head: tabs.current
        property real tail: tabs.current
        readonly property real lead: (head + 0.5) * tabs.cell
        readonly property real trail: (Math.max(0, Math.min(tabs.labels.length - 1, tail)) + 0.5) * tabs.cell
        readonly property real half_: tabs.cell / 2 - 2
        readonly property vector2d size: Qt.vector2d(width, height)
        property color tint: Qt.rgba(1, 1, 1, Kirigami.Theme.textColor.hslLightness > 0.5 ? 0.17 : 0.85)
        anchors.fill: parent
        anchors.margins: 3
        anchors.leftMargin: 0
        anchors.rightMargin: 0
        blending: true
        fragmentShader: Qt.resolvedUrl("goo.frag.qsb")
        Behavior on head { NumberAnimation { duration: Kirigami.Units.longDuration * 1.3; easing.type: Easing.OutCubic } }
        Behavior on tail { NumberAnimation { duration: Kirigami.Units.longDuration * (Shared.water ? 2.6 : 1.3); easing.type: Easing.OutBack; easing.overshoot: 1.3 } }
    }
    Row {
        anchors.fill: parent
        Repeater {
            id: cells
            model: tabs.labels
            PC.AbstractButton {
                id: tab
                required property int index
                required property string modelData
                width: tabs.cell
                height: tabs.height
                text: modelData
                hoverEnabled: true
                Accessible.role: Accessible.PageTab
                Accessible.name: tabs.badges[index] > 0 ? i18n("%1, %2 new", modelData, tabs.badges[index]) : modelData
                Accessible.selected: index === tabs.current
                onClicked: tabs.current = index
                Keys.onLeftPressed: tabs.go(index - 1)
                Keys.onRightPressed: tabs.go(index + 1)
                Keys.onReturnPressed: click()
                background: Rectangle {
                    visible: tab.visualFocus
                    radius: height / 2
                    color: "transparent"
                    border.width: 2
                    border.color: Kirigami.Theme.focusColor
                }
                Rectangle {
                    readonly property int count: tabs.badges[tab.index] ?? 0
                    visible: count > 0
                    x: (tab.width + tabText.contentWidth) / 2 + 6
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(height, badgeText.implicitWidth + 9)
                    height: 16
                    radius: 8
                    color: Kirigami.Theme.highlightColor
                    PC.Label {
                        id: badgeText
                        anchors.centerIn: parent
                        text: parent.count > 99 ? "99+" : parent.count
                        color: Shared.over(Kirigami.Theme.highlightColor)
                        font.pixelSize: 10
                        font.weight: Font.Bold
                    }
                }
                contentItem: PC.Label {
                    id: tabText
                    text: tab.text
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    opacity: tab.index === tabs.current ? 1 : (tab.hovered ? 0.95 : 0.8)
                    Behavior on opacity { NumberAnimation { duration: Kirigami.Units.longDuration } }
                }
            }
        }
    }
}
