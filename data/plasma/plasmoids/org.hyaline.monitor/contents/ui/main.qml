// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.ksysguard.sensors as Sensors
import org.kde.plasma.components as PC
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import "../../../../../hyaline/kit"

PlasmoidItem {
    id: root

    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: (Shared.widgetCards ? PlasmaCore.Types.DefaultBackground : PlasmaCore.Types.ShadowBackground) | PlasmaCore.Types.ConfigurableBackground
    Plasmoid.contextualActions: [CustomizeAction { part: "monitor" }]

    fullRepresentation: ColumnLayout {
        id: card

        component Gauge: Orb {
            property color hue
            required property var source
            value: source.percent
            caption: source.figure
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            diameter: Math.max(36, Math.min((card.width - 24) / 3, card.height - (heat.visible ? heat.height + card.spacing : 0) - 22))
            tint: value >= 90 ? "#ff6961" : hue
            calm: true
            edge: live.edge
        }

        Layout.minimumWidth: 160
        Layout.minimumHeight: 84
        Layout.preferredWidth: 300
        Layout.preferredHeight: 130

        Shade { applet: root }
        spacing: 8

        Sensors.Sensor { // no other part of Hyaline shows this one
            id: gpuHeat
            readonly property real number: Number(value) || 0
            sensorId: "gpu/gpu0/temperature"
            updateRateLimit: number > 0 ? 3000 : 0
        }

        // The numbers are drawn outside the widget, so a new reading does not redraw its shadow.
        Item {
            id: place
            Layout.fillWidth: true
            Layout.fillHeight: true
        }
        Live {
            id: live
            applet: root
            RowLayout {
                x: place.x
                y: place.y
                width: place.width
                height: place.height
                spacing: 12
                Gauge { label: i18n("CPU"); source: Stats.cpu; hue: "#4aa8ff" }
                Gauge { label: i18n("Memory"); source: Stats.ram; hue: "#a685ff" }
                Gauge { label: i18n("Disk"); source: Stats.disk; hue: "#3ecfa0" }
            }
        }
        PC.Label {
            id: heat
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            visible: Shared.monitorHeat && text.length > 0
            // Machines without a sensor simply lose that half.
            text: [Stats.heat.number ? i18n("CPU %1°", Math.round(Stats.heat.number)) : "", gpuHeat.number ? i18n("Graphics %1°", Math.round(gpuHeat.number)) : ""].filter(Boolean).join("   ·   ")
            color: Math.max(Stats.heat.number, gpuHeat.number) >= 90 ? Kirigami.Theme.neutralTextColor : Kirigami.Theme.textColor
            font.pixelSize: 11
            font.features: { "tnum": 1 }
            elide: Text.ElideRight
            opacity: 0.8
        }
    }
}
