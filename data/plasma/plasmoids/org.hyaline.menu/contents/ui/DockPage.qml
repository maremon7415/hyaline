// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PC
import "../../../../../hyaline/kit"

ColumnLayout {
    id: page

    property var look
    readonly property var panel: Shared.dockPanel

    // This window may stand where the dock is, and changes nobody can see are no preview.
    Binding {
        target: Shared
        property: "dockWanted"
        value: page.panel?.visibilityMode === 2 && page.Window.window?.visible === true
    }
    Component.onDestruction: Shared.dockWanted = false

    spacing: 16

    PC.Label {
        Layout.fillWidth: true
        Layout.leftMargin: 14
        visible: !page.panel
        text: i18n("The Hyaline dock is not on this desktop, so there is nothing to change here.")
        wrapMode: Text.Wrap
        opacity: 0.8
    }
    Group {
        title: i18n("Size")
        enabled: Boolean(page.panel)
        SliderLine {
            title: i18n("Icon size")
            hint: i18n("Shrinks by itself when the row gets full")
            glyph: "dock"
            from: 48; to: 104; step: 2
            amount: page.panel?.thickness ?? 74
            reading: i18nc("pixels", "%1 px", Math.round(amount * 0.75))
            onChosen: v => page.panel.thickness = Math.round(v)
        }
        SliderLine {
            title: i18n("Magnification")
            hint: i18n("How far icons swell under the pointer")
            glyph: "search"
            from: 1; to: 2; step: 0.05
            amount: Shared.dockZoom
            reading: amount > 1.01 ? "+" + Math.round((amount - 1) * 100) + "%" : i18n("Off")
            onChosen: v => Shared.dockZoom = v
        }
    }
    Group {
        title: i18n("Behaviour")
        enabled: Boolean(page.panel)
        Line {
            title: i18n("Hide the dock")
            hint: ({ 0: i18n("Windows end above it"), 1: i18n("Touch the bottom edge to see it"), 2: i18n("It makes room for windows") })[choice.value] ?? ""
            Choice {
                id: choice
                Layout.preferredWidth: 340
                labels: [i18n("Never"), i18n("From windows"), i18n("Always")]
                values: [0, 2, 1]
                value: page.panel?.visibilityMode ?? 0
                onPicked: v => page.panel.visibilityMode = v
            }
        }
    }
    Group {
        title: i18n("Show")
        enabled: Boolean(page.panel)
        SwitchLine {
            title: i18n("Apps button")
            hint: i18n("The Meta key opens the app launcher either way")
            on: Shared.dockApps
            onFlipped: on => Shared.dockApps = on
        }
        SwitchLine {
            title: i18n("Downloads")
            hint: i18n("The newest files in one click, to open or drag out")
            on: Shared.dockStack
            onFlipped: on => Shared.dockStack = on
        }
        SwitchLine { title: i18n("Trash"); on: Shared.dockTrash; onFlipped: on => Shared.dockTrash = on }
        SwitchLine { title: i18n("Names above icons"); on: Shared.dockNames; onFlipped: on => Shared.dockNames = on }
        SwitchLine {
            title: i18n("Unread notifications")
            hint: i18n("A number on the icon, until you open the app")
            on: Shared.dockBadges
            onFlipped: on => Shared.dockBadges = on
        }
        SwitchLine {
            title: i18n("Progress")
            hint: i18n("A bar on the icon while the app copies or downloads")
            on: Shared.dockProgress
            onFlipped: on => Shared.dockProgress = on
        }
        SwitchLine {
            title: i18n("Window previews")
            hint: i18n("Live pictures when the pointer rests on an open app")
            on: Shared.dockPreviews
            onFlipped: on => Shared.dockPreviews = on
        }
    }
    Group {
        title: i18n("App launcher")
        SwitchLine {
            title: i18n("Web search")
            hint: i18n("The last result opens DuckDuckGo. Nothing is sent before you choose it")
            on: Shared.webSearch
            onFlipped: on => Shared.webSearch = on
        }
    }
}
