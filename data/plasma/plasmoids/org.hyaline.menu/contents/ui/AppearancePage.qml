// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami
import "../../../../../hyaline/kit"

ColumnLayout {
    id: page

    property var look
    readonly property var now: look?.now ?? {}
    readonly property color accent: Kirigami.Theme.highlightColor // Plasma may change it while this page is open
    onAccentChanged: if (now.wallpaper) look.load()

    spacing: 16

    Group {
        Line {
            title: i18n("Look")
            hint: page.now.mode === "auto" ? i18n("Light by day, dark by night") : ""
            Choice {
                Layout.preferredWidth: 300
                labels: [i18n("Dark"), i18n("Light"), i18n("Auto")]
                values: ["dark", "light", "auto"]
                value: page.now.mode
                onPicked: v => page.look.set({ mode: v })
            }
        }
    }
    Group {
        title: i18n("Glass")
        RowLayout {
            Layout.margins: 6
            spacing: 4
            uniformCellSizes: true
            Mini { text: i18n("Clear"); tint: 0.14; on: page.now.look === "HyalineClear"; onClicked: page.look.set({ look: "HyalineClear" }) }
            Mini { text: i18n("Balanced"); tint: 0.48; on: page.now.look === "Hyaline"; onClicked: page.look.set({ look: "Hyaline" }) }
            Mini { text: i18n("Tinted"); tint: 0.90; on: page.now.look === "HyalineTinted"; onClicked: page.look.set({ look: "HyalineTinted" }) }
        }
        SliderLine {
            title: i18n("Blur")
            hint: i18n("How soft things behind the glass look")
            glyph: "drop"
            from: 1; to: 15; step: 1
            amount: page.now.blur ?? 6
            reading: Math.round(amount)
            onChosen: v => page.look.set({ blur: Math.round(v) })
        }
        SliderLine {
            title: i18n("Edge bending")
            hint: i18n("Light bends at the rim, like thick glass")
            glyph: "prism"
            from: 0; to: 30; step: 1
            amount: page.now.refraction ?? 14
            reading: amount > 0 ? Math.round(amount) : i18n("Off")
            onChosen: v => page.look.set({ refraction: Math.round(v) })
        }
        SliderLine {
            title: i18n("Colour behind glass")
            hint: i18n("From grey to vivid")
            glyph: "palette"
            from: 0; to: 2; step: 0.04
            amount: page.now.saturation ?? 1.12
            reading: Math.round(amount * 100) + "%"
            onChosen: v => page.look.set({ saturation: v.toFixed(2) })
        }
    }

    Group {
        title: i18n("Accent colour")
        SwitchLine {
            title: i18n("From the wallpaper")
            hint: i18n("Changes with the picture on your main screen")
            on: page.now.wallpaper === true
            onFlipped: on => page.look.set({ wallpaper: on })
        }
        Line {
            title: i18n("Colour")
            Repeater {
                model: [
                    { name: i18n("Blue"), fill: "#4f9dff" }, { name: i18n("Violet"), fill: "#9d7bff" }, { name: i18n("Pink"), fill: "#ff6bb0" },
                    { name: i18n("Red"), fill: "#ff635c" }, { name: i18n("Orange"), fill: "#ff9340" }, { name: i18n("Yellow"), fill: "#f2bd3a" },
                    { name: i18n("Green"), fill: "#3dce6d" }, { name: i18n("Teal"), fill: "#2fc4bd" }, { name: i18n("Graphite"), fill: "#8f99ad" }
                ]
                Swatch {
                    required property var modelData
                    text: modelData.name
                    fill: modelData.fill
                    on: !page.now.wallpaper && page.now.accent === modelData.fill
                    onClicked: page.look.set({ wallpaper: false, accent: modelData.fill })
                }
            }
        }
        Line {
            title: i18n("Any other colour")
            hint: i18n("For buttons, switches and selections")
            T.Slider {
                id: hue

                readonly property color colour: Qt.hsva(value, 0.66, 1, 1)
                Layout.preferredWidth: 300
                implicitHeight: 30
                to: 0.999
                stepSize: 0.01
                hoverEnabled: true
                Accessible.name: i18n("Any other colour")
                // Every app repaints for a new accent, so it is set when the hand rests.
                onMoved: rest.restart()
                Timer {
                    id: rest
                    interval: 350
                    onTriggered: page.look.set({ wallpaper: false, accent: hue.colour.toString() })
                }
                Binding on value {
                    when: !hue.pressed && !rest.running
                    value: Math.max(0, Qt.color(page.now.accent ?? "#4f9dff").hsvHue)
                }

                background: Rectangle {
                    y: 8
                    width: hue.width
                    height: 14
                    radius: 7
                    border.width: hue.visualFocus ? 2 : 0
                    border.color: Kirigami.Theme.focusColor
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: Qt.hsva(0, 0.66, 1, 1) }
                        GradientStop { position: 0.167; color: Qt.hsva(0.167, 0.66, 1, 1) }
                        GradientStop { position: 0.333; color: Qt.hsva(0.333, 0.66, 1, 1) }
                        GradientStop { position: 0.5; color: Qt.hsva(0.5, 0.66, 1, 1) }
                        GradientStop { position: 0.667; color: Qt.hsva(0.667, 0.66, 1, 1) }
                        GradientStop { position: 0.833; color: Qt.hsva(0.833, 0.66, 1, 1) }
                        GradientStop { position: 1; color: Qt.hsva(0.999, 0.66, 1, 1) }
                    }
                }
                handle: Drop {
                    x: hue.visualPosition * (hue.width - width)
                    width: 30
                    height: 30
                    tint: hue.colour
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 3
                        radius: width / 2
                        color: "transparent"
                        border.width: 3
                        border.color: Kirigami.Theme.textColor
                    }
                }
            }
        }
    }
}
