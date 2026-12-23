// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5Support
import org.kde.plasma.plasmoid
import org.kde.plasma.private.mpris as Mpris
import "../../../../../hyaline/kit"

PlasmoidItem {
    id: root

    readonly property var player: mpris.currentPlayer
    readonly property bool playing: player?.playbackStatus === Mpris.PlaybackStatus.Playing
    readonly property bool loaded: Boolean(player && (player.track || playing)) // browsers keep an empty player around
    readonly property string art: player?.artUrl ?? ""

    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: (Shared.widgetCards ? PlasmaCore.Types.DefaultBackground : PlasmaCore.Types.ShadowBackground) | PlasmaCore.Types.ConfigurableBackground
    Plasmoid.contextualActions: [CustomizeAction { part: "media" }]

    // Remembered for the empty state. It ends up in a command line, so only plain names are kept.
    onLoadedChanged: {
        if (loaded && /^[\w.-]+$/.test(player.desktopEntry)) {
            Plasmoid.configuration.player = player.desktopEntry;
            Plasmoid.configuration.playerName = player.identity;
        }
    }

    Mpris.Mpris2Model { id: mpris }
    P5Support.DataSource {
        id: shell
        engine: "executable"
        onNewData: source => disconnectSource(source)
    }

    fullRepresentation: Item {
        id: card

        readonly property bool side: width > height * 2.4 // the cover beside everything
        readonly property bool tall: width < height * 1.4 && height > 200
        readonly property bool small: !tall && height < 128 // no room to seek
        readonly property int cover: Math.max(40, side ? height : tall ? Math.min(width, height - deck.height - words.height - 26) : Math.min(96, height - deck.height - 10))
        readonly property real length: root.player?.length ?? 0

        // The cover's own hue, moved to a lightness that shows on any wallpaper.
        readonly property color ink: colors.palette.length > 0 ? colors.dominant : Kirigami.Theme.highlightColor
        readonly property real vivid: ink.hslSaturation < 0.12 ? ink.hslSaturation : Math.max(0.55, ink.hslSaturation)
        readonly property color glow: Qt.hsla(Math.max(0, ink.hslHue), vivid, 0.70, 1)
        readonly property color deep: Qt.hsla(Math.max(0, ink.hslHue), vivid, 0.44, 1)

        function clock(usec) {
            const s = Math.max(0, Math.floor(usec / 1e6));
            const pad = n => String(n).padStart(2, "0");
            return s < 3600 ? Math.floor(s / 60) + ":" + pad(s % 60) : Math.floor(s / 3600) + ":" + pad(Math.floor(s / 60) % 60) + ":" + pad(s % 60);
        }

        Layout.minimumWidth: 176
        Layout.minimumHeight: 80
        Layout.preferredWidth: 320
        Layout.preferredHeight: 160

        Shade { applet: root }
        Covered { id: covered }
        HoverHandler { id: pointer }

        // Players only report position when asked.
        Timer {
            interval: 1000
            repeat: true
            triggeredOnStart: true
            running: root.visible && root.playing && !card.small && !covered.yes
            onTriggered: root.player.updatePosition()
        }
        Kirigami.ImageColors {
            id: colors
            // It reads files, but cannot download: a web cover is read off the screen once it is there.
            source: !/^https?:/.test(root.art) ? root.art : jacket.status === Image.Ready ? jacket : ""
        }

        Empty {
            anchors.fill: parent
            visible: !root.loaded
            glyph: "note"
            title: i18n("Nothing playing")
            hint: i18n("Music and videos show up here.")
            action: Plasmoid.configuration.player ? i18n("Open %1", Plasmoid.configuration.playerName) : ""
            onActed: shell.connectSource("kstart --application " + Plasmoid.configuration.player + " >/dev/null 2>&1")
        }

        Item {
            anchors.fill: parent
            visible: root.loaded

            Cover {
                id: jacket
                x: card.tall ? (card.width - width) / 2 : 0
                y: 0
                width: card.cover
                height: card.cover
                radius: Math.min(22, card.cover * 0.17)
                source: root.art
                sourceSize: Qt.size(480, 480)
                color: Shared.pane(Kirigami.Theme.textColor, 0.34)
                shadow.size: 14
                shadow.yOffset: 3
                shadow.color: Qt.alpha(card.deep, 0.55)
                scale: root.playing ? 1 : 0.93 // steps back while paused
                Behavior on scale { NumberAnimation { duration: Kirigami.Units.longDuration * 2; easing.type: Easing.OutBack } }

                TapHandler {
                    enabled: root.player?.canRaise ?? false
                    onTapped: root.player.Raise()
                }
                HoverHandler {
                    id: over
                    enabled: root.player?.canRaise ?? false
                    cursorShape: Qt.PointingHandCursor
                }
                Tip {
                    text: i18n("Show %1", root.player?.identity ?? "")
                    shown: over.hovered
                }
                Kirigami.Icon { // which app it is
                    anchors { right: parent.right; bottom: parent.bottom; margins: -5 }
                    width: Math.max(18, Math.min(30, card.cover * 0.28))
                    height: width
                    visible: valid
                    source: root.player?.iconName ?? ""
                    fallback: ""
                }
            }

            Column {
                id: words
                readonly property int align: card.tall ? Text.AlignHCenter : Text.AlignLeft
                x: card.tall ? 0 : card.cover + 15
                y: card.tall ? card.cover + 14 : card.side ? Math.max(0, (card.height - height - deck.height - 8) / 2) : (card.cover - height) / 2
                width: card.width - x
                spacing: 1
                PC.Label {
                    width: parent.width
                    horizontalAlignment: words.align
                    text: root.player?.track || i18n("Untitled")
                    textFormat: Text.PlainText
                    font.pixelSize: card.tall || card.side ? 18 : 16
                    font.weight: Font.DemiBold
                    lineHeight: 0.95
                    wrapMode: Text.Wrap
                    maximumLineCount: card.tall || card.small ? 1 : 2
                    elide: Text.ElideRight
                }
                PC.Label {
                    width: parent.width
                    horizontalAlignment: words.align
                    text: root.player?.artist || root.player?.identity || ""
                    textFormat: Text.PlainText
                    font.pixelSize: 13
                    elide: Text.ElideRight
                    opacity: 0.82
                }
            }

            Column {
                id: deck
                x: card.side ? card.cover + 15 : 0
                y: card.side ? words.y + words.height + 8 : card.height - height
                width: card.width - x
                spacing: 2

                Item {
                    width: parent.width
                    height: seek.height + (card.length > 0 ? 12 : 0)
                    visible: !card.small

                    SeekBar {
                        id: seek
                        width: parent.width
                        to: Math.max(1, card.length)
                        stepSize: 5e6
                        property bool held: false // the clock of the player must not pull the handle away
                        Binding on value {
                            when: !seek.held
                            value: root.player?.position ?? 0
                            restoreMode: Binding.RestoreNone
                        }
                        endless: card.length <= 0
                        near: pointer.hovered
                        tint: card.glow
                        rippling: root.visible && root.playing && !covered.yes
                        Accessible.name: i18n("Position")
                        // Dragging only shows the time; the player jumps once, on release.
                        function jump() {
                            root.player.position = value;
                        }
                        enabled: !endless && (root.player?.canSeek ?? false)
                        onMoved: if (!pressed) jump()
                        onPressedChanged: {
                            if (!pressed) {
                                jump();
                            }
                            held = pressed;
                        }
                    }
                    component Time: PC.Label {
                        y: 18
                        visible: card.length > 0
                        font.pixelSize: 11
                        font.features: { "tnum": 1 }
                        opacity: 0.85
                    }
                    Time { text: card.clock(seek.value) }
                    Time { anchors.right: parent.right; text: "-" + card.clock(card.length - seek.value) }
                }
                RowLayout {
                    x: card.side ? -6 : (parent.width - width) / 2
                    spacing: 14
                    GlyphButton {
                        size: 38
                        glyphSize: 20
                        tint: Shared.ink(Kirigami.Theme.textColor, 0.13)
                        glyph: "previous"
                        text: i18n("Previous track")
                        enabled: root.player?.canGoPrevious ?? false
                        onClicked: root.player.Previous()
                    }
                    GlyphButton {
                        size: 48
                        glyphSize: 24
                        on: true
                        onTint: card.deep
                        glyph: root.playing ? "pause" : "play"
                        text: root.playing ? i18n("Pause") : i18n("Play")
                        enabled: (root.player?.canPlay || root.player?.canPause) ?? false
                        onClicked: root.player.PlayPause()
                    }
                    GlyphButton {
                        size: 38
                        glyphSize: 20
                        tint: Shared.ink(Kirigami.Theme.textColor, 0.13)
                        glyph: "next"
                        text: i18n("Next track")
                        enabled: root.player?.canGoNext ?? false
                        onClicked: root.player.Next()
                    }
                }
            }
        }
    }
}
