// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import "../../../../../hyaline/kit"

PlasmoidItem {
    id: root

    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: (Shared.widgetCards ? PlasmaCore.Types.DefaultBackground : PlasmaCore.Types.ShadowBackground) | PlasmaCore.Types.ConfigurableBackground
    Plasmoid.contextualActions: [CustomizeAction { part: "weather" }]

    fullRepresentation: WeatherFace {
        Layout.minimumWidth: 190
        Layout.minimumHeight: 172
        Layout.preferredWidth: 300
        Layout.preferredHeight: 290
        clip: true

        Shade { applet: root }
    }
}
