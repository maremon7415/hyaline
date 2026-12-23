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
        title: i18n("Glass")
        enabled: Boolean(page.panel)
        RowLayout {
            Layout.margins: 6
            spacing: 4
            uniformCellSizes: true
            Repeater {
                model: [{ name: i18n("Icons only"), fill: -1 }, { name: i18n("Clear"), fill: 0.08 }, { name: i18n("Frosted"), fill: 0.34 }, { name: i18n("Solid"), fill: 1 }]
                Mini {
                    required property var modelData
                    text: modelData.name
                    dock: true
                    tint: modelData.fill
                    on: Shared.dockFill < 0 || Shared.dockFill >= 1 ? modelData.fill === Shared.dockFill
                        : modelData.fill === 0.08 ? Shared.dockFill < 0.2 : modelData.fill === 0.34 && Shared.dockFill >= 0.2
                    onClicked: Shared.dockFill = modelData.fill
                }
            }
        }
        SliderLine {
            title: i18n("Density")
            hint: i18n("From clear to frosted")
            enabled: Shared.dockFill >= 0 && Shared.dockFill < 1
            glyph: "drop"
            from: 0; to: 0.7; step: 0.02
            amount: Math.max(0, Math.min(0.7, Shared.dockFill))
            reading: enabled ? Math.round(amount * 100) + "%" : ""
            onChosen: v => Shared.dockFill = v
        }
    }
    Group {
        title: i18n("Size")
        enabled: Boolean(page.panel)
        SliderLine {
            title: i18n("Icon size")
            hint: i18n("Shrinks by itself when the row gets full")
            glyph: "dock"
            from: 40; to: 104; step: 2
            amount: page.panel?.thickness ?? 52
            reading: i18nc("pixels", "%1 px", Math.round(amount * 0.75))
            onChosen: v => page.panel.thickness = Math.round(v)
        }
        SliderLine {
            title: i18n("Space between icons")
            glyph: "topbar"
            from: 0.1; to: 0.5; step: 0.02
            amount: Shared.dockGap
            reading: Math.round(amount * 100) + "%"
            onChosen: v => Shared.dockGap = v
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
        Line {
            title: i18n("Click on the app in front")
            Choice {
                Layout.preferredWidth: 340
                labels: [i18n("Minimizes"), i18n("Next window"), i18n("Nothing")]
                values: ["minimize", "next", "none"]
                value: Shared.dockClick
                onPicked: v => Shared.dockClick = v
            }
        }
        Line {
            title: i18n("Open apps from")
            Choice {
                Layout.preferredWidth: 340
                labels: [i18n("Everywhere"), i18n("This desktop"), i18n("This screen")]
                values: ["all", "desktop", "screen"]
                value: Shared.dockFrom
                onPicked: v => Shared.dockFrom = v
            }
        }
        Line {
            title: i18n("Mark under open apps")
            Choice {
                Layout.preferredWidth: 340
                labels: [i18n("Dot"), i18n("Line"), i18n("None")]
                values: ["dot", "line", "none"]
                value: Shared.dockMark
                onPicked: v => Shared.dockMark = v
            }
        }
        SwitchLine {
            title: i18n("Bounce")
            hint: i18n("When an app starts or wants your attention")
            on: Shared.dockBounce
            onFlipped: on => Shared.dockBounce = on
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
            hint: i18n("The last result opens DuckDuckGo. Nothing is sent while you type")
            on: Shared.webSearch
            onFlipped: on => Shared.webSearch = on
        }
    }
}
