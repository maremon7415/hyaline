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
    readonly property string activity: level ? "level" : jobCount > 0 ? "job" : focusing ? "focus" : playing && Shared.pillMedia ? "media" : ""

    // Focus timer: stored as an end time, so sleep or a slow tick never makes it drift.
    property double focusEnd: 0
    property int focusLeft: 0
    property int focusTotal: 1
    readonly property bool focusing: focusEnd > 0
    readonly property string focusText: Math.floor(focusLeft / 60) + ":" + String(focusLeft % 60).padStart(2, "0")

    function startFocus(minutes) {
        focusTotal = minutes * 60;
        focusEnd = Date.now() + minutes * 60000;
        tick();
    }
    function stopFocus() {
        focusEnd = 0;
        focusLeft = 0;
    }
    function tick() {
        focusLeft = Math.max(0, Math.ceil((focusEnd - Date.now()) / 1000));
        if (focusLeft === 0) {
            stopFocus();
            focusDone.sendEvent();
        }
    }

    // Volume, brightness and the like: Plasma says what its popup would show, and the popup itself stays hidden (hyaline_motion).
    property var level: null // { icon, share, text }, share is -1 for words only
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
    Timer {
        id: fade
        interval: 1800
        onTriggered: root.level = null
    }
    // Asked for each time, because the popup has to come back when this widget is taken off the bar.
    readonly property bool levels: Shared.pillLevels
    onLevelsChanged: Shared.changeLook("levels " + levels)
    Component.onCompleted: Shared.changeLook("levels " + levels)
    Component.onDestruction: Shared.changeLook("levels false")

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
    Notify.Notification {
        id: focusDone
        componentName: "plasma_workspace"
        eventId: "notification"
        iconName: "hyaline-awake-symbolic"
        title: i18n("Focus session finished")
        text: i18n("Time for a short break.")
    }

    compactRepresentation: Pill {
        island: root
    }
    fullRepresentation: ControlCenter {
        island: root
    }
}
