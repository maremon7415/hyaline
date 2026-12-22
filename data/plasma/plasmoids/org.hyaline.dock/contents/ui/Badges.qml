// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.notificationmanager as Notifications
import "../../../../../hyaline/kit"

// Unread notifications per app, the numbers on the dock icons. Opening the app, or the list in the island, counts as reading.
// shortcut: a number only the app itself knows (Unity launcher signal) is not shown, QML in Plasma 6.8 cannot catch that signal.
Item {
    id: badges

    property string active: "" // the app in front
    property var counts: ({}) // by desktop file name
    property var seen: ({})

    function plain(id) {
        return (id ?? "").replace(/[.]desktop$/, "");
    }
    function of(id) {
        return Shared.dockBadges && settings.badgesInTaskManager ? counts[plain(id)] ?? 0 : 0;
    }
    function recount() {
        if (active) {
            seen[active] = Date.now();
        }
        const roles = Notifications.Notifications;
        const read = Number(news.lastRead) || 0;
        const next = {};
        for (let i = 0; i < news.count; ++i) {
            const get = role => news.data(news.index(i, 0), role);
            const app = plain(get(roles.DesktopEntryRole));
            const when = Number(get(roles.UpdatedRole)) || Number(get(roles.CreatedRole)) || 0;
            if (app && get(roles.TypeRole) === roles.NotificationType && !get(roles.ReadRole) && when > Math.max(read, seen[app] ?? 0)) {
                next[app] = (next[app] ?? 0) + 1;
            }
        }
        if (JSON.stringify(next) !== JSON.stringify(counts)) {
            counts = next;
        }
    }

    onActiveChanged: recount()

    Notifications.Settings { id: settings }
    Notifications.Notifications {
        id: news
        showExpired: true
        showDismissed: false
        showAddedDuringInhibition: true
        showJobs: false
        groupMode: Notifications.Notifications.GroupDisabled
        blacklistedDesktopEntries: settings.badgeBlacklistedApplications
        onCountChanged: Qt.callLater(badges.recount)
        onDataChanged: Qt.callLater(badges.recount)
        onLastReadChanged: Qt.callLater(badges.recount)
    }
}
