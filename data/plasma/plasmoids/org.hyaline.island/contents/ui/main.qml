// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.notification as Notify
import org.kde.notificationmanager as Notifications
import org.kde.plasma.clock as PlasmaClock
import org.kde.plasma.plasmoid
import org.kde.plasma.private.mpris as Mpris
import org.kde.plasma.workspace.dbus as DBus
import "../../../../../hyaline/kit"

PlasmoidItem {
    id: root

    readonly property var player: mpris.currentPlayer
    readonly property bool playing: player?.playbackStatus === Mpris.PlaybackStatus.Playing
    readonly property date now: clock.dateTime

    // ---- notifications that drop out of the pill ----
    readonly property bool toastsEnabled: Shared.islandNotifications
    readonly property int cardSeconds: Shared.notificationSeconds // 0: the time set in System Settings
    readonly property int cardLimit: 3 // on screen at once
    readonly property int cardWidth: 384
    readonly property bool cardPreview: true // pictures a notification points to, like a new screenshot
    readonly property real dropSpeed: 1 // 2 is twice as fast

    readonly property alias notifications: history // everything kept, newest first
    readonly property alias notificationSettings: settings
    readonly property int jobCount: history.activeJobsCount
    readonly property int jobPercent: history.jobsPercentage
    // One at a time, the one that ends soonest first.
    readonly property string activity: reading ? "level" : jobCount > 0 ? "job" : focusing ? "focus" : playing && Shared.pillMedia ? "media" : ""

    // Focus timer: stored as an end time, so sleep or a slow tick never makes it drift.
    property double focusEnd: 0
    property int focusLeft: 0
    property int focusTotal: 1
    readonly property bool focusing: focusEnd > 0
    readonly property string focusText: Math.floor(focusLeft / 60) + ":" + String(focusLeft % 60).padStart(2, "0")

    property bool resting: false // the break after a focus session
    property int lastFocus: 25
    property double hushedUntil: 0 // the Do Not Disturb this timer has asked for, so it never ends one of the user's own

    function startFocus(minutes) {
        stopFocus();
        lastFocus = minutes;
        count(minutes);
        const quiet = settings.notificationsInhibitedUntil;
        if (Shared.focusQuiet && !(quiet.getTime() > Date.now())) {
            hushedUntil = focusEnd;
            settings.notificationsInhibitedUntil = new Date(focusEnd);
            settings.save();
        }
    }
    function startBreak() {
        stopFocus();
        resting = true;
        count(5);
    }
    function count(minutes) {
        focusTotal = minutes * 60;
        focusEnd = Date.now() + minutes * 60000;
        tick();
    }
    function stopFocus() {
        focusEnd = 0;
        focusLeft = 0;
        resting = false;
        if (hushedUntil > 0 && Math.abs(settings.notificationsInhibitedUntil.getTime() - hushedUntil) < 2000) {
            settings.notificationsInhibitedUntil = undefined;
            settings.save();
        }
        hushedUntil = 0;
    }
    function tick() {
        focusLeft = Math.max(0, Math.ceil((focusEnd - Date.now()) / 1000));
        if (focusLeft === 0) {
            ring.rested = resting;
            stopFocus();
            ring.start();
        }
    }

    // Volume, brightness and the like: Plasma says what its popup would show, and the popup itself stays hidden (hyaline_motion).
    property var level: null // { icon, share, text }, share is -1 for words only
    readonly property var reading: level ?? levels.reading
    readonly property alias levels: levels
    function show(icon, share, text) {
        level = { icon: icon, share: share, text: text };
        fade.restart();
    }
    DBus.SignalWatcher {
        enabled: Shared.pillLevels
        service: "org.kde.plasmashell"
        path: "/org/kde/osdService"
        iface: "org.kde.osdService"
        function dbusosdProgress(icon, now, most, words) { // D-Bus values come wrapped
            root.show(icon.value, now.value / Math.max(1, most.value), i18n("%1%", now.value));
        }
        function dbusosdText(icon, words) {
            root.show(icon.value, -1, words.value.replace(/\n/g, " · "));
        }
    }
    Levels { id: levels }
    Timer {
        id: fade
        interval: 1800
        onTriggered: root.level = null
    }
    // Asked for each time, because the popup has to come back when the last island is taken off the bar.
    readonly property bool ownLevels: Shared.pillLevels
    onOwnLevelsChanged: Shared.changeLook("levels " + ownLevels)
    Component.onCompleted: {
        Shared.islands += 1;
        Shared.changeLook("levels " + ownLevels);
    }
    Component.onDestruction: {
        Shared.islands -= 1;
        if (Shared.islands === 0) {
            Shared.changeLook("levels false");
        }
    }

    function ago(date) {
        const minutes = Math.floor((now - date) / 60000);
        if (isNaN(minutes)) return "";
        if (minutes < 1) return i18n("now");
        if (minutes < 60) return i18n("%1 min", minutes);
        if (minutes < 24 * 60) return i18n("%1 h", Math.floor(minutes / 60));
        return date.toLocaleDateString(Qt.locale(), "d MMM");
    }
    // Bodies may carry simple markup; labels here are plain text.
    function plain(body) {
        return body.replace(/<br\s*\/?>|\s+/gi, " ").replace(/<[^>]*>/g, "").replace(/&lt;/g, "<").replace(/&gt;/g, ">")
            .replace(/&quot;/g, "\"").replace(/&(apos|#39);/g, "'").replace(/&nbsp;/g, " ").replace(/&amp;/g, "&").trim();
    }

    preferredRepresentation: compactRepresentation
    Plasmoid.contextualActions: [CustomizeAction { page: "BarPage.qml" }]
    toolTipMainText: ""
    toolTipSubText: ""

    PlasmaClock.Clock {
        id: clock
        trackSeconds: Shared.pillSeconds
    }
    Mpris.Mpris2Model {
        id: mpris
    }
    // Also what keeps org.freedesktop.Notifications served: Plasma's own applet is not in the tray.
    Notifications.Notifications {
        id: history
        showExpired: true
        showDismissed: true
        showAddedDuringInhibition: true
        showJobs: settings.jobsInNotifications
        ignoreBlacklistDuringInhibition: true
        // Plasma leaves "other applications" (scripts, notify-send) out by default, and then their message is gone for good.
        blacklistedDesktopEntries: settings.historyBlacklistedApplications.filter(a => a !== "@other")
        blacklistedNotifyRcNames: settings.historyBlacklistedServices
        sortMode: Notifications.Notifications.SortByDate
        sortOrder: Qt.DescendingOrder
        groupMode: Notifications.Notifications.GroupDisabled
        urgencies: Notifications.Notifications.NormalUrgency | Notifications.Notifications.CriticalUrgency
            | (settings.lowPriorityHistory ? Notifications.Notifications.LowUrgency : 0)
    }
    Notifications.Settings {
        id: settings
    }
    Timer {
        interval: 1000
        repeat: true
        running: root.focusing
        onTriggered: root.tick()
    }
    Timer {
        id: ring // the end of Do Not Disturb has to arrive first
        property bool rested: false
        interval: 500
        onTriggered: news.createObject(root, { rested: rested }).sendEvent()
    }
    Component { // a new one each time: sent again, an old one would only be rewritten in the list
        id: news
        Notify.Notification {
            id: note
            property bool rested
            autoDelete: true
            componentName: "plasma_workspace"
            eventId: "notification"
            iconName: "hyaline-awake-symbolic"
            title: rested ? i18n("The break is over") : i18n("Focus session finished")
            text: rested ? i18n("Ready for the next session?") : i18n("Time for a short break.")
            actions: Notify.NotificationAction {
                label: note.rested ? i18n("Focus for %1 minutes", root.lastFocus) : i18n("Break for 5 minutes")
                onActivated: note.rested ? root.startFocus(root.lastFocus) : root.startBreak()
            }
        }
    }

    compactRepresentation: Pill {
        island: root
    }
    fullRepresentation: ControlCenter {
        island: root
    }
}
