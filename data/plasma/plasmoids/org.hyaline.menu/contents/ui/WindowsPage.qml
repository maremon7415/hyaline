// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import "../../../../../hyaline/kit"

ColumnLayout {
    id: page

    property var look
    readonly property var now: look?.now ?? {}
    readonly property bool atLeft: (now.left ?? "").includes("X")
    readonly property bool outside: atLeft ? now.left.startsWith("X") : (now.right ?? "X").endsWith("X") // close is nearest the corner

    function buttons(left, corner) {
        const order = left === corner ? "XIA" : "IAX";
        look.set({ left: left ? order : "", right: left ? "" : order });
    }

    spacing: 16

    Group {
        title: i18n("Window buttons")
        RowLayout {
            Layout.margins: 6
            spacing: 4
            uniformCellSizes: true
            Mini { text: i18n("Left"); leftDots: page.outside ? "XIA" : "IAX"; on: page.atLeft; onClicked: page.buttons(true, page.outside) }
            Mini { text: i18n("Right"); rightDots: page.outside ? "IAX" : "XIA"; on: !page.atLeft; onClicked: page.buttons(false, page.outside) }
        }
        Line {
            title: i18n("Close button")
            Choice {
                Layout.preferredWidth: 320
                labels: [i18n("In the corner"), i18n("Towards the middle")]
                values: [true, false]
                value: page.outside
                onPicked: v => page.buttons(page.atLeft, v)
            }
        }
    }
    Group {
        title: i18n("Corners")
        RowLayout {
            Layout.margins: 6
            spacing: 4
            uniformCellSizes: true
            Repeater {
                model: [{ name: i18n("Crisp"), radius: 4 }, { name: i18n("Soft"), radius: 10 }, { name: i18n("Round"), radius: 18 }]
                Mini {
                    required property var modelData
                    text: modelData.name
                    corner: modelData.radius
                    leftDots: page.now.left ?? ""
                    rightDots: page.now.right ?? ""
                    on: page.now.radius === modelData.radius
                    onClicked: page.look.set({ radius: modelData.radius })
                }
            }
        }
    }
    Group {
        title: i18n("Corners of the screen")
        Repeater {
            model: [
                { corner: "topleft", name: i18n("Top left") }, { corner: "topright", name: i18n("Top right") },
                { corner: "bottomleft", name: i18n("Bottom left") }, { corner: "bottomright", name: i18n("Bottom right") }
            ]
            Line {
                id: line
                required property var modelData
                required property int index
                title: modelData.name
                hint: index === 0 ? i18n("When the pointer is pushed into it") : ""
                Choice {
                    Layout.preferredWidth: 400
                    // "Other" is something only System Settings offers; it goes away with another choice.
                    labels: [i18n("Nothing"), i18n("Overview"), i18n("Windows"), i18n("Desktop"), i18n("Lock")].concat(value === "other" ? [i18n("Other")] : [])
                    values: ["none", "overview", "windows", "desktop", "lock"].concat(value === "other" ? ["other"] : [])
                    value: page.now[line.modelData.corner] ?? "none"
                    onPicked: v => page.look.set({ [line.modelData.corner]: v })
                }
            }
        }
    }
    Group {
        title: i18n("Pointer")
        Line {
            title: i18n("Size")
            Choice {
                Layout.preferredWidth: 320
                labels: [i18n("Normal"), i18n("Large"), i18n("Extra large")]
                values: [24, 32, 48]
                value: page.now.pointer ?? 24
                onPicked: v => page.look.set({ pointer: v })
            }
        }
    }
}
