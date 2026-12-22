// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.plasma.plasma5support as P5Support

// Runs dev.sh now and then and hands over its lines as arrays of columns.
P5Support.DataSource {
    id: shell

    required property string mode
    property int every: 60000
    property bool wanted: true
    property var lines: []
    property bool loaded: false

    readonly property string command: {
        const file = decodeURIComponent(Qt.resolvedUrl("../dev.sh").toString().replace("file://", ""));
        return "bash '" + file.replace(/'/g, "'\\''") + "' " + mode;
    }
    function refresh() {
        connectSource(command);
    }

    engine: "executable"
    onNewData: (source, data) => {
        disconnectSource(source);
        const next = data.stdout.split("\n").filter(Boolean).map(l => l.split("\t"));
        if (JSON.stringify(next) !== JSON.stringify(lines)) { // unchanged data must not rebuild the rows
            lines = next;
        }
        loaded = true;
    }

    readonly property Timer timer: Timer {
        interval: shell.every
        running: shell.wanted
        repeat: true
        triggeredOnStart: true
        onTriggered: shell.refresh()
    }
}
