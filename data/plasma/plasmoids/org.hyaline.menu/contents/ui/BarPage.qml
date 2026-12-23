// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import "../../../../../hyaline/kit"

ColumnLayout {
    property var look

    spacing: 16

    Group {
        title: i18n("Shape")
        Line {
            title: i18n("Bar")
            hint: ({ auto: i18n("Joins the edge for maximized windows"), touch: i18n("Joins the edge when touched"),
                float: i18n("Always a floating pill"), attached: i18n("Always along the whole edge") })[mode.value] ?? ""
            Choice {
                id: mode
                Layout.preferredWidth: 380
                labels: [i18n("Adapts"), i18n("On touch"), i18n("Floating"), i18n("Full width")]
                values: ["auto", "touch", "float", "attached"]
                value: Shared.barMode
                onPicked: v => Shared.barMode = v
            }
        }
        SliderLine {
            title: i18n("Width when floating")
            enabled: Shared.barMode !== "attached"
            glyph: "topbar"
            from: Math.max(35, Math.ceil(70000 / Screen.width)); to: 100; step: 1 // the bar needs 700 pixels, see BarShape
            amount: Math.max(from, Shared.barWidth)
            reading: Math.round(amount) + "%"
            onChosen: v => Shared.barWidth = Math.round(v)
        }
    }
    Group {
        title: i18n("Clock in the middle")
        SwitchLine { title: i18n("Date"); on: Shared.pillDate; onFlipped: on => Shared.pillDate = on }
        SwitchLine { title: i18n("Seconds"); on: Shared.pillSeconds; onFlipped: on => Shared.pillSeconds = on }
        SwitchLine {
            title: i18n("Playing media")
            hint: i18n("Cover and title while music or a video plays")
            on: Shared.pillMedia
            onFlipped: on => Shared.pillMedia = on
        }
        SwitchLine {
            title: i18n("Volume and brightness")
            hint: i18n("In the island, instead of Plasma's popup")
            on: Shared.pillLevels
            onFlipped: on => Shared.pillLevels = on
        }
        Line {
            title: i18n("Time format")
            Choice {
                Layout.preferredWidth: 300
                labels: [i18n("Automatic"), i18n("12-hour"), i18n("24-hour")]
                values: ["", "12", "24"]
                value: Shared.clockFormat
                onPicked: v => Shared.clockFormat = v
            }
        }
    }
    Group {
        title: i18n("Notifications")
        SwitchLine {
            title: i18n("Show in the island")
            hint: i18n("They drip out of the clock at the top")
            on: Shared.islandNotifications
            onFlipped: on => Shared.islandNotifications = on
        }
        SliderLine {
            title: i18n("Stay on screen")
            enabled: Shared.islandNotifications
            glyph: "bell"
            from: 2; to: 20; step: 1
            amount: Shared.notificationSeconds
            reading: i18np("%1 second", "%1 seconds", Math.round(amount))
            onChosen: v => Shared.notificationSeconds = Math.round(v)
        }
        SwitchLine {
            title: i18n("Quiet while focusing")
            hint: i18n("The focus timer holds notifications back until it ends")
            on: Shared.focusQuiet
            onFlipped: on => Shared.focusQuiet = on
        }
    }
}
