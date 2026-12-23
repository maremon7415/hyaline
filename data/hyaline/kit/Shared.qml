// SPDX-License-Identifier: GPL-3.0-or-later
pragma Singleton
import QtCore
import QtQuick
import org.kde.ki18n
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

// One copy for the whole shell: weather is fetched once however many widgets show it.
Item {
    id: shared

    // ---- choices made in "Customize Hyaline" (org.hyaline.menu) ----
    property alias dockZoom: look.dockZoom
    property alias dockApps: look.dockApps
    property alias dockTrash: look.dockTrash
    property alias dockNames: look.dockNames
    property alias dockBadges: look.dockBadges
    property alias dockPreviews: look.dockPreviews
    property alias barMode: look.barMode
    property alias barWidth: look.barWidth
    property alias pillDate: look.pillDate
    property alias pillSeconds: look.pillSeconds
    property alias pillMedia: look.pillMedia
    property alias clockFormat: look.clockFormat
    property alias islandNotifications: look.islandNotifications
    property alias notificationSeconds: look.notificationSeconds
    property alias water: look.water
    property alias widgetCards: look.widgetCards
    property alias clockSeconds: look.clockSeconds
    property alias widgetMemory: look.widgetMemory
    property alias pillLevels: look.pillLevels
    property alias dockProgress: look.dockProgress
    property alias dockStack: look.dockStack
    property alias focusQuiet: look.focusQuiet
    property alias webSearch: look.webSearch
    property alias dockFill: look.dockFill
    property alias dockGap: look.dockGap
    property alias dockClick: look.dockClick
    property alias dockFrom: look.dockFrom
    property alias dockBounce: look.dockBounce
    property alias dockMark: look.dockMark
    property alias commitSource: look.commitSource
    property alias githubName: look.githubName
    property alias projectFolders: look.projectFolders
    property alias weekStart: look.weekStart
    property alias holidays: look.holidays
    property alias monitorHeat: look.monitorHeat
    property alias photoMinutes: look.photoMinutes
    readonly property bool lively: water && Kirigami.Units.longDuration > 1 // Plasma says 1, not 0, when animations are off
    property var docks: [] // every dock and island adds itself: there can be one on each screen
    property int islands: 0
    readonly property var dockPanel: docks.find(d => d.panel)?.panel ?? null // Customize Hyaline sets size and hiding on it
    property bool dockWanted: false // keep the dock in view
    property bool customizing: false // the "Customize Hyaline" window is open
    property var customizer: null // the menu in the bar, which owns that window
    readonly property var folders: projectFolders.split(",").map(f => f.trim()).filter(Boolean)
    readonly property int firstDay: weekStart >= 0 ? weekStart : Qt.locale().firstDayOfWeek % 7 // 0 = Sunday
    function resetLook() {
        Object.assign(look, { dockZoom: 1.6, dockApps: true, dockTrash: true, dockNames: true, dockBadges: true, dockPreviews: true, barMode: "auto", barWidth: 40, pillDate: true, pillSeconds: false, pillMedia: true,
            clockFormat: "", islandNotifications: true, notificationSeconds: 6, water: true, widgetCards: false, clockSeconds: true, pillLevels: true, dockProgress: true, dockStack: true, focusQuiet: true, webSearch: true,
            dockFill: 0.08, dockGap: 0.22, dockClick: "minimize", dockFrom: "all", dockBounce: true, dockMark: "dot", commitSource: "local", projectFolders: "", weekStart: -1, holidays: true, monitorHeat: true, photoMinutes: 5 });
    }

    // ---- hyaline/look.sh, for settings that belong to KDE ----
    function changeLook(words) {
        looks.connectSource("bash '" + decodeURIComponent(Qt.resolvedUrl("../look.sh").toString().replace("file://", "")).replace(/'/g, "'\\''") + "' " + words);
    }
    P5Support.DataSource {
        id: looks
        engine: "executable"
        onNewData: source => disconnectSource(source)
    }

    // ---- surfaces that fit both colour schemes. "text" is the text colour of the place they lie on. ----
    function ink(text, strength) { // a wash that lifts buttons and rows; dark ink stains more than white light
        return Qt.alpha(text, text.hslLightness > 0.5 ? strength : strength * 0.62);
    }
    function well(text, depth) { // something sunk: fields and tracks
        return text.hslLightness > 0.5 ? Qt.rgba(0, 0, 0, depth) : Qt.rgba(0.10, 0.13, 0.22, depth * 0.32);
    }
    function pane(text, depth) { // a card on top of the glass: smoke on dark glass, milk on light
        return text.hslLightness > 0.5 ? Qt.rgba(0.03, 0.04, 0.07, depth) : Qt.rgba(1, 1, 1, Math.min(0.92, depth * 1.55));
    }

    // ---- the accent colour can be any colour, and KDE makes it paler in a light scheme ----
    function luminance(c) {
        return 0.2126 * Math.pow(c.r, 2.2) + 0.7152 * Math.pow(c.g, 2.2) + 0.0722 * Math.pow(c.b, 2.2);
    }
    function over(fill) { // text on it: whichever reads better
        return luminance(fill) > 0.19 ? "#12141b" : "#ffffff";
    }
    function mark(accent, text) { // a small mark or symbol in it: dark enough to see on light glass
        if (text.hslLightness > 0.5 || luminance(accent) < 0.18) {
            return accent;
        }
        const full = accent.hsvSaturation < 0.15 ? accent : Qt.hsva(accent.hsvHue, Math.max(accent.hsvSaturation, 0.85), 1, 1);
        return Qt.darker(full, Math.max(1, Math.pow(luminance(full) / 0.18, 1 / 2.2)));
    }

    // The time as the user wants to read it.
    function time(date, seconds) {
        const plain = clockFormat === "24" ? "HH:mm" : clockFormat === "12" ? "h:mm AP" : Qt.locale().timeFormat(Locale.ShortFormat);
        return date.toLocaleTimeString(Qt.locale(), seconds ? plain.replace(/([^a-zA-Z])mm/, "$1mm$1ss") : plain);
    }

    // ---- weather, from open-meteo.com. Nothing is requested until a city is typed in. ----
    property alias city: store.city
    property var weather: null
    property string weatherError: ""
    property bool loading: false
    property double fetchedAt: 0
    property int ticket: 0 // goes up with every city change
    readonly property bool imperial: store.unit ? store.unit === "F" : Qt.locale().measurementSystem === Locale.ImperialUSSystem
    property alias unit: store.unit
    function setUnit(unit) {
        store.unit = unit;
        fetchedAt = 0;
        ticket++;
        loading = false;
        refresh();
    }

    property alias tasksJson: list.tasks
    readonly property var tasks: {
        try {
            return JSON.parse(list.tasks).filter(t => typeof t?.text === "string").map(t => ({ text: t.text, done: Boolean(t.done) }));
        } catch (e) {
            return [];
        }
    }
    function addTask(text) {
        list.tasks = JSON.stringify(tasks.concat({ text: text, done: false }));
    }
    function toggleTask(i) {
        list.tasks = JSON.stringify(tasks.map((t, n) => n === i ? { text: t.text, done: !t.done } : t));
    }
    function removeTask(i) {
        list.tasks = JSON.stringify(tasks.filter((t, n) => n !== i));
    }

    function setCity(name) {
        name = name.trim();
        if (name !== store.city) {
            store.city = name;
            store.latitude = NaN;
            weather = null;
        }
        weatherError = "";
        fetchedAt = 0;
        ticket++;
        loading = false;
        refresh();
    }
    Timer { // the network is often not up yet right after login or waking up
        id: again
        interval: 60000
        onTriggered: shared.refresh()
    }
    Timer { // a connection that died during sleep never answers
        interval: 30000
        running: shared.loading
        onTriggered: {
            shared.ticket++;
            shared.unanswered();
        }
    }
    function unanswered() {
        fail(ki18n.i18n("Weather is unavailable right now"));
        again.restart();
    }
    // Widgets call this when they become visible.
    function refresh() {
        if (!store.city || loading || Date.now() - fetchedAt < 20 * 60 * 1000) {
            return;
        }
        loading = true;
        if (Number.isFinite(store.latitude) && Number.isFinite(store.longitude)) {
            forecast();
            return;
        }
        get("https://geocoding-api.open-meteo.com/v1/search?count=1&name=" + encodeURIComponent(store.city), found => {
            const place = found?.results?.[0];
            if (!place) {
                fail(ki18n.i18n("No place called “%1”", store.city));
                return;
            }
            if (!(Math.abs(place.latitude) <= 90 && Math.abs(place.longitude) <= 180)) {
                fail(ki18n.i18n("Weather is unavailable right now"));
                return;
            }
            store.latitude = place.latitude;
            store.longitude = place.longitude;
            store.city = String(place.name || store.city).slice(0, 80);
            forecast();
        });
    }
    function forecast() {
        const asked = imperial;
        const units = asked ? "&temperature_unit=fahrenheit&wind_speed_unit=mph" : "";
        get("https://api.open-meteo.com/v1/forecast?latitude=" + store.latitude + "&longitude=" + store.longitude
            + "&current=temperature_2m,apparent_temperature,relative_humidity_2m,wind_speed_10m,weather_code,is_day"
            + "&hourly=temperature_2m,weather_code,is_day,precipitation_probability&daily=weather_code,temperature_2m_max,temperature_2m_min,sunrise,sunset"
            + "&timezone=auto&forecast_days=5&forecast_hours=6" + units, reply => {
                if (!complete(reply)) {
                    fail(ki18n.i18n("Weather is unavailable right now"));
                    return;
                }
                reply.imperial = asked; // the old figures keep their own unit until new ones arrive
                weather = reply;
                weatherError = "";
                fetchedAt = Date.now();
                loading = false;
            });
    }
    // The faces index these arrays directly, so a reply is used whole or not at all.
    function complete(reply) {
        const numbers = (table, keys, rows) => keys.every(k => rows === undefined ? Number.isFinite(table[k])
            : Array.isArray(table[k]) && table[k].length === rows && table[k].every(Number.isFinite));
        const rows = table => Array.isArray(table?.time) && table.time.every(t => /^\d{4}-\d\d-\d\d(T\d\d:\d\d)?$/.test(t)) ? table.time.length : 0;
        const hours = rows(reply?.hourly);
        const days = rows(reply?.daily);
        return hours > 0 && hours <= 6 && days > 0 && days <= 5 && Boolean(reply.current)
            && numbers(reply.current, ["temperature_2m", "apparent_temperature", "relative_humidity_2m", "wind_speed_10m", "weather_code", "is_day"])
            && numbers(reply.hourly, ["temperature_2m", "weather_code", "is_day"], hours)
            && numbers(reply.daily, ["weather_code", "temperature_2m_max", "temperature_2m_min"], days);
    }
    function get(url, done) {
        const mine = ticket;
        const request = new XMLHttpRequest();
        request.onreadystatechange = () => {
            // A reply for a city that was replaced meanwhile is dropped.
            if (request.readyState !== XMLHttpRequest.DONE || mine !== ticket) {
                return;
            }
            let reply = null;
            try {
                reply = request.status === 200 ? JSON.parse(request.responseText) : null;
            } catch (e) {
                // handled as no reply
            }
            if (reply) {
                done(reply);
            } else {
                unanswered();
            }
        };
        request.open("GET", url);
        request.send();
    }
    function fail(message) {
        weatherError = message;
        loading = false;
    }

    // The sun's next move, in the time of that place. Near the poles there may be none.
    function sun(reply) {
        const now = String(reply?.current?.time ?? "");
        const all = what => Array.isArray(reply?.daily?.[what]) ? reply.daily[what].map(at => ({ what: what, at: String(at) })) : [];
        const next = all("sunrise").concat(all("sunset")).filter(e => /^\d{4}-\d\d-\d\dT\d\d:\d\d$/.test(e.at) && e.at > now)
            .sort((a, b) => a.at < b.at ? -1 : 1)[0];
        if (!now || !next) {
            return "";
        }
        const text = time(new Date(2000, 0, 1, next.at.slice(11, 13), next.at.slice(14)), false);
        return next.what === "sunrise" ? ki18n.i18n("Sunrise %1", text) : ki18n.i18n("Sunset %1", text);
    }

    function glyph(code, day) {
        if (code === 0) return day ? "sun" : "nightlight";
        if (code <= 2) return day ? "cloud-sun" : "cloud-moon";
        if (code === 3) return "cloud";
        if (code <= 48) return "fog";
        if (code >= 95) return "storm";
        if ((code >= 71 && code <= 77) || code === 85 || code === 86) return "snow";
        return "rain";
    }
    function tint(code, day, ink) {
        const g = glyph(code, day), dark = ink.hslLightness > 0.5;
        return g === "sun" || g === "cloud-sun" || g === "storm" ? (dark ? "#ffc95c" : "#d98200") : g === "rain" || g === "snow" ? (dark ? "#7cc4ff" : "#1f7fd6") : ink;
    }
    function words(code) {
        if (code === 0) return ki18n.i18n("Clear");
        if (code <= 2) return ki18n.i18n("Partly cloudy");
        if (code === 3) return ki18n.i18n("Cloudy");
        if (code <= 48) return ki18n.i18n("Fog");
        if (code <= 57) return ki18n.i18n("Drizzle");
        if (code >= 95) return ki18n.i18n("Thunderstorm");
        if ((code >= 71 && code <= 77) || code === 85 || code === 86) return ki18n.i18n("Snow");
        return ki18n.i18n("Rain");
    }

    // A singleton lives outside every applet, so it brings its own i18n().
    KI18nContext { id: ki18n; translationDomain: "plasma_applet_org.hyaline.island" }
    // When a key is missing in the file, Qt also resets every key declared after it. So new ones go to the end of their
    // block, and the to-do list has a block of its own.
    Settings {
        id: look
        category: "Look"
        location: store.location
        property real dockZoom: 1.6 // size of the icon under the pointer, 1 is off
        property bool dockApps: true
        property bool dockTrash: true
        property bool dockNames: true
        property bool dockBadges: true // unread notifications as a number
        property bool dockPreviews: true // live pictures of the windows under the pointer
        property string barMode: "auto" // attached to the edge: "auto" under a maximized window, "touch" while one touches it, "attached" always, "float" never
        property int barWidth: 40 // of the floating bar, percent of the screen
        property bool pillDate: true
        property bool pillSeconds: false
        property bool pillMedia: true
        property string clockFormat: "" // "12" or "24"; empty follows the system region
        property bool islandNotifications: true
        property int notificationSeconds: 6
        property bool water: true
        property bool widgetCards: false
        property bool clockSeconds: true
        property string widgetMemory: "{}" // settings of desktop widgets that were switched off, by type
        property bool pillLevels: true // volume and brightness, instead of Plasma's popup
        property bool dockProgress: true // copies and downloads as a bar on the icon
        property bool dockStack: true // the newest downloads, beside the Trash
        property bool focusQuiet: true // Do Not Disturb while the focus timer runs
        property bool webSearch: true // the last row of the launcher's results
        property real dockFill: 0.08 // how dense the dock's glass is, 0 to 1; below 0 there is none, only icons
        property real dockGap: 0.22 // between two icons, in icon sizes
        property string dockClick: "minimize" // on the app in front: "minimize", "next" window or "none"
        property string dockFrom: "all" // open apps of "all" desktops, this "desktop" or this "screen"
        property bool dockBounce: true
        property string dockMark: "dot" // under open apps: "dot", "line" or "none"
        property string commitSource: "local" // or "github"
        property string githubName: "" // empty asks the gh command
        property string projectFolders: "" // separated by commas, empty for the usual ones
        property int weekStart: -1 // 0 is Sunday; -1 follows the system region
        property bool holidays: true
        property bool monitorHeat: true
        property int photoMinutes: 5
    }
    Settings {
        id: store
        category: "Shared"
        location: StandardPaths.writableLocation(StandardPaths.GenericConfigLocation) + "/hyalinerc"
        property string city: ""
        property double latitude: NaN
        property double longitude: NaN
        property string unit: "" // "C" or "F"; empty follows the system region
    }
    Settings {
        id: list
        category: "Shared"
        location: store.location
        property string tasks: "[]"
    }
}
