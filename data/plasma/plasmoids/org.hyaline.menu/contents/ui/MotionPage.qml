// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import "../../../../../hyaline/kit"

ColumnLayout {
    id: page

    property var look
    readonly property var now: look?.now ?? {}
    readonly property var speeds: [0, 0.5, 1, 1.75]
    // System Settings has a slider for this, so the value may lie between two of ours.
    readonly property real speed: speeds.reduce((a, b) => Math.abs(b - (now.speed ?? 1)) < Math.abs(a - (now.speed ?? 1)) ? b : a)

    spacing: 16

    Group {
        title: i18n("Animations")
        Line {
            title: i18n("Speed")
            hint: i18n("For the whole desktop and its apps")
            Choice {
                Layout.preferredWidth: 330
                labels: [i18n("None"), i18n("Fast"), i18n("Normal"), i18n("Slow")]
                values: page.speeds
                value: page.speed
                onPicked: v => page.look.set({ speed: v })
            }
        }
        Line {
            title: i18n("Windows open")
            hint: i18n("Open one to see it")
            enabled: page.speed > 0
            Choice {
                Layout.preferredWidth: 330
                labels: [i18n("Springy"), i18n("Soft"), i18n("At once")]
                values: ["spring", "soft", "none"]
                value: page.now.opening ?? "spring"
                onPicked: v => page.look.set({ opening: v })
            }
        }
    }
    Group {
        title: i18n("Water")
        SwitchLine {
            title: i18n("Water effects")
            hint: i18n("Ripples and wobble when you press something")
            enabled: page.speed > 0
            on: Shared.water
            onFlipped: on => Shared.water = on
        }
    }
}
