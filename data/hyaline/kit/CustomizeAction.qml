// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.plasma.core as PlasmaCore

// For the right-click menu of a widget: opens "Customize Hyaline" at the page with its settings.
PlasmaCore.Action {
    property string page: "WidgetsPage.qml"
    property string part // the kind of widget

    text: i18n("Customize Hyaline…")
    icon.name: "hyaline-customize"
    visible: Shared.customizer !== null
    onTriggered: Shared.customizer.customize(page, part)
}
