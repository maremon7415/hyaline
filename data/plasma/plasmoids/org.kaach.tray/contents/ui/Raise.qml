// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.plasma.workspace.dbus as DBus
import org.kde.taskmanager as TaskManager

// KWin does not let an app put itself in front without a token, and QML cannot make one. So for two seconds
// after the click, a window of that app that opens or asks for attention is brought forward from here.
Loader {
    id: raise

    property int pid: 0
    property real began: 0

    function watch(service) {
        active = false;
        const reply = DBus.SessionBus.asyncCall({ service: "org.freedesktop.DBus", path: "/org/freedesktop/DBus", iface: "org.freedesktop.DBus",
            member: "GetConnectionUnixProcessID", arguments: [service], signature: "(s)" });
        reply.finished.connect(() => {
            if (!reply.isError) {
                pid = Number(reply.value?.value ?? reply.value);
                began = Date.now();
                active = true;
                rest.restart();
            }
        });
    }

    active: false
    Timer {
        id: rest
        interval: 2000
        onTriggered: raise.active = false
    }
    sourceComponent: Item {
        TaskManager.TasksModel {
            id: windows
            groupMode: TaskManager.TasksModel.GroupDisabled
            sortMode: TaskManager.TasksModel.SortDisabled
        }
        Instantiator {
            model: windows
            delegate: QtObject {
                required property int index
                required property var model
                readonly property bool mine: model.IsWindow === true && model.AppPid === raise.pid
                readonly property bool wants: mine && model.IsDemandingAttention === true
                readonly property bool fresh: Date.now() - raise.began > 60
                onWantsChanged: if (wants) windows.requestActivate(windows.makeModelIndex(index))
                Component.onCompleted: if (mine && (wants || fresh)) windows.requestActivate(windows.makeModelIndex(index))
            }
        }
    }
}
