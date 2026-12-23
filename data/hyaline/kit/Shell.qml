// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.plasma.plasma5support as P5Support

// Runs dev.sh now and then and hands over its lines as arrays of columns.
P5Support.DataSource {
    id: shell

    required property string mode
    property var args: []
    property int every: 60000
    property bool wanted: true
    property var lines: []
    property bool loaded: false
    property int failure: 0 // exit code of the last answer; older lines stay

    readonly property string command: {
        const file = decodeURIComponent(Qt.resolvedUrl("../dev.sh").toString().replace("file://", ""));
        return ["bash", file, mode, ...args].map(word => "'" + word.replace(/'/g, "'\\''") + "'").join(" ");
    }
    function refresh() {
        connectSource(command);
    }

    engine: "executable"
    onNewData: (source, data) => {
        disconnectSource(source);
        if (source !== command) { // asked before a setting changed
            return;
        }
        loaded = true;
        failure = data["exit code"];
        if (failure !== 0) {
            return;
        }
        const next = data.stdout.split("\n").filter(Boolean).map(l => l.split("\t"));
        if (JSON.stringify(next) !== JSON.stringify(lines)) { // unchanged data must not rebuild the rows
            lines = next;
        }
    }

    onCommandChanged: {
        lines = [];
        failure = 0;
        if (wanted) {
            refresh();
        }
    }
    readonly property Timer timer: Timer {
        interval: shell.failure ? Math.min(60000, shell.every) : shell.every // the network is often not up yet after login
        running: shell.wanted
        repeat: true
        triggeredOnStart: true
        onTriggered: shell.refresh()
    }
}
