// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.layershell as LayerShell
import org.kde.notificationmanager as Notifications
import org.kde.plasma.components as PC
import org.kde.plasma.core as PlasmaCore
import "../../../../../hyaline/kit"

// One notification. A window of its own, because only a whole Plasma window gets the blur of the glass engine.
PlasmaCore.Window {
    id: card

    required property var owner
    required property var model
    required property int index

    // Copies, still readable when the row is gone and the drop flies back.
    readonly property string noteId: model.notificationId ?? ""
    readonly property var image: model.image
    readonly property string icon: model.applicationIconName || (typeof model.iconName === "string" ? model.iconName : "") || "hyaline-bell-symbolic"

    readonly property bool job: model.type === Notifications.Notifications.JobType
    readonly property bool running: job && model.jobState !== Notifications.Notifications.JobStateStopped
    readonly property bool critical: model.urgency === Notifications.Notifications.CriticalUrgency
    readonly property bool hovered: hover.hovered
    readonly property string body: owner.island.plain(model.body ?? "")
    readonly property url preview: {
        const file = String((model.urls ?? [])[0] ?? "");
        return owner.island.cardPreview && !job && /^file:.*[.](png|jpe?g|webp|gif|bmp|avif)$/i.test(file) ? file : "";
    }
    readonly property bool usable: Boolean(model.hasDefaultAction || model.hasReplyAction || model.actionNames?.length || model.configureActionLabel)
    // Milliseconds on screen, 0 for ever.
    readonly property int life: {
        const settings = owner.settings;
        const usual = owner.island.cardSeconds > 0 ? owner.island.cardSeconds * 1000 : settings.popupTimeout + (model.urls?.length ? 5000 : 0);
        if (running) {
            return settings.permanentJobPopups ? 0 : usual;
        }
        return critical ? 0 : model.timeout < 0 ? usual : model.timeout;
    }
    readonly property bool sticky: life === 0
    property bool shown: false
    property bool replying: false

    function row() {
        return owner.notes.index(index, 0);
    }
    function behavior() {
        return model.resident ? Notifications.Notifications.None : Notifications.Notifications.Close;
    }
    // The drop needs the final height, and layouts of a window that was never shown are not done yet.
    function measure() {
        for (let pass = 0; pass < 3; ++pass) { // widths, wrapped lines, sum
            texts.ensurePolished();
        }
    }
    // Off the screen, kept in the history.
    function retire() {
        if (running) {
            model.dismissed = true;
        } else {
            model.expired = true;
        }
    }
    function timeUp() {
        // An expired notification cannot run its actions any more, so one that has some is only put away.
        if (running || model.resident || usable && !model.transient) {
            retire();
        } else {
            owner.notes.expire(row());
        }
    }
    function close() {
        running ? retire() : owner.notes.close(row());
    }
    function open() {
        model.read = true;
        if (model.hasDefaultAction) {
            owner.notes.invokeDefaultAction(row(), behavior());
            return;
        }
        const target = job && !running && !model.jobError ? String(model.jobDetails?.effectiveDestUrl ?? "") : "";
        if (target) {
            Qt.openUrlExternally(target);
        } else {
            owner.raise(model.desktopEntry);
        }
        close();
    }

    LayerShell.Window.scope: "notification"
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.anchors: LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorTop
    LayerShell.Window.margins.left: left
    LayerShell.Window.margins.top: slide
    LayerShell.Window.exclusionZone: -1
    // Only after a click on Reply.
    LayerShell.Window.keyboardInteractivity: replying ? LayerShell.Window.KeyboardInteractivityOnDemand : LayerShell.Window.KeyboardInteractivityNone
    // Never moves the window, but a Plasma window has no `screen` and Qt derives it from this.
    x: owner.host.Screen.virtualX + owner.cardLeft
    y: owner.host.Screen.virtualY + owner.firstTop
    width: owner.cardWidth
    height: Math.ceil((texts.implicitHeight + topPadding + bottomPadding) / 4) * 4 // whole pixels at 125 %
    visible: shown
    onVisibleChanged: {
        if (!visible && shown) { // closed with its monitor
            Qt.callLater(() => card.visible = Qt.binding(() => card.shown));
        }
    }

    readonly property int place: owner.placeOf(card)
    readonly property int left: owner.cardLeft
    property int slide: place
    // A layer surface moves with its next frame, and a card at rest draws none.
    onLeftChanged: update()
    onSlideChanged: update()
    Behavior on slide {
        enabled: card.shown && card.owner.animated
        NumberAnimation { duration: 320 * card.owner.pace; easing.type: Easing.OutBack; easing.overshoot: 0.8 }
    }

    Component.onCompleted: {
        if (!job && model.desktopEntry && !model.notifyRcName) {
            owner.settings.registerKnownApplication(model.desktopEntry); // so it shows up in System Settings
            owner.settings.save();
        }
        if (owner.inhibited) {
            model.wasAddedDuringInhibition = false; // seen, so not "missed", and it stays when Do Not Disturb ends
        }
        owner.notes.stopTimeout(row()); // counted here from now on
    }
    onShownChanged: if (shown) owner.notes.playSoundHint(row())

    Timer {
        id: clock
        interval: card.life
        running: card.shown && !card.sticky && !card.owner.hovered && !card.replying
        onTriggered: card.timeUp()
    }
    Connections {
        target: card.model
        ignoreUnknownSignals: true
        function onUpdatedChanged() {
            if (clock.running) {
                clock.restart();
            }
        }
    }

    mainItem: Item {
        id: content
        width: card.width - card.leftPadding - card.rightPadding
        Accessible.role: Accessible.Notification
        Accessible.name: [card.model.applicationName, card.model.summary, card.body].filter(Boolean).join(", ")

        Card {
            id: pane
            anchors.fill: parent // to the edge of the window: the shader keeps 2 px free around its shape
            anchors.leftMargin: -card.leftPadding - 2
            anchors.rightMargin: -card.rightPadding - 2
            anchors.topMargin: -card.topPadding - 2
            anchors.bottomMargin: -card.bottomPadding - 2
            tint: Shared.pane(Kirigami.Theme.textColor, 0.52) // text stays readable over a white window
            HoverHandler {
                id: hover
                onHoveredChanged: if (hovered) card.model.read = true
            }
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                onPressed: mouse => pane.splash(mouse.x, mouse.y)
                onClicked: mouse => mouse.button === Qt.MiddleButton ? card.close() : card.open()
            }
        }
        NoteIcon {
            x: 2
            y: 2
            width: 38
            height: 38
            image: card.image
            icon: card.icon
        }
        ColumnLayout {
            id: texts
            x: 52
            width: parent.width - x - 2
            spacing: 2
            opacity: card.shown ? 1 : 0
            Behavior on opacity {
                enabled: card.owner.animated
                NumberAnimation { duration: 260 * card.owner.pace; easing.type: Easing.OutCubic }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                PC.Label {
                    Layout.fillWidth: true
                    text: [card.model.applicationName || i18n("System"), card.model.originName].filter(Boolean).join(" · ")
                    textFormat: Text.PlainText
                    font.pixelSize: 11
                    opacity: 0.75
                    elide: Text.ElideRight
                }
                PC.Label {
                    text: card.running ? i18n("%1%", card.model.percentage)
                        : card.job ? (card.model.jobError ? i18n("Failed") : i18n("Done")) : card.owner.island.ago(card.model.updated ?? card.model.created)
                    font.pixelSize: 11
                    font.features: { "tnum": 1 }
                    opacity: shut.opacity > 0 ? 0 : 0.7
                }
            }
            PC.Label {
                Layout.fillWidth: true
                visible: text.length > 0
                text: card.model.summary ?? ""
                textFormat: Text.PlainText
                color: card.critical ? Qt.lighter(Kirigami.Theme.negativeTextColor, 1.25) : Kirigami.Theme.textColor
                font.pixelSize: 13
                font.weight: Font.DemiBold
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
            }
            PC.Label {
                Layout.fillWidth: true
                visible: text.length > 0
                text: card.body
                textFormat: Text.PlainText
                font.pixelSize: 12
                opacity: 0.9
                wrapMode: Text.Wrap
                maximumLineCount: 4
                elide: Text.ElideRight
            }
            Kirigami.ShadowedImage {
                Layout.fillWidth: true
                Layout.preferredHeight: 132
                Layout.topMargin: 6
                visible: card.preview.toString().length > 0 && status !== Image.Error
                source: card.preview
                sourceSize: Qt.size(640, 0)
                asynchronous: true
                fillMode: Image.PreserveAspectCrop
                radius: 12
                color: Shared.ink(Kirigami.Theme.textColor, 0.08)
            }
            RowLayout {
                visible: card.running
                Layout.fillWidth: true
                Layout.topMargin: 4
                spacing: 6
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 6
                    radius: 3
                    color: Shared.ink(Kirigami.Theme.textColor, 0.14)
                    Rectangle {
                        width: Math.max(height, parent.width * (card.model.percentage ?? 0) / 100)
                        height: parent.height
                        radius: 3
                        color: Shared.mark(Kirigami.Theme.highlightColor, Kirigami.Theme.textColor)
                    }
                }
                GlyphButton {
                    readonly property bool paused: card.model.jobState === Notifications.Notifications.JobStateSuspended
                    visible: Boolean(card.model.suspendable)
                    size: 26
                    glyph: paused ? "play" : "pause"
                    text: paused ? i18n("Resume") : i18n("Pause")
                    onClicked: paused ? card.owner.notes.resumeJob(card.row()) : card.owner.notes.suspendJob(card.row())
                }
                GlyphButton {
                    visible: Boolean(card.model.killable)
                    size: 26
                    glyph: "stop"
                    text: i18n("Cancel")
                    onClicked: card.owner.notes.killJob(card.row())
                }
            }
            GridLayout {
                visible: !card.replying && buttons.count > 0
                Layout.fillWidth: true
                Layout.topMargin: 6
                columns: Math.min(3, buttons.count)
                columnSpacing: 6
                rowSpacing: 6
                uniformCellWidths: true
                Repeater {
                    id: buttons
                    model: {
                        const labels = card.model.actionLabels ?? [];
                        const list = Array.from(card.model.actionNames ?? [], (name, i) => ({ name: name, label: labels[i] || name }));
                        return card.model.hasReplyAction ? [{ name: "", label: card.model.replyActionLabel || i18n("Reply") }, ...list] : list;
                    }
                    DropButton {
                        id: action
                        required property var modelData
                        Layout.fillWidth: true
                        implicitHeight: 30
                        text: modelData.label
                        tint: Shared.ink(Kirigami.Theme.textColor, 0.13)
                        contentItem: PC.Label {
                            text: action.text
                            textFormat: Text.PlainText
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                        onClicked: {
                            if (modelData.name) {
                                card.owner.notes.invokeAction(card.row(), modelData.name, card.behavior());
                            } else {
                                card.replying = true;
                                answer.forceActiveFocus();
                            }
                        }
                    }
                }
            }
            RowLayout {
                visible: card.replying
                Layout.fillWidth: true
                Layout.topMargin: 6
                spacing: 6
                PC.TextField {
                    id: answer
                    function send() {
                        if (text.trim()) {
                            card.owner.notes.reply(card.row(), text, card.behavior());
                        }
                    }
                    Layout.fillWidth: true
                    implicitHeight: 32
                    leftPadding: 13
                    rightPadding: 13
                    placeholderText: card.model.replyPlaceholderText || i18n("Type a reply…")
                    Accessible.name: placeholderText
                    font.pixelSize: 12
                    onAccepted: send()
                    Keys.onEscapePressed: card.replying = false
                    background: Rectangle {
                        radius: height / 2
                        color: Shared.well(Kirigami.Theme.textColor, 0.28)
                        border.width: answer.activeFocus ? 2 : 1
                        border.color: answer.activeFocus ? Kirigami.Theme.focusColor : Shared.ink(Kirigami.Theme.textColor, 0.08)
                    }
                }
                GlyphButton {
                    size: 32
                    glyph: "up"
                    glyphSize: 14
                    on: answer.text.trim().length > 0
                    text: card.model.replySubmitButtonText || i18n("Send")
                    onClicked: answer.send()
                }
            }
        }
        GlyphButton {
            id: shut
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: -4
            size: 24
            glyph: "close"
            glyphSize: 10
            text: card.running ? i18n("Hide") : i18n("Dismiss")
            opacity: hover.hovered ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
            onClicked: card.close()
        }
    }
}
