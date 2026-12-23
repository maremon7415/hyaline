// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml
import QtQuick
import org.kde.plasma.private.kicker as Kicker
import "../../../../../hyaline/kit"

GlassMenu {
    id: menu

    required property var dock
    required property int slot

    readonly property var roles: dock.roles
    readonly property var task: dock.tasks.makePersistentModelIndex(slot)

    function get(role) {
        return dock.tasks.data(task, role);
    }
    // The menu is gone a moment after a click, so the actions hold on to all they need.
    function build() {
        const tasks = dock.tasks, host = dock, at = task, row = slot, source = app;
        const grouped = get(roles.IsGroupParent) === true;
        const windows = grouped ? [...Array(tasks.rowCount(at)).keys()].map(i => tasks.makePersistentModelIndex(row, i)) : get(roles.IsWindow) ? [at] : [];
        const launcher = get(roles.LauncherUrlWithoutIcon) ?? "";
        const pinned = tasks.launcherPosition(launcher) >= 0;

        // Kicker resolves an app the way the launcher menu does, jump list included.
        app.favorites = [launcher.toString()];
        const jumps = Array.from(found.objectAt(0)?.actionList ?? []).filter(a => a.actionId === "_kicker_jumpListAction");

        const parts = [
            windows.map(w => ({ text: tasks.data(w, Qt.DisplayRole), mark: "check", on: tasks.data(w, roles.IsActive) === true, act: () => tasks.requestActivate(w) })),
            [
                windows.length === 0 ? { text: i18n("Open"), glyph: "window", act: () => host.activate(row, 0) }
                    : get(roles.CanLaunchNewInstance) === true ? { text: i18n("New Window"), glyph: "plus", act: () => host.newInstance(row) } : null,
                ...jumps.map(a => ({ text: a.text, icon: a.icon, act: () => source.trigger(0, a.actionId, a.actionArgument) }))
            ],
            launcher.toString() === "" ? [] : [
                { text: i18n("Keep in Dock"), glyph: pinned ? undefined : "pin", mark: pinned ? "check" : undefined, on: pinned,
                    act: () => pinned ? tasks.requestRemoveLauncher(launcher) : tasks.requestAddLauncher(launcher) }
            ],
            windows.length === 0 ? [] : [
                { text: get(roles.IsMinimized) ? i18n("Restore") : i18n("Minimize"), glyph: "down", enabled: get(roles.IsMinimizable) === true, act: () => tasks.requestToggleMinimized(at) },
                { text: grouped ? i18n("Close All Windows") : i18n("Close"), glyph: "close", danger: true, enabled: get(roles.IsClosable) === true, act: () => tasks.requestClose(at) }
            ],
            Shared.customizer ? [{ text: i18n("Customize Dock…"), glyph: "palette", act: () => Shared.customizer.customize("DockPage.qml") }] : []
        ].map(p => p.filter(i => i)).filter(p => p.length > 0);
        return parts.reduce((all, p) => all.length > 0 ? [...all, { separator: true }, ...p] : p, []);
    }

    popupDirection: Qt.TopEdge
    Component.onCompleted: items = build()
    onClosed: dock.menuGone(menu)

    readonly property Kicker.SimpleFavoritesModel app: Kicker.SimpleFavoritesModel {}
    readonly property Instantiator found: Instantiator {
        model: menu.app
        QtObject {
            required property var actionList
        }
    }
}
