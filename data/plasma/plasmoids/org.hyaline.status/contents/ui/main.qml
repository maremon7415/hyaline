// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC
import org.kde.plasma.networkmanagement as Nm
import org.kde.plasma.plasmoid
import org.kde.plasma.private.battery as Battery
import org.kde.plasma.private.volume as Audio
import "../../../../../hyaline/kit"

PlasmoidItem {
    id: root

    readonly property var sink: Audio.PreferredDevice.sink
    readonly property int volume: sink ? Math.round(sink.volume * 100 / 65536) : 0
    readonly property string soundGlyph: !sink || sink.muted ? "volume-muted" : volume === 0 ? "volume-0" : volume < 50 ? "volume-1" : "volume-2"
    readonly property string netGlyph: glyphFor(network.connectionIcon)

    // Plasma names its icons "network-wireless-80", "network-wireless-signal-good", "network-wired-activated"...
    function glyphFor(name) {
        if (/wired/.test(name)) {
            return /unavailable|disconnected/.test(name) ? "wifi-off" : "ethernet";
        }
        const n = name.match(/network-(?:wireless|mobile)[a-z-]*-(\d+)/);
        if (n) {
            return "wifi-" + (n[1] >= 75 ? 3 : n[1] >= 45 ? 2 : n[1] >= 15 ? 1 : 0);
        }
        if (/excellent/.test(name)) return "wifi-3";
        if (/good/.test(name)) return "wifi-2";
        if (/ok|weak/.test(name)) return "wifi-1";
        if (/none|acquiring/.test(name)) return "wifi-0";
        return "wifi-off";
    }

    function openIsland() {
        const island = Array.from(Plasmoid.containment?.applets ?? []).find(a => a.pluginName === "org.hyaline.island");
        if (island) {
            island.activated();
        }
    }

    preferredRepresentation: fullRepresentation
    Plasmoid.contextualActions: [CustomizeAction { page: "BarPage.qml" }]

    Nm.ConnectionIcon {
        id: network
    }
    Battery.BatteryControlModel {
        id: battery
    }

    // This widget is always in the bar, so it also carries the bar's shape.
    BarShape {}

    fullRepresentation: MouseArea {
        id: area
        Layout.preferredWidth: row.implicitWidth + 20
        Layout.minimumWidth: row.implicitWidth + 20
        hoverEnabled: true
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: i18n("Volume %1%, battery %2%. Open control center", root.volume, battery.percent)
        onClicked: root.openIsland()
        Keys.onReturnPressed: root.openIsland()
        Keys.onSpacePressed: root.openIsland()
        onWheel: wheel => {
            if (root.sink) {
                // By the size of the step: a touchpad sends many small ones. Never below what is set, if that is over 100 %.
                const now = root.sink.volume;
                root.sink.volume = Math.max(0, Math.min(Math.max(65536, now), now + wheel.angleDelta.y / 120 * 65536 * 0.05));
            }
        }

        component Sign: Kirigami.Icon {
            property string name
            width: 18
            height: 18
            anchors.verticalCenter: parent?.verticalCenter
            source: "hyaline-" + name + "-symbolic"
            isMask: true
            color: Kirigami.Theme.textColor
        }

        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            radius: 7
            color: Kirigami.Theme.textColor
            opacity: area.containsMouse || area.activeFocus ? 0.10 : 0
            Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
        }

        Row {
            id: row
            anchors.centerIn: parent
            height: parent.height
            spacing: 12

            Sign { name: root.netGlyph }
            Sign { name: root.soundGlyph }

            Row {
                visible: battery.hasInternalBatteries
                height: parent.height
                spacing: 6

                PC.Label {
                    anchors.verticalCenter: parent.verticalCenter
                    text: i18nc("battery level", "%1%", battery.percent)
                    font.pixelSize: 12
                    font.features: { "tnum": 1 }
                }
                Item {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 27
                    height: 13

                    Rectangle {
                        width: 24
                        height: 13
                        radius: 4
                        color: "transparent"
                        border.width: 1
                        border.color: Qt.alpha(Kirigami.Theme.textColor, 0.5)
                        Rectangle {
                            x: 2
                            y: 2
                            width: Math.max(3, (parent.width - 4) * battery.percent / 100)
                            height: 9
                            radius: 2.5
                            color: battery.pluggedIn ? Kirigami.Theme.positiveTextColor
                                 : battery.percent <= 15 ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
                        }
                    }
                    Rectangle {
                        x: 25
                        anchors.verticalCenter: parent.verticalCenter
                        width: 2
                        height: 5
                        radius: 1
                        color: Kirigami.Theme.textColor
                        opacity: 0.5
                    }
                    Kirigami.Icon {
                        visible: battery.pluggedIn
                        x: 6
                        anchors.verticalCenter: parent.verticalCenter
                        width: 12
                        height: 12
                        source: "hyaline-bolt-symbolic"
                        isMask: true
                        color: Kirigami.Theme.backgroundColor
                    }
                }
            }
        }
    }
}
