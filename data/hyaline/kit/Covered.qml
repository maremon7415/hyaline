// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.plasma.plasmoid
import org.kde.taskmanager as TaskManager

// Says when a maximized or fullscreen window hides the desktop. Widgets below it stop ticking: Plasma still calls them visible.
QtObject {
    id: covered

    property int count: 0
    readonly property bool yes: count > 0

    readonly property TaskManager.VirtualDesktopInfo desktops: TaskManager.VirtualDesktopInfo {}
    readonly property TaskManager.ActivityInfo activities: TaskManager.ActivityInfo {}
    readonly property Instantiator windows: Instantiator {
        model: TaskManager.TasksModel {
            filterByCurrentVirtualDesktop: true
            filterByActivity: true
            filterByScreen: true
            filterMinimized: true
            filterHidden: true
            screenGeometry: Plasmoid.containment.screenGeometry
            virtualDesktop: covered.desktops.currentDesktop
            activity: covered.activities.currentActivity
            groupMode: TaskManager.TasksModel.GroupDisabled
        }
        delegate: QtObject {
            required property var model
            readonly property bool full: Boolean(model.IsMaximized || model.IsFullScreen)
            onFullChanged: covered.count += full ? 1 : -1
            Component.onDestruction: if (full) covered.count--
        }
    }
}
