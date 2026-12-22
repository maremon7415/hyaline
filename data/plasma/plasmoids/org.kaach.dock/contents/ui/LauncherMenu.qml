// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.plasma.extras as PlasmaExtras

PlasmaExtras.Menu {
    id: menu

    required property var dock
    required property var source
    required property int row
    required property string app // "applications:name.desktop", empty for anything that is not an app
    property var actions: []

    readonly property bool pinned: app !== "" && dock.tasks.launcherPosition(app) >= 0

    placement: PlasmaExtras.Menu.BottomPosedLeftAlignedPopup
    onStatusChanged: if (status === PlasmaExtras.Menu.Closed) destroy()
    Component.onCompleted: Array.from(actions).filter(a => a.actionId === "_kicker_jumpListAction" || a.actionId === "manageApplication").forEach(a => {
        const item = entry.createObject(menu, { text: a.text.replace(/&/g, "&&"), icon: a.icon });
        item.clicked.connect(() => {
            source.trigger(row, a.actionId, a.actionArgument);
            dock.closeLauncher();
        });
        menu.addMenuItem(item);
    })

    readonly property Component entry: Component {
        PlasmaExtras.MenuItem {}
    }

    PlasmaExtras.MenuItem {
        text: i18n("Open")
        icon: "document-open"
        onClicked: {
            menu.source.trigger(menu.row, "", null);
            menu.dock.closeLauncher();
        }
    }
    PlasmaExtras.MenuItem {
        text: i18n("Keep in Dock")
        checkable: true
        checked: menu.pinned
        visible: menu.app.startsWith("applications:")
        onClicked: menu.pinned ? menu.dock.tasks.requestRemoveLauncher(menu.app) : menu.dock.tasks.requestAddLauncher(menu.app)
    }
}
