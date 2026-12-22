// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml
import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.layershell as LayerShell
import org.kde.notificationmanager as Notifications
import org.kde.taskmanager as TaskManager
import "../../../../../hyaline/kit"

// Notifications leave the pill as a drop, which lands as a glass card and is drawn back in when its time is up.
// The cards are windows (ToastCard); everything that flows is drawn on one overlay above them.
Item {
    id: toasts

    required property Item host
    required property Item skin
    required property var island

    readonly property alias notes: notes
    readonly property var settings: island.notificationSettings
    readonly property bool animated: Kirigami.Units.longDuration > 1 // Plasma says 1, not 0, when animations are off
    readonly property real pace: Kirigami.Units.longDuration / 200 / island.dropSpeed / (waiting ? 1.7 : 1)
    readonly property bool hovered: stack.some(c => c.hovered)
    readonly property var screen: Application.screens.find(s => s.name === host.Screen.name) ?? null

    property var stack: [] // cards that have a place, newest first
    property var queue: [] // still inside the pill, oldest first
    property var leaving: [] // what is left of cards whose notification is gone
    readonly property bool waiting: queue.length + leaving.length > 0
    readonly property bool busy: (waiting || stack.length > 0) && !island.expanded || flight.running
    property real pillShare: 0 // how much of the pill the overlay draws, the bar draws the rest

    // Everything is placed in steps of 4, which are whole pixels at every quarter scale.
    readonly property int gap: 8
    readonly property int cardWidth: Math.round(island.cardWidth / 4) * 4
    property point origin // top left of the pill on its screen
    readonly property real middle: origin.x + host.width / 2
    readonly property int cardLeft: Math.floor((middle - cardWidth / 2) / 4) * 4
    readonly property int firstTop: Math.ceil((origin.y + host.height + gap) / 4) * 4

    function placeOf(card) {
        let y = firstTop;
        for (const c of stack) {
            if (c === card) {
                break;
            }
            y += c.height + gap;
        }
        return y;
    }
    function locate() {
        const at = host.mapToGlobal(0, 0);
        origin = Qt.point(at.x - host.Screen.virtualX, at.y - host.Screen.virtualY);
    }
    function raise(entry) {
        const model = tasks.item;
        let best = -1;
        let latest = -1;
        for (let i = 0; entry && i < model.count; ++i) {
            const used = Number(model.data(model.index(i, 0), TaskManager.AbstractTasksModel.LastActivated) ?? 0);
            if (model.data(model.index(i, 0), TaskManager.AbstractTasksModel.AppId).replace(/[.]desktop$/, "") === entry && used > latest) {
                best = i;
                latest = used;
            }
        }
        if (best >= 0) {
            model.requestActivate(model.index(best, 0));
        }
    }

    function next() {
        if (flight.running || !waiting) {
            return;
        }
        if (island.expanded) { // nothing falls over the open control center, which lists them all
            leaving = [];
            queue.filter(c => !c.sticky).forEach(c => c.retire()); // the others wait
            return;
        }
        if (animated && !stage.ready) {
            return; // the overlay's first frame calls again
        }
        locate();
        if (leaving.length > 0) {
            const gone = leaving[0];
            leaving = leaving.slice(1);
            flight.leave(gone);
            return;
        }
        // Too many: the oldest go to the history. Those that must stay are never pushed out.
        const crowd = queue.length > island.cardLimit ? queue : stack.length >= island.cardLimit ? stack.slice().reverse() : [];
        const oldest = crowd.find(c => !c.sticky);
        if (oldest) {
            oldest.retire(); // comes back here through removed()
        } else if (stack.length < island.cardLimit) {
            const card = queue[0];
            queue = queue.slice(1);
            stack = [card, ...stack];
            flight.arrive(card);
        }
    }
    function removed(card) {
        if (stack.includes(card)) {
            if (animated && (card.shown || flight.card === card)) {
                leaving = [...leaving, {
                    x: card.LayerShell.Window.margins.left, y: card.slide, height: card.height,
                    image: card.image, icon: card.icon, first: stack[0] === card
                }];
            }
            stack = stack.filter(c => c !== card);
            card.shown = false;
            if (flight.running) {
                flight.complete(); // answer a click at once
            }
        } else {
            queue = queue.filter(c => c !== card);
        }
        Qt.callLater(next);
    }

    // The same rules as Plasma's own popups.
    readonly property bool inhibited: {
        const until = settings.notificationsInhibitedUntil;
        return !isNaN(until.getTime()) && until > island.now || settings.notificationsInhibitedByApplication
            || settings.inhibitNotificationsWhenFullscreen && settings.fullscreenFocused
            || settings.inhibitNotificationsWhenScreensMirrored && settings.screensMirrored;
    }
    onInhibitedChanged: {
        Notifications.Server.inhibited = inhibited; // marks what arrives meanwhile, and tells apps that ask
        if (!inhibited) { // "you missed 3 notifications"
            notes.showInhibitionSummary(settings.lowPriorityHistory ? Notifications.Notifications.LowUrgency : Notifications.Notifications.NormalUrgency,
                settings.historyBlacklistedApplications, settings.historyBlacklistedServices);
        }
    }
    Notifications.Notifications {
        id: notes
        showExpired: false
        showDismissed: false
        showAddedDuringInhibition: false
        blacklistedDesktopEntries: settings.popupBlacklistedApplications
        blacklistedNotifyRcNames: settings.popupBlacklistedServices
        whitelistedDesktopEntries: toasts.inhibited ? settings.doNotDisturbPopupWhitelistedApplications : []
        whitelistedNotifyRcNames: toasts.inhibited ? settings.doNotDisturbPopupWhitelistedServices : []
        showJobs: settings.jobsInNotifications
        sortMode: Notifications.Notifications.SortByDate
        sortOrder: Qt.AscendingOrder
        groupMode: Notifications.Notifications.GroupDisabled
        window: toasts.host.Window.window
        urgencies: (!toasts.inhibited || settings.criticalPopupsInDoNotDisturbMode ? Notifications.Notifications.CriticalUrgency : 0)
            | (!toasts.inhibited ? Notifications.Notifications.NormalUrgency : 0)
            | (!toasts.inhibited && settings.lowPriorityPopups && !settings.fullscreenFocused ? Notifications.Notifications.LowUrgency : 0)
        onShowNotificationsRequested: toasts.island.expanded = true
    }
    Instantiator {
        model: notes
        delegate: ToastCard {
            owner: toasts
        }
        onObjectAdded: (index, card) => {
            toasts.queue = [...toasts.queue, card];
            Qt.callLater(toasts.next);
        }
        onObjectRemoved: (index, card) => {
            if (!card.job) { // a job may have the same number as a notification
                notes.startTimeout(card.noteId); // filtered out, not closed: Plasma counts again
            }
            toasts.removed(card);
        }
    }
    Loader {
        id: tasks
        active: toasts.stack.length > 0
        sourceComponent: TaskManager.TasksModel {
            groupMode: TaskManager.TasksModel.GroupDisabled
        }
    }
    Connections {
        target: toasts.island
        function onExpandedChanged() {
            if (toasts.island.expanded) {
                const cards = toasts.stack.slice().reverse();
                flight.complete();
                toasts.stack = [];
                toasts.queue = [...cards, ...toasts.queue];
                cards.forEach(c => c.shown = false);
            }
            toasts.next();
        }
    }
    // The bar floats on an empty desktop and docks when a window opens.
    Connections {
        target: toasts.busy ? toasts.host.Window.window : null
        function onXChanged() { toasts.locate(); }
        function onYChanged() { toasts.locate(); }
        function onWidthChanged() { toasts.locate(); }
        function onHeightChanged() { toasts.locate(); }
    }
    onBusyChanged: {
        if (busy) {
            lower.stop();
            locate();
            stage.visible = animated;
        } else {
            lower.restart();
        }
    }
    Timer {
        id: lower // the bar has to show its pill again first
        interval: 100
        onTriggered: stage.visible = false
    }

    // ms at normal speed. Two animations share one set of values: out of the pill, and back in.
    QtObject {
        id: flight
        property var card: null
        readonly property bool running: out.running || back.running

        function aim(from) {
            stage.goal = Qt.rect(from.x - stage.left, from.y, toasts.cardWidth, from.height);
            stage.image = from.image;
            stage.icon = from.icon;
        }
        function arrive(target) {
            if (!toasts.animated) {
                target.shown = true;
                Qt.callLater(toasts.next);
                return;
            }
            card = target;
            target.measure();
            aim({ x: toasts.cardLeft, y: toasts.firstTop, height: target.height, image: target.image, icon: target.icon });
            out.restart();
        }
        function leave(gone) {
            card = null;
            aim(gone);
            stage.home = gone.first;
            back.restart();
        }
        function complete() {
            out.complete();
            back.complete();
        }
        function land() {
            if (card && toasts.stack.includes(card)) {
                card.shown = true;
            }
        }
    }
    component Move: NumberAnimation {
        property real ms: 200
        target: stage
        duration: ms * toasts.pace
        easing.type: Easing.OutCubic
    }
    component Wait: PauseAnimation {
        property real ms: 200
        duration: ms * toasts.pace
    }
    SequentialAnimation {
        id: out
        PropertyAction { target: toasts; property: "pillShare"; value: 1 }
        PropertyAction { target: stage; property: "share"; value: 1 }
        PropertyAction { target: stage; property: "home"; value: true }
        PropertyAction { target: stage; property: "spread"; value: 0 }
        ParallelAnimation {
            SequentialAnimation {
                Move { property: "swell"; from: 0; to: 1; ms: 170 }
                Wait { ms: 100 }
                Move { property: "swell"; to: 0; ms: 420; easing.type: Easing.OutBack; easing.overshoot: 3 }
            }
            Move { property: "bead"; from: 12; to: 50; ms: 340 }
            SequentialAnimation {
                Wait { ms: 60 }
                Move { property: "fall"; from: 0; to: 1; ms: 330; easing.type: Easing.InOutBack; easing.overshoot: 1.1 }
            }
            Move { property: "waist"; from: 9; to: -14; ms: 470; easing.type: Easing.InQuad }
            SequentialAnimation {
                PropertyAction { target: stage; property: "tension"; value: 18 }
                Wait { ms: 330 }
                Move { property: "tension"; to: 0; ms: 200 }
            }
            SequentialAnimation {
                Wait { ms: 330 }
                Move { property: "spread"; to: 1; ms: 430; easing.type: Easing.OutBack; easing.overshoot: 0.45 }
            }
            SequentialAnimation {
                Wait { ms: 600 }
                ScriptAction { script: flight.land() }
            }
        }
        ParallelAnimation {
            Move { property: "share"; to: 0; ms: 200 }
            Move { target: toasts; property: "pillShare"; to: 0; ms: 120 }
        }
        onStopped: Qt.callLater(toasts.next)
    }
    SequentialAnimation {
        id: back
        PropertyAction { target: toasts; property: "pillShare"; value: stage.home ? 1 : 0 }
        PropertyAction { target: stage; property: "share"; value: 1 }
        PropertyAction { target: stage; property: "fall"; value: 1 }
        PropertyAction { target: stage; property: "bead"; value: 50 }
        PropertyAction { target: stage; property: "waist"; value: -14 }
        PropertyAction { target: stage; property: "tension"; value: 0 }
        ParallelAnimation {
            Move { property: "spread"; from: 1; to: 0; ms: 260; easing.type: Easing.InOutCubic }
            SequentialAnimation {
                Wait { ms: 180 }
                Move { property: "fall"; to: stage.home ? 0 : 1; ms: 280; easing.type: Easing.InBack; easing.overshoot: 1.2 }
            }
            SequentialAnimation {
                Wait { ms: 200 }
                ParallelAnimation {
                    Move { property: "bead"; to: stage.home ? 14 : 0; ms: 260; easing.type: Easing.InQuad }
                    Move { property: "waist"; to: stage.home ? 9 : -14; ms: 200; easing.type: Easing.OutQuad }
                    Move { property: "tension"; to: stage.home ? 18 : 0; ms: 160 }
                }
            }
            SequentialAnimation {
                Wait { ms: 330 }
                Move { property: "swell"; to: stage.home ? 1 : 0; ms: 130 }
                Move { property: "swell"; to: 0; ms: 380; easing.type: Easing.OutBack; easing.overshoot: 3 }
            }
        }
        Move { target: toasts; property: "pillShare"; to: 0; ms: 100 }
        onStopped: Qt.callLater(toasts.next)
    }

    // Takes no input, and draws nothing while the cards rest. The "dock" scope keeps KWin from animating it.
    Window {
        id: stage

        readonly property int left: Math.floor((toasts.middle - width / 2) / 4) * 4
        property bool ready: false

        property rect goal // where the card is
        property var image
        property string icon
        property bool home: true // goes back into the pill, not just away
        property real swell: 0
        property real fall: 0
        property real spread: 0
        property real bead: 0
        property real waist: -14
        property real tension: 0
        property real share: 0

        LayerShell.Window.scope: "dock"
        LayerShell.Window.layer: LayerShell.Window.LayerOverlay
        LayerShell.Window.anchors: LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorTop
        LayerShell.Window.margins.left: left
        LayerShell.Window.exclusionZone: -1
        LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone
        screen: toasts.screen
        flags: Qt.FramelessWindowHint | Qt.WindowTransparentForInput | Qt.WindowDoesNotAcceptFocus
        color: "transparent"
        width: toasts.cardWidth + 80
        height: Math.min(640, toasts.host.Screen.height)
        onVisibleChanged: {
            if (!visible) {
                ready = false;
                Qt.callLater(() => stage.visible = toasts.busy && toasts.animated); // closed with its monitor, not by us
            }
        }
        onFrameSwapped: {
            if (!ready) {
                ready = true;
                Qt.callLater(toasts.next);
            }
        }

        ShaderEffect {
            id: water

            function mix(a, b, t) {
                return a + (b - a) * t;
            }
            readonly property real middle: toasts.middle - stage.left
            readonly property real rest: stage.goal.y + Math.min(stage.goal.height / 2, 34) // the drop lands where the icon will be
            readonly property real dropX: mix(middle, stage.goal.x + stage.goal.width / 2, stage.spread)
            readonly property real dropY: mix(pill.y, rest, stage.fall)
            readonly property real dropTop: mix(dropY - stage.bead / 2, stage.goal.y, stage.spread)
            readonly property real dropBottom: mix(dropY + stage.bead / 2, stage.goal.y + stage.goal.height, stage.spread)
            readonly property real dropWidth: mix(stage.bead, stage.goal.width, stage.spread)

            readonly property vector2d size: Qt.vector2d(width, height)
            readonly property vector4d pill: Qt.vector4d(middle, toasts.origin.y + toasts.host.height / 2,
                toasts.skin.width / 2 - 2 + stage.swell * 5, toasts.skin.height / 2 - 2 + stage.swell * 1.5)
            readonly property vector4d drop: Qt.vector4d(dropX, (dropTop + dropBottom) / 2, dropWidth / 2, (dropBottom - dropTop) / 2)
            readonly property real corner: mix(stage.bead / 2, 18, Math.min(1, stage.spread))
            readonly property real waist: stage.waist
            readonly property real tension: stage.tension
            readonly property real pillShare: toasts.pillShare
            readonly property real dropShare: stage.share
            readonly property color pillTint: toasts.skin.tint
            readonly property color dropTint: Shared.pane(Kirigami.Theme.textColor, 0.62)

            anchors.fill: parent
            visible: toasts.pillShare > 0 || stage.share > 0 && flight.running
            blending: true
            fragmentShader: Qt.resolvedUrl("../../../../../hyaline/kit/drip.frag.qsb")
        }
        PillFace {
            island: toasts.island
            x: water.middle - width / 2
            y: water.pill.y - height / 2
            opacity: toasts.pillShare
            visible: opacity > 0
            scale: 1 + stage.swell * 0.04
        }
        NoteIcon {
            readonly property real side: water.mix(stage.bead * 0.54, 38, stage.spread)
            visible: water.visible
            opacity: Math.max(0, Math.min(1, (stage.fall - 0.3) / 0.35)) * stage.share
            width: 38
            height: 38
            scale: side / 38
            x: water.mix(water.dropX, stage.goal.x + 14 + 19, stage.spread) - 19
            y: water.mix(water.dropY, stage.goal.y + 14 + 19, stage.spread) - 19
            image: stage.image
            icon: stage.icon
        }
    }
}
