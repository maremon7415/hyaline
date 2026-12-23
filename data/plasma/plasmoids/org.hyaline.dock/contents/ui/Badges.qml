// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.notificationmanager as Notifications
import "../../../../../hyaline/kit"

// Unread notifications per app, the numbers on the dock icons, and how far its copies and downloads are. Opening the app, or the list in the island, counts as reading.
// shortcut: a number only the app itself knows (Unity launcher signal) is not shown, QML in Plasma 6.8 cannot catch that signal.
Item {
    id: badges

    property string active: "" // the app in front
    property var counts: ({}) // by desktop file name
    property var jobs: ({}) // how much is done, 0 to 1, by desktop file name
    property var seen: ({})

    function plain(id) {
        return (id ?? "").replace(/[.]desktop$/, "");
    }
    function of(id) {
        return Shared.dockBadges && settings.badgesInTaskManager ? counts[plain(id)] ?? 0 : 0;
    }
    function progressOf(id) {
        return Shared.dockProgress ? jobs[plain(id)] ?? -1 : -1;
    }
    function recount() {
        if (active) {
            seen[active] = Date.now();
        }
        const roles = Notifications.Notifications;
        const read = Number(news.lastRead) || 0;
        const next = {}, share = {}, running = {};
        for (let i = 0; i < news.count; ++i) {
            const get = role => news.data(news.index(i, 0), role);
            const app = plain(get(roles.DesktopEntryRole));
            if (get(roles.TypeRole) === roles.JobType) {
                if (app && get(roles.JobStateRole) !== roles.JobStateStopped) {
                    running[app] = (running[app] ?? 0) + 1;
                    share[app] = (share[app] ?? 0) + get(roles.PercentageRole) / 100;
                }
                continue;
            }
            const when = Number(get(roles.UpdatedRole)) || Number(get(roles.CreatedRole)) || 0;
            if (app && !get(roles.ReadRole) && when > Math.max(read, seen[app] ?? 0)) {
                next[app] = (next[app] ?? 0) + 1;
            }
        }
        if (JSON.stringify(next) !== JSON.stringify(counts)) {
            counts = next;
        }
        for (const app in share) {
            share[app] /= running[app];
        }
        if (JSON.stringify(share) !== JSON.stringify(jobs)) {
            jobs = share;
        }
    }

    onActiveChanged: recount()

    Notifications.Settings { id: settings }
    Notifications.Notifications {
        id: news
        showExpired: true
        showDismissed: false
        showAddedDuringInhibition: true
        showJobs: true
        groupMode: Notifications.Notifications.GroupDisabled
        blacklistedDesktopEntries: settings.badgeBlacklistedApplications
        onCountChanged: Qt.callLater(badges.recount)
        onDataChanged: Qt.callLater(badges.recount)
        onLastReadChanged: Qt.callLater(badges.recount)
    }
}
