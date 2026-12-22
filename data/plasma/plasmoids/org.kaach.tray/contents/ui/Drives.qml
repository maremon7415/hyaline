// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.plasma.workspace.dbus as DBus

// USB sticks, cards and phones that can be taken out, from UDisks.
Item {
    id: drives

    property var list: [] // { path, drive, name, size, mounted }
    property string trouble
    readonly property string root: "org.freedesktop.UDisks2"

    function call(path, iface, member, args, signature, done, wrong) {
        const reply = DBus.SystemBus.asyncCall({ service: root, path: path, iface: iface, member: member, arguments: args, signature: signature });
        reply.finished.connect(() => reply.isError ? wrong?.(reply.error.message) : done?.(reply.values));
    }
    function plain(v) {
        return v !== null && typeof v === "object" && v.value !== undefined ? plain(v.value) : v;
    }
    function text(bytes) { // file names come as bytes with a zero at the end
        const codes = Array.from(plain(bytes) ?? []).map(plain).filter(c => c > 0);
        try {
            return decodeURIComponent(codes.map(c => "%" + c.toString(16).padStart(2, "0")).join(""));
        } catch (e) {
            return "";
        }
    }
    function refresh(then) {
        call("/org/freedesktop/UDisks2", "org.freedesktop.DBus.ObjectManager", "GetManagedObjects", [], "()", values => {
            const all = plain(values[0]);
            const found = [];
            for (const path in all) {
                const files = plain(all[path])[root + ".Filesystem"];
                const block = plain(plain(all[path])[root + ".Block"] ?? null);
                const drive = block ? plain(plain(all[plain(block.Drive)] ?? {})[root + ".Drive"] ?? null) : null;
                if (!files || !drive || plain(block.HintIgnore) || plain(block.HintSystem) || !(plain(drive.Removable) || plain(drive.Ejectable))) {
                    continue;
                }
                found.push({
                    path: path,
                    drive: plain(block.Drive),
                    canEject: plain(drive.Ejectable) === true,
                    canPowerOff: plain(drive.CanPowerOff) === true,
                    name: plain(block.IdLabel) || [plain(drive.Vendor), plain(drive.Model)].join(" ").trim() || i18n("Removable drive"),
                    size: Number(plain(block.Size)),
                    mounted: text(Array.from(plain(plain(files).MountPoints) ?? [])[0])
                });
            }
            list = found;
            then?.();
        });
    }
    function open(d) {
        if (d.mounted) {
            Qt.openUrlExternally("file://" + encodeURI(d.mounted));
        } else {
            call(d.path, root + ".Filesystem", "Mount", [{}], "(a{sv})", values => {
                refresh(); // UDisks does not announce a mount as a new drive
                Qt.openUrlExternally("file://" + encodeURI(plain(values[0])));
            }, say);
        }
    }
    function eject(d) {
        trouble = "";
        refresh(() => leave(d)); // it may have been mounted elsewhere meanwhile
    }
    // Every partition of the drive has to go before the drive may.
    function leave(d) {
        const mounted = list.filter(o => o.drive === d.drive && o.mounted);
        const off = () => d.canPowerOff ? call(d.drive, root + ".Drive", "PowerOff", [{}], "(a{sv})", null, say)
            : d.canEject ? call(d.drive, root + ".Drive", "Eject", [{}], "(a{sv})", null, say) : undefined;
        const next = () => {
            const o = mounted.shift();
            if (o) {
                call(o.path, root + ".Filesystem", "Unmount", [{}], "(a{sv})", next, say);
            } else {
                refresh();
                off();
            }
        };
        next();
    }
    function say(message) {
        trouble = /busy/i.test(message) ? i18n("Still in use. Close its files and try again.") : message;
    }

    Component.onCompleted: refresh()
    Timer { // UDisks sends a burst of signals for one stick
        id: soon
        interval: 250
        onTriggered: drives.refresh()
    }
    DBus.SignalWatcher {
        busType: DBus.BusType.System
        service: drives.root
        path: "/org/freedesktop/UDisks2"
        iface: "org.freedesktop.DBus.ObjectManager"
        function dbusInterfacesAdded(path, interfaces) { drives.trouble = ""; soon.restart(); }
        function dbusInterfacesRemoved(path, interfaces) { soon.restart(); }
    }
}
