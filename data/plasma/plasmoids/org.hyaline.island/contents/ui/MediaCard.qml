// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC
import "../../../../../hyaline/kit"

Card {
    id: card

    required property var island
    property bool active: false
    readonly property bool tall: height > 215 // room for the art as a banner
    readonly property var player: island.player
    readonly property real progress: player && player.length > 0 ? Math.min(1, player.position / player.length) : 0

    // Players only report position when asked.
    Timer {
        interval: 1000
        repeat: true
        triggeredOnStart: true
        running: card.active && card.island.playing
        onTriggered: card.player.updatePosition()
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 8

        GridLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            columns: card.tall ? 1 : 2
            columnSpacing: 11
            rowSpacing: 9
            Cover {
                Layout.fillWidth: card.tall
                Layout.fillHeight: card.tall
                Layout.alignment: Qt.AlignTop
                implicitWidth: 58
                implicitHeight: 58
                radius: 11
                source: card.player?.artUrl ?? ""
            }
            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignTop
                spacing: 1
                PC.Label {
                    Layout.fillWidth: true
                    text: card.player?.track || i18n("Nothing playing")
                    textFormat: Text.PlainText
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                    maximumLineCount: card.tall ? 1 : 2
                    wrapMode: Text.Wrap
                }
                PC.Label {
                    Layout.fillWidth: true
                    text: card.player ? (card.player.artist || card.player.identity) : i18n("Play something to control it here")
                    textFormat: Text.PlainText
                    font.pixelSize: 12
                    opacity: 0.65
                    elide: Text.ElideRight
                    maximumLineCount: card.tall ? 1 : 2
                    wrapMode: Text.Wrap
                }
            }
        }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 4
            radius: 2
            visible: (card.player?.length ?? 0) > 0
            color: Shared.ink(Kirigami.Theme.textColor, 0.14)
            Rectangle {
                width: parent.width * card.progress
                height: 4
                radius: 2
                color: Kirigami.Theme.textColor
            }
        }
        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 14
            GlyphButton { plain: true; size: 32; glyph: "previous"; text: i18n("Previous track"); enabled: card.player?.canGoPrevious ?? false; onClicked: card.player.Previous() }
            GlyphButton {
                size: 38
                glyph: card.island.playing ? "pause" : "play"
                text: card.island.playing ? i18n("Pause") : i18n("Play")
                enabled: (card.player?.canPlay || card.player?.canPause) ?? false
                onClicked: card.player.PlayPause()
            }
            GlyphButton { plain: true; size: 32; glyph: "next"; text: i18n("Next track"); enabled: card.player?.canGoNext ?? false; onClicked: card.player.Next() }
        }
    }
}
