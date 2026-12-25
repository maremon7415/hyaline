// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml
import QtQuick
import org.kde.plasma.private.brightnesscontrolplugin as Brightness
import org.kde.plasma.private.volume as Audio

// Volume, and the brightness of the screen the bar is on: for the strips beside the pill (LevelStrip).
Item {
    id: levels

    property string held: "" // "volume" or "brightness" while the pointer rests on its strip
    property string turned: "" // the same for a moment after the wheel
    readonly property string kind: held || turned

    readonly property var sink: Audio.PreferredDevice.sink
    readonly property int volume: sink ? Math.round(sink.volume * 100 / 65536) : 0

    property var lights: []
    readonly property var light: {
        const internal = /^(eDP|LVDS|DSI)/.test(Screen.name);
        const alike = lights.filter(l => l.isInternal === internal);
        return alike.find(l => l.label.includes(Screen.model)) ?? alike[0] ?? lights[0] ?? null;
    }
    property real aim: 0 // a monitor answers late, so the next step starts from what was asked for
    readonly property real bright: !light ? 0 : settling.running ? aim : light.brightness / Math.max(1, light.maxBrightness)

    readonly property var reading: { // as in main.qml's `level`
        if (kind === "volume") {
            const glyph = !sink || sink.muted ? "volume-muted" : volume === 0 ? "volume-0" : volume < 50 ? "volume-1" : "volume-2";
            return { icon: "hyaline-" + glyph + "-symbolic", share: sink ? volume / 100 : -1, text: sink ? i18n("%1%", volume) : i18n("No sound output") };
        }
        if (kind === "brightness") {
            return { icon: "hyaline-sun-symbolic", share: light ? bright : -1, text: light ? i18n("%1%", Math.round(bright * 100)) : i18n("No brightness control") };
        }
        return null;
    }

    function turn(which, steps) { // in steps of the wheel; a touchpad sends many small ones
        turned = which;
        rest.restart();
        if (which === "volume" && sink) {
            const now = sink.volume;
            if (steps > 0) {
                sink.muted = false;
            }
            sink.volume = Math.round(Math.max(0, Math.min(Math.max(65536, now), now + steps * 65536 * 0.05))); // never below what is set, if that is over 100 %
        } else if (which === "brightness" && light) {
            aim = Math.max(0.01, Math.min(1, bright + steps * 0.05));
            settling.restart();
            screens.setBrightness(light.displayName, Math.round(aim * light.maxBrightness));
        }
    }

    Timer {
        id: rest
        interval: 1800
        onTriggered: levels.turned = ""
    }
    Timer {
        id: settling
        interval: 1000
    }
    Brightness.ScreenBrightnessControl {
        id: screens
        isSilent: true // the pill shows it already
    }
    Instantiator {
        model: screens.displays
        delegate: QtObject {
            required property string displayName
            required property string label
            required property bool isInternal
            required property int brightness
            required property int maxBrightness
        }
        onObjectAdded: (index, object) => levels.lights = levels.lights.concat(object)
        onObjectRemoved: (index, object) => levels.lights = levels.lights.filter(l => l !== object)
    }
}
