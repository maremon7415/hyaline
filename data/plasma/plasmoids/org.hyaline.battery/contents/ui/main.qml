// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.plasma.private.battery as Battery
import "../../../../../hyaline/kit"

PlasmoidItem {
    id: root

    // Each entry has name, charge, charging and glyph; the laptop also `time`, until empty or full.
    property var gadgets: []
    readonly property var devices: gadgets.concat((phoneLink.item?.phones ?? []).filter(p => p.near && p.charge >= 0))

    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: (Shared.widgetCards ? PlasmaCore.Types.DefaultBackground : PlasmaCore.Types.ShadowBackground) | PlasmaCore.Types.ConfigurableBackground
    Plasmoid.contextualActions: [CustomizeAction { part: "battery" }]

    function duration(msec) {
        const minutes = Math.round(msec / 60000);
        return minutes < 60 ? i18n("%1 min", minutes) : minutes % 60 ? i18nc("hours, minutes", "%1h %2m", Math.floor(minutes / 60), minutes % 60) : i18nc("hours", "%1h", minutes / 60);
    }

    Loader {
        id: phoneLink
        source: Qt.resolvedUrl("../../../../../hyaline/kit/PhoneLink.qml")
    }
    Battery.BatteryControlModel { id: power }
    Instantiator {
        id: parts
        function collect() {
            root.gadgets = Array.from({ length: count }, (_, i) => objectAt(i)).filter(Boolean);
        }
        model: power
        onObjectAdded: Qt.callLater(collect)
        onObjectRemoved: Qt.callLater(collect)
        delegate: QtObject {
            required property var model
            readonly property bool main: model.IsPowerSupply && model.Type === "Battery"
            readonly property string name: main ? i18n("Laptop") : model.PrettyName || model.Type
            readonly property int charge: model.Percent
            readonly property bool charging: model.ChargeState === Battery.BatteryControlModel.Charging
            readonly property bool full: model.ChargeState === Battery.BatteryControlModel.FullyCharged
            readonly property string time: main && !full && power.smoothedRemainingMsec >= 60000 ? root.duration(power.smoothedRemainingMsec) : ""
            readonly property string glyph: {
                const about = model.Type + " " + model.PrettyName; // Bluetooth headsets often report no type of their own
                return main ? "laptop" : /head|audio|speaker|buds|pods/i.test(about) ? "headphones" : /mouse|touchpad/i.test(about) ? "mouse"
                    : /keyboard/i.test(about) ? "keyboard" : /gam(e|ing)|controller/i.test(about) ? "gamepad" : /phone|tablet|pda/i.test(about) ? "phone" : "battery";
            }
        }
    }

    fullRepresentation: Item {
        id: card

        readonly property var devices: root.devices
        readonly property bool single: devices.length === 1 && width > height * 1.4
        // The number of columns that gives the largest drops.
        readonly property int words: 40
        readonly property int columns: {
            const size = c => Math.min(width / c - 10, height / Math.ceil(devices.length / c) - words);
            let best = 1;
            for (let c = 2; c <= devices.length; ++c) {
                best = size(c) > size(best) ? c : best;
            }
            return single ? 2 : best;
        }
        readonly property int rows: Math.max(1, Math.ceil(devices.length / columns))
        readonly property int drop: Math.max(30, Math.min(116, single ? Math.min(height - 8, width * 0.42) : Math.min(width / columns - 10, height / rows - words)))

        Layout.minimumWidth: 128
        Layout.minimumHeight: 96
        Layout.preferredWidth: 320
        Layout.preferredHeight: 160

        Shade { applet: root }

        function story(device) {
            return device.charge >= 100 ? i18n("Fully charged") : device.charging ? (device.time ? i18n("Full in %1", device.time) : i18n("Charging"))
                : device.time ? i18n("%1 left", device.time) : device.charge <= 20 ? i18n("Low battery") : "";
        }

        component Level: Row {
            id: level
            property var device
            property int size: 15
            spacing: 2
            PC.Label {
                text: i18nc("battery level", "%1%", level.device.charge)
                color: level.device.charge <= 20 && !level.device.charging ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
                font.pixelSize: level.size
                font.weight: Font.Bold
                font.features: { "tnum": 1 }
            }
            Glyph {
                anchors.verticalCenter: parent.verticalCenter
                visible: level.device.charging
                size: level.size * 0.85
                name: "bolt"
                color: Kirigami.Theme.positiveTextColor
            }
        }

        Empty {
            anchors.fill: parent
            visible: card.devices.length === 0
            glyph: "battery"
            title: i18n("No batteries")
            hint: i18n("Mice, headphones and phones appear here once they are connected.")
        }
        GridLayout {
            anchors.centerIn: parent
            width: parent.width
            columns: card.columns
            columnSpacing: card.single ? 18 : 0
            rowSpacing: 8
            uniformCellWidths: !card.single

            Repeater {
                model: card.devices
                ColumnLayout {
                    id: cell
                    required property var modelData
                    readonly property color hue: modelData.charging ? "#34d187" : modelData.charge <= 10 ? "#ff4d4a" : modelData.charge <= 20 ? "#ff9f43" : "#34c97e"

                    Layout.fillWidth: true
                    spacing: 1

                    Orb {
                        Layout.alignment: Qt.AlignHCenter
                        diameter: card.drop
                        value: cell.modelData.charge
                        caption: ""
                        calm: true
                        tint: cell.hue
                        Accessible.name: [i18n("%1: %2%", cell.modelData.name, cell.modelData.charge), card.story(cell.modelData)].filter(Boolean).join(", ")

                        Glyph {
                            anchors.centerIn: parent
                            size: Math.round(card.drop * 0.40)
                            name: cell.modelData.glyph ?? "phone"
                            color: "white"
                        }
                        HoverHandler { id: over }
                        Tip {
                            text: cell.modelData.name
                            shown: over.hovered && !card.single
                        }
                    }
                    Level {
                        Layout.alignment: Qt.AlignHCenter
                        visible: !card.single
                        device: cell.modelData
                    }
                    PC.Label {
                        Layout.fillWidth: true
                        Layout.maximumWidth: card.width / card.columns - 6
                        Layout.alignment: Qt.AlignHCenter
                        horizontalAlignment: Text.AlignHCenter
                        visible: !card.single
                        text: cell.modelData.time || cell.modelData.name
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        font.pixelSize: 11
                        opacity: 0.8
                    }
                }
            }
            // One device: the free half says it in large type.
            Loader {
                Layout.fillWidth: true
                active: card.single
                visible: active
                sourceComponent: Column {
                    id: story
                    readonly property var device: card.devices[0]
                    PC.Label {
                        width: parent.width
                        text: story.device.name
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        font.pixelSize: 14
                        font.weight: Font.DemiBold
                        opacity: 0.9
                    }
                    Level { device: story.device; size: Math.min(44, card.height * 0.27) }
                    PC.Label {
                        width: parent.width
                        text: card.story(story.device)
                        elide: Text.ElideRight
                        font.pixelSize: 13
                        opacity: 0.85
                    }
                }
            }
        }
    }
}
