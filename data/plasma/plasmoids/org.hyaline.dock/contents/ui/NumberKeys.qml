// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.plasma.workspace.dbus as DBus
import "../../../../../hyaline/kit"

// Meta+1 to Meta+9 for the first nine apps. Plasma's own task bar brings these shortcuts and leaves them without an owner
// when it goes, so they are taken over under the same names: keys changed in System Settings stay changed.
DBus.SignalWatcher {
    id: keys

    required property var owner
    signal pressed(int slot)

    readonly property string prefix: "activate task manager entry "

    function ask(member, signature, values) {
        DBus.SessionBus.asyncCall({ service: "org.kde.kglobalaccel", path: "/kglobalaccel", iface: "org.kde.KGlobalAccel", member: member, signature: signature, arguments: values });
    }
    function each(act) {
        for (let n = 1; n <= 9; ++n) {
            act(["plasmashell", prefix + n, "plasmashell", i18nd("plasma_applet_org.kde.plasma.taskmanager", "Activate Task Manager Entry %1", n)], Qt.MetaModifier | Qt.Key_0 + n);
        }
    }

    service: "org.kde.kglobalaccel"
    path: "/component/plasmashell"
    iface: "org.kde.kglobalaccel.Component"
    function dbusglobalShortcutPressed(component, action, time) {
        if (action.value.startsWith(prefix)) {
            pressed(Number(action.value.slice(prefix.length)) - 1);
        }
    }
    function dbusglobalShortcutReleased() {} // without these the log fills with "no handler"
    function dbusglobalShortcutRepeated() {}

    Component.onCompleted: each((id, key) => {
        ask("doRegister", "(as)", [id]);
        ask("setShortcut", "(asaiu)", [id, [key], 8]); // the default
        ask("setShortcut", "(asaiu)", [id, [key], 2]); // in use from now on; a key that was saved before wins over this one
    })
    Component.onDestruction: {
        if (!Shared.docks.some(d => d !== owner)) { // unless another dock still needs them
            each(id => ask("setInactive", "(as)", [id]));
        }
    }
}
