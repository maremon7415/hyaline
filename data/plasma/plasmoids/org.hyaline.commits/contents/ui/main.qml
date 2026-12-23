// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.kirigami as Kirigami
import QtQuick.Layouts
import org.kde.plasma.components as PC
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import "../../../../../hyaline/kit"

PlasmoidItem {
    id: root

    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: (Shared.widgetCards ? PlasmaCore.Types.DefaultBackground : PlasmaCore.Types.ShadowBackground) | PlasmaCore.Types.ConfigurableBackground
    Plasmoid.contextualActions: [CustomizeAction { part: "commits" }]

    fullRepresentation: Item {
        id: card

        readonly property string mono: Qt.fontFamilies().includes("JetBrains Mono") ? "JetBrains Mono" : "monospace"
        readonly property int weeks: 26
        readonly property real pitch: Math.min(width / weeks, (height - 30) / 7)
        property string day // also counts when midnight passes and no commit was made
        readonly property bool github: Shared.commitSource === "github"
        readonly property var count: {
            const list = {};
            history.lines.forEach(l => list[l[1]] = Number(l[2]));
            return list;
        }
        // One entry a day, Monday first, ending with this week.
        readonly property var days: {
            card.day;
            const today = new Date();
            const list = [];
            const first = new Date(today.getFullYear(), today.getMonth(), today.getDate() - (today.getDay() + 6) % 7 - (weeks - 1) * 7);
            for (let i = 0; i < weeks * 7; ++i) {
                const day = new Date(first.getFullYear(), first.getMonth(), first.getDate() + i);
                if (day > today) {
                    break;
                }
                list.push({ day: day, commits: count[Qt.formatDate(day, "yyyy-MM-dd")] ?? 0 });
            }
            return list;
        }
        readonly property int most: Math.max(1, ...days.map(d => d.commits).sort((a, b) => a - b).slice(0, -3)) // a few wild days must not dim the rest
        readonly property int streak: {
            card.day;
            const day = new Date();
            const on = () => count[Qt.formatDate(day, "yyyy-MM-dd")] > 0;
            let n = on() ? 1 : 0; // today may still be empty
            for (day.setDate(day.getDate() - 1); on(); day.setDate(day.getDate() - 1)) {
                n++;
            }
            return n;
        }
        property var pointed: null

        Layout.minimumWidth: 260
        Layout.minimumHeight: 100
        Layout.preferredWidth: 320
        Layout.preferredHeight: 176

        Shade { applet: root }

        Shell {
            id: history
            mode: card.github ? "github" : "commits"
            args: !card.github ? Shared.folders : Shared.githubName ? [Shared.githubName] : []
            every: 1800000
            wanted: root.visible
            onNewData: card.day = new Date().toDateString()
        }

        PC.Label {
            width: parent.width
            height: 26
            font.family: card.mono
            font.pixelSize: 14
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 10
            verticalAlignment: Text.AlignVCenter
            font.weight: Font.Bold
            textFormat: Text.PlainText
            elide: Text.ElideRight
            text: {
                if (history.failure && history.lines.length === 0) {
                    return history.failure === 3 ? i18n("Type your GitHub name in Customize") : i18n("GitHub does not answer");
                }
                const shown = card.pointed ?? card.days[card.days.length - 1];
                const when = card.pointed ? card.pointed.day.toLocaleDateString(Qt.locale(), "ddd d MMM") : i18n("today");
                return (card.github ? i18np("%2: 1 contribution", "%2: %1 contributions", shown.commits, when) : i18np("%2: 1 commit", "%2: %1 commits", shown.commits, when)) + (card.pointed ? "" : "  ·  " + i18np("1 day streak", "%1 day streak", card.streak));
            }
        }
        Repeater {
            model: card.days
            Rectangle {
                required property int index
                required property var modelData
                readonly property real heat: Math.min(1, modelData.commits / card.most)
                x: Math.floor(index / 7) * card.pitch
                y: 30 + index % 7 * card.pitch
                width: card.pitch - 3
                height: width
                radius: width * 0.3
                color: modelData.commits === 0 ? Shared.ink(Kirigami.Theme.textColor, 0.10) : Qt.hsla(0.41 + 0.17 * (1 - heat), 0.85, 0.42 + 0.26 * heat, 0.45 + 0.55 * heat)
                border.width: 1
                border.color: Shared.ink(Kirigami.Theme.textColor, area.pointedIndex === index ? 0.9 : 0.12 + 0.2 * heat)
            }
        }
        MouseArea {
            id: area
            readonly property int pointedIndex: containsMouse ? Math.floor(mouseX / card.pitch) * 7 + Math.floor(mouseY / card.pitch) : -1
            y: 30
            width: card.pitch * card.weeks
            height: card.pitch * 7
            hoverEnabled: true
            acceptedButtons: Qt.NoButton
            onPointedIndexChanged: card.pointed = card.days[pointedIndex] ?? null
        }
    }
}
