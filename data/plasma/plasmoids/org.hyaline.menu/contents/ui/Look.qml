// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.plasma.plasma5support as P5Support

// Settings that belong to KDE itself, read and written by hyaline/look.sh. Changes show here at once and are applied
// one batch after the other, so dragging a slider never starts two writers.
P5Support.DataSource {
    id: look

    readonly property var defaults: ({
        mode: "dark", wallpaper: false, accent: "#4f9dff", look: "Hyaline", blur: 6, refraction: 14, saturation: 1.12,
        left: "", right: "IAX", radius: 18, opening: "spring", speed: 1, pointer: 24,
        topleft: "overview", topright: "none", bottomleft: "none", bottomright: "none"
    })
    property var now: defaults
    property var waiting: ({})
    property bool busy: false
    readonly property string script: "bash '" + decodeURIComponent(Qt.resolvedUrl("../../../../../hyaline/look.sh").toString().replace("file://", "")).replace(/'/g, "'\\''") + "' "

    function load() {
        connectSource(script + "read");
    }
    function set(changes) {
        now = Object.assign({}, now, changes);
        Object.assign(waiting, changes);
        if (!busy && !soon.running) {
            soon.start();
        }
    }
    function parse(text) {
        const next = Object.assign({}, defaults);
        text.split("\n").filter(Boolean).forEach(l => {
            const [key, value] = l.split("\t");
            if (key === "accent") {
                const rgb = value.split(",");
                next.accent = (rgb.length >= 3 ? Qt.rgba(rgb[0] / 255, rgb[1] / 255, rgb[2] / 255, 1) : Qt.color(value || defaults.accent)).toString();
            } else {
                next[key] = typeof defaults[key] === "number" ? Number(value) : typeof defaults[key] === "boolean" ? value === "true" : value;
            }
        });
        now = Object.assign(next, waiting);
    }

    engine: "executable"
    onNewData: (source, data) => {
        disconnectSource(source);
        if (source.endsWith("read")) {
            parse(data.stdout);
            return;
        }
        busy = false;
        if (Object.keys(waiting).length > 0) {
            soon.start();
        }
    }

    readonly property Timer soon: Timer {
        interval: 120
        onTriggered: {
            const words = Object.entries(look.waiting).map(([key, value]) => key + " '" + value + "'");
            look.waiting = {};
            look.busy = true;
            look.connectSource(look.script + "set " + words.join(" "));
        }
    }
}
