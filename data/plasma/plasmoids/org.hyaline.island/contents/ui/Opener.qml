// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.notificationmanager as Notifications
import org.kde.plasma.plasma5support as P5Support
import org.kde.taskmanager as TaskManager

// What a click on a notification opens: its own action, else the file it is about, else its app.
Item {
    id: opener

    required property var island
    property alias active: tasks.active // knows the open windows

    // `close` puts the notification away, `nothing` runs when there is nothing to open.
    function open(list, row, note, close, nothing) {
        if (note.hasDefaultAction) { // an app that is gone takes its actions along
            act(list, row, note);
            return;
        }
        const job = note.type === Notifications.Notifications.JobType;
        const done = !job || note.jobState === Notifications.Notifications.JobStateStopped && !note.jobError;
        const file = done ? String((job ? note.jobDetails?.effectiveDestUrl : (note.urls ?? [])[0]) ?? "") : "";
        const finish = found => {
            if (found) {
                close(); // first, the list goes away with the island
                island.expanded = false;
            } else {
                nothing();
            }
        };
        if (file) {
            Qt.openUrlExternally(file);
            finish(true);
        } else if (raise(note.desktopEntry)) {
            finish(true);
        } else {
            starter.start(note.desktopEntry, finish);
        }
    }
    function act(list, row, note, name) {
        const after = note.resident ? Notifications.Notifications.None : Notifications.Notifications.Close;
        name ? list.invokeAction(row, name, after) : list.invokeDefaultAction(row, after);
        island.expanded = false;
    }
    // The window of the app that was used last.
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
        return best >= 0;
    }

    Loader {
        id: tasks
        sourceComponent: TaskManager.TasksModel {
            groupMode: TaskManager.TasksModel.GroupDisabled
        }
    }
    P5Support.DataSource {
        id: starter
        property var waiting: ({})
        function start(entry, finish) {
            if (!/^[\w.-]+$/.test(entry ?? "")) { // it comes from the app and goes into a command
                finish(false);
                return;
            }
            const script = decodeURIComponent(Qt.resolvedUrl("../../../../../hyaline/app.sh").toString().replace("file://", ""));
            const command = "bash '" + script.replace(/'/g, "'\\''") + "' " + entry + " >/dev/null 2>&1";
            waiting[command] = finish;
            connectSource(command);
        }
        engine: "executable"
        onNewData: (source, data) => {
            disconnectSource(source);
            const finish = waiting[source];
            delete waiting[source];
            finish?.(data["exit code"] === 0);
        }
    }
}
