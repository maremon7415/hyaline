// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.plasma.workspace.dbus as DBus

// Reads the menu an app offers over D-Bus (com.canonical.dbusmenu) into plain objects for GlassMenu.
Item {
    id: source

    property string service
    property string path
    property bool open: false
    property var items: []
    signal ready
    signal failed

    readonly property string iface: "com.canonical.dbusmenu"
    property int ticket: 0

    function load(newService, item) {
        service = newService;
        items = [];
        const mine = ++ticket;
        late.restart();
        const reply = DBus.SessionBus.asyncCall({ service: service, path: item, iface: "org.freedesktop.DBus.Properties", member: "Get",
            arguments: ["org.kde.StatusNotifierItem", "Menu"], signature: "(ss)" });
        reply.finished.connect(() => {
            if (mine === ticket) {
                path = reply.isError ? "" : String(plain(reply.value));
                path.length > 1 && path !== "/NO_DBUSMENU" ? wake(mine) : giveUp();
            }
        });
    }
    function wake(mine) {
        // Many apps fill their menu only when told that it is about to show. Older ones do not know the call.
        const next = () => mine === ticket && read(true);
        call("AboutToShow", [new DBus.int32(0)], "(i)", next, next);
    }
    function read(first) {
        const mine = ticket;
        call("GetLayout", [new DBus.int32(0), new DBus.int32(-1), []], "(iias)", values => {
            if (mine !== ticket) {
                return; // another icon was clicked meanwhile
            }
            const list = rows(values[1]?.[2]);
            if (list.length > 0) {
                late.stop();
                items = list;
                if (first) {
                    ready();
                }
            } else if (first) {
                giveUp();
            }
        }, () => mine === ticket && first && giveUp());
    }
    function giveUp() {
        late.stop();
        ticket++;
        failed();
    }
    // A submenu that is filled on demand.
    function fill(id) {
        call("AboutToShow", [new DBus.int32(id)], "(i)", () => read(false), () => {});
    }
    function send(id, event) {
        call("Event", [new DBus.int32(id), event, new DBus.variant(""), new DBus.uint32(0)], "(isvu)", () => {}, () => {});
    }
    function call(member, args, signature, done, wrong) {
        const reply = DBus.SessionBus.asyncCall({ service: service, path: path, iface: iface, member: member, arguments: args, signature: signature });
        reply.finished.connect(() => reply.isError ? wrong() : done(reply.values));
    }

    // D-Bus values arrive wrapped, one { value } per level.
    function plain(v) {
        return v !== null && typeof v === "object" && v.value !== undefined ? plain(v.value) : v;
    }
    function rows(nodes) {
        const list = Array.from(plain(nodes) ?? []).map(row).filter(i => i);
        // Hidden rows can leave separators at the ends or in pairs.
        return list.filter((i, n) => !i.separator || n > 0 && n < list.length - 1 && !list[n - 1].separator);
    }
    function row(node) {
        const [idBox, props, kids] = plain(node);
        const id = plain(idBox);
        const get = (name, fallback) => props[name] === undefined ? fallback : plain(props[name]);
        if (get("visible", true) === false) {
            return null;
        }
        if (get("type", "") === "separator") {
            return { key: id, separator: true };
        }
        const toggle = get("toggle-type", "");
        const picture = get("icon-name", "") ? "" : png(get("icon-data", null));
        return {
            key: id,
            text: String(get("label", "")).replace(/_(.)/g, "$1"), // "_Quit" underlines the Q, "__" is one underscore
            hint: keys(get("shortcut", null)),
            enabled: get("enabled", true) !== false,
            icon: get("icon-name", "") || picture,
            mark: toggle === "checkmark" ? "check" : toggle === "radio" ? "radio" : undefined,
            on: get("toggle-state", 0) === 1,
            children: get("children-display", "") === "submenu" ? rows(kids) : undefined,
            act: () => send(id, "clicked")
        };
    }
    function keys(shortcut) {
        const names = { Control: "Ctrl", Super: "Meta", space: "Space" };
        const first = shortcut?.[0];
        return first ? Array.from(plain(first)).map(k => String(plain(k))).map(k => names[k] ?? (k.length === 1 ? k.toUpperCase() : k)).join("+") : "";
    }
    function png(bytes) {
        const data = bytes ? Array.from(bytes).map(plain) : [];
        if (data.length === 0 || data.length > 65536) {
            return "";
        }
        const abc = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
        let text = "";
        for (let i = 0; i < data.length; i += 3) {
            const n = data[i] << 16 | (data[i + 1] ?? 0) << 8 | (data[i + 2] ?? 0);
            text += abc[n >> 18] + abc[n >> 12 & 63] + (i + 1 < data.length ? abc[n >> 6 & 63] : "=") + (i + 2 < data.length ? abc[n & 63] : "=");
        }
        return "data:image/png;base64," + text;
    }

    Timer { // an app that hangs must not leave the click without an answer
        id: late
        interval: 1500
        onTriggered: source.giveUp()
    }
    Timer { // several changes arrive together
        id: again
        interval: 30
        onTriggered: source.read(false)
    }
    DBus.SignalWatcher {
        enabled: source.open && source.service !== ""
        busType: DBus.BusType.Session
        service: source.service
        path: source.path
        iface: source.iface
        function dbusLayoutUpdated(revision, parent) { again.restart(); }
        function dbusItemsPropertiesUpdated(updated, removed) { again.restart(); }
    }
}
