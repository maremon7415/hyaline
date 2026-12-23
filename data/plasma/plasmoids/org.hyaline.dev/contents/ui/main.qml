// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import "../../../../../hyaline/kit"

PlasmoidItem {
    id: root

    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: (Shared.widgetCards ? PlasmaCore.Types.DefaultBackground : PlasmaCore.Types.ShadowBackground) | PlasmaCore.Types.ConfigurableBackground
    Plasmoid.contextualActions: [CustomizeAction { part: "dev" }]

    fullRepresentation: ColumnLayout {
        id: card

        readonly property string mono: Qt.fontFamilies().includes("JetBrains Mono") ? "JetBrains Mono" : "monospace"
        readonly property var repos: facts.lines.filter(l => l[0] === "repo")
        readonly property var ports: facts.lines.filter(l => l[0] === "port").slice(0, 6)
        readonly property var boxes: facts.lines.filter(l => l[0] === "box").slice(0, 4)
        readonly property color good: Kirigami.Theme.positiveTextColor
        readonly property color busy: Kirigami.Theme.neutralTextColor
        readonly property color cool: Kirigami.ColorUtils.linearInterpolation(Kirigami.Theme.linkColor, Kirigami.Theme.textColor, 0.3) // readable straight on the wallpaper

        function ago(seconds) {
            const minutes = Math.max(0, (now / 1000 - seconds) / 60);
            return minutes < 1 ? i18n("now") : minutes < 60 ? i18n("%1m", Math.floor(minutes)) : minutes < 1440 ? i18n("%1h", Math.floor(minutes / 60)) : i18n("%1d", Math.floor(minutes / 1440));
        }

        Layout.minimumWidth: 300
        Layout.minimumHeight: 160
        Layout.preferredWidth: 320
        Layout.preferredHeight: 304

        Shade { applet: root }
        Covered { id: covered }
        HoverHandler { onHoveredChanged: if (hovered) facts.refresh() }
        property double now: Date.now()
        spacing: 1

        Shell {
            id: facts
            mode: "now"
            args: Shared.folders
            every: 120000 // "git status" is the dear part; pointing at the widget asks at once
            wanted: root.visible && !covered.yes
            onNewData: card.now = Date.now()
        }

        component Mono: PC.Label {
            font.family: card.mono
            font.pixelSize: 14
            textFormat: Text.PlainText
            elide: Text.ElideRight
        }
        component Prompt: RowLayout {
            property string command
            Layout.topMargin: 12
            Layout.bottomMargin: 3
            spacing: 8
            Mono { text: "❯"; color: card.good; font.weight: Font.Bold }
            Mono { text: parent.command; font.weight: Font.Bold }
        }
        component Line: PC.AbstractButton {
            id: line
            property color dot: card.good
            property string name
            property string middle
            property string end
            property color endColor: Kirigami.Theme.textColor
            property bool ends: true // has a third column

            Layout.fillWidth: true
            implicitHeight: 25
            hoverEnabled: true
            Accessible.name: [name, middle, end].join(", ")
            Keys.onReturnPressed: clicked()
            background: Rectangle {
                x: -8
                width: parent.width + 16
                radius: 8
                color: Kirigami.Theme.textColor
                opacity: line.hovered || line.visualFocus ? 0.12 : 0
                Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
            }
            contentItem: RowLayout {
                spacing: 10
                Rectangle {
                    implicitWidth: 7
                    implicitHeight: 7
                    radius: 3.5
                    color: line.dot
                }
                Mono { Layout.fillWidth: true; Layout.preferredWidth: 5; text: line.name }
                Mono { Layout.fillWidth: true; Layout.preferredWidth: 4; text: line.middle; color: card.cool }
                Mono { visible: line.ends; Layout.preferredWidth: 118; horizontalAlignment: Text.AlignRight; text: line.end; color: line.endColor }
            }
        }

        Prompt { command: "git status"; Layout.topMargin: 0 }
        Repeater {
            model: card.repos
            Line {
                required property var modelData // repo, folder, branch, changed, ahead, time
                readonly property int changed: Number(modelData[3])
                readonly property int ahead: Number(modelData[4])
                name: modelData[1].split("/").pop()
                middle: modelData[2]
                dot: changed > 0 ? card.busy : card.good
                end: [changed > 0 ? "±" + changed : "✓", ahead > 0 ? "↑" + ahead : "", card.ago(modelData[5])].filter(Boolean).join(" ")
                endColor: dot
                onClicked: Qt.openUrlExternally("file://" + encodeURI(modelData[1]))
            }
        }
        Mono {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            visible: facts.loaded && card.repos.length === 0
            text: i18n("No repositories in %1", Shared.folders.join(", ") || "~/projects, ~/code, ~/src…")
            opacity: 0.7
        }

        Prompt { command: "ss -ltn"; visible: card.ports.length > 0 }
        Repeater {
            model: card.ports
            Line {
                required property var modelData // port, number, program, folder
                name: ":" + modelData[1]
                middle: modelData[2]
                end: modelData[3]
                dot: card.cool
                onClicked: Qt.openUrlExternally("http://localhost:" + modelData[1])
            }
        }

        Prompt { command: "docker ps"; visible: card.boxes.length > 0 }
        Repeater {
            model: card.boxes
            Line {
                required property var modelData // box, name, status
                name: modelData[1]
                middle: modelData[2]
                ends: false
                dot: modelData[2].includes("unhealthy") ? Kirigami.Theme.negativeTextColor : card.good
            }
        }
        Item { Layout.fillHeight: true }
    }
}
