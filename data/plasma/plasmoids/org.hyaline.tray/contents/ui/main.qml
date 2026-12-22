// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami
import org.kde.pipewire.monitor as Monitor
import org.kde.plasma.components as PC
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.plasma.private.clipboard as Klipper
import org.kde.plasma.private.systemtray as Tray
import org.kde.plasma.private.volume as Audio
import org.kde.plasma.workspace.keyboardlayout as Keyboard
import "../../../../../hyaline/kit"

PlasmoidItem {
    id: root

    readonly property var hidden: Array.from(Plasmoid.configuration.hidden)
    readonly property bool coloured: Plasmoid.configuration.colour
    readonly property int tuckedCount: Array.from({ length: known.count }, (_, i) => known.objectAt(i)).filter(a => a?.resting).length
    property bool unfolded: false
    property Item menuOwner: null // the cell whose menu is open
    property Item lastOwner: null
    property Item waiting: null // its menu is still being read

    preferredRepresentation: fullRepresentation

    function raise(service) {
        front.watch(service);
    }
    function justClosed(popup, cell) { // the press on the icon has already closed what it opened
        return lastOwner === cell && Date.now() - popup.closedAt < 250;
    }
    function openAppMenu(cell) {
        if (!justClosed(menu, cell)) {
            waiting = cell;
            apps.load(cell.service, cell.path);
        }
    }
    function show(cell, items) {
        if (!justClosed(menu, cell)) {
            waiting = null;
            menu.items = items;
            menu.title = cell.label;
            menu.openAt(cell);
            menuOwner = lastOwner = cell;
        }
    }
    function toggle(popup, cell) {
        if (!justClosed(popup, cell)) {
            lastOwner = cell;
            popup.visualParent = cell;
            popup.visible = true;
        }
    }
    function keyOf(model) { // every Electron app calls itself chrome_status_icon_1
        const name = model.ToolTipTitle || model.Title || "";
        return /^chrome_status_icon/.test(model.Id) || !model.Id ? "app:" + name.split(" ")[0] : model.Id;
    }
    function setHidden(key) {
        Plasmoid.configuration.hidden = hidden.includes(key) ? hidden.filter(k => k !== key) : [...hidden, key];
    }
    function choices() {
        const rows = [{ text: i18n("Show in the bar"), enabled: false }];
        for (let i = 0; i < known.count; ++i) {
            const a = known.objectAt(i);
            rows.push({ key: a.key, text: a.name, mark: "check", on: !hidden.includes(a.key), act: () => setHidden(a.key) });
        }
        return [...rows, { separator: true },
            { text: i18n("App icons in colour"), mark: "check", on: coloured, act: () => Plasmoid.configuration.colour = !coloured },
            { text: i18n("Clipboard history"), mark: "check", on: Plasmoid.configuration.clipboard, act: () => Plasmoid.configuration.clipboard = !Plasmoid.configuration.clipboard }];
    }

    Tray.StatusNotifierModel { id: icons }
    Instantiator {
        id: known
        model: icons
        QtObject {
            required property var model
            readonly property string key: root.keyOf(model)
            readonly property string name: model.ToolTipTitle || model.Title || model.Id
            readonly property bool resting: model.Status !== "NeedsAttention" && (model.Status === "Passive" || root.hidden.includes(key))
        }
    }
    Raise { id: front }
    Drives { id: drives }
    Klipper.HistoryModel { id: history }
    Klipper.KlipperInterface { id: klipper } // brings up Klipper itself: Meta+V, actions, D-Bus
    Keyboard.KeyboardLayout { id: layouts }
    Monitor.MediaMonitor {
        id: cameras
        role: Monitor.MediaRole.Camera
    }
    Audio.PulseObjectFilterModel { // volume meters and loopbacks are no recordings
        id: recorders
        filters: [{ role: "VirtualStream", value: false }]
        sourceModel: Audio.SourceOutputModel {}
    }

    MenuSource {
        id: apps
        open: root.menuOwner?.service !== undefined
        onReady: if (root.waiting) root.show(root.waiting, items)
        onItemsChanged: if (open && items.length > 0 && !root.waiting) menu.items = items
        onFailed: {
            root.waiting?.foreignMenu();
            root.waiting = null;
        }
    }
    GlassMenu {
        id: menu
        onEntered: item => {
            if (root.menuOwner?.service !== undefined) {
                apps.fill(item.key);
            }
        }
        onClosed: root.menuOwner = null
    }
    Clipboard {
        id: clipboard
        history: history
    }

    fullRepresentation: Row {
        id: bar

        Layout.preferredWidth: implicitWidth
        Layout.minimumWidth: implicitWidth
        Layout.fillHeight: true

        component Bead: TrayCell {
            id: bead
            property string glyph
            PlasmaCore.ToolTipArea {
                parent: bead
                anchors.fill: parent
                active: !bead.active
                mainText: bead.label
                textFormat: Text.PlainText
            }
            Glyph { anchors.fill: parent; name: bead.glyph; visible: name.length > 0 }
        }

        // Green while a camera runs and orange while something listens, as on a phone.
        Bead {
            id: watcher
            readonly property bool seen: cameras.runningCount > 0
            readonly property bool heard: recorders.count > 0
            visible: seen || heard
            implicitWidth: 18
            label: seen && heard ? i18n("Camera and microphone are in use") : seen ? i18n("The camera is in use") : i18n("The microphone is in use")
            onClicked: KCM.KCMLauncher.openSystemSettings("kcm_pulseaudio")
            Keys.onReturnPressed: KCM.KCMLauncher.openSystemSettings("kcm_pulseaudio")
            Rectangle {
                anchors.centerIn: parent
                width: 7
                height: 7
                radius: 3.5
                color: watcher.seen ? "#34d058" : "#ff9f0a"
            }
        }
        Item { // icons behind the arrow slide out of it
            height: parent.height
            width: root.unfolded ? tucked.width : 0 // stays visible when shut: a Row gives hidden icons no width
            clip: true
            Behavior on width {
                enabled: Shared.lively
                NumberAnimation { duration: 260; easing.type: Easing.OutBack; easing.overshoot: 0.8 }
            }
            Row {
                id: tucked
                height: parent.height
                anchors.right: parent.right
                HoverHandler { id: around }
                Repeater {
                    model: icons
                    TrayApp { tray: root; tucked: true }
                }
            }
        }
        Bead {
            id: arrow
            visible: known.count > 0
            implicitWidth: 22
            label: root.tuckedCount === 0 ? i18n("Choose icons") : root.unfolded ? i18n("Hide icons") : i18n("Show hidden icons")
            active: root.menuOwner === arrow
            onClicked: event => {
                if (event.button === Qt.RightButton || root.tuckedCount === 0) {
                    root.show(arrow, root.choices());
                } else {
                    root.unfolded = !root.unfolded;
                }
            }
            Keys.onReturnPressed: root.tuckedCount === 0 ? root.show(arrow, root.choices()) : root.unfolded = !root.unfolded
            Glyph {
                anchors.centerIn: parent
                size: 13
                name: "chevron-left"
                opacity: 0.8
                rotation: root.unfolded ? 180 : 0
                Behavior on rotation { NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutBack } }
            }
            Timer {
                interval: 8000
                running: root.unfolded && !around.hovered && root.menuOwner === null
                onTriggered: root.unfolded = false
            }
        }
        Repeater {
            model: icons
            TrayApp { tray: root }
        }
        Bead {
            id: stick
            visible: drives.list.length > 0
            glyph: "drive"
            label: drives.trouble || (drives.list.length === 1 ? drives.list[0].name : i18n("Removable drives"))
            active: root.menuOwner === stick
            onVisibleChanged: if (visible) hello.restart()
            onClicked: list()
            Keys.onReturnPressed: list()
            function list() {
                root.show(stick, drives.list.reduce((all, d) => [
                    ...(all.length > 0 ? [...all, { separator: true }] : []),
                    { text: d.name, hint: i18nc("drive size in gigabytes", "%1 GB", (d.size / 1e9).toFixed(d.size < 1e10 ? 1 : 0)), enabled: false },
                    { text: i18n("Open"), glyph: "folder", act: () => drives.open(d) },
                    { text: i18n("Eject"), glyph: "eject", act: () => drives.eject(d) }
                ], []));
            }
            SequentialAnimation { // hops once when a drive is plugged in
                id: hello
                running: false
                NumberAnimation { target: stick; property: "scale"; from: 0.2; to: 1.25; duration: Kirigami.Units.longDuration; easing.type: Easing.OutQuad }
                NumberAnimation { target: stick; property: "scale"; to: 1; duration: Kirigami.Units.longDuration; easing.type: Easing.OutBounce }
            }
        }
        Bead {
            id: paste
            visible: Plasmoid.configuration.clipboard
            glyph: "clipboard"
            label: i18n("Clipboard")
            active: clipboard.visible || root.menuOwner === paste
            onClicked: event => event.button === Qt.RightButton
                ? root.show(paste, [{ text: i18n("Clear history"), glyph: "trash", enabled: history.count > 0, act: () => history.clearHistory() },
                    { text: i18n("Clipboard settings…"), glyph: "settings", act: () => klipper.configure() },
                    { text: i18n("Hide this icon"), glyph: "close", act: () => Plasmoid.configuration.clipboard = false }])
                : root.toggle(clipboard, paste)
            Keys.onReturnPressed: root.toggle(clipboard, paste)
        }
        Bead {
            id: keys
            visible: layouts.layoutsList.length > 1
            implicitWidth: 30
            readonly property var now: layouts.layoutsList[layouts.layout]
            label: now?.longName ?? ""
            active: root.menuOwner === keys
            onClicked: event => event.button === Qt.RightButton
                ? root.show(keys, Array.from(layouts.layoutsList).map((l, n) => ({ text: l.longName, mark: "radio", on: n === layouts.layout, act: () => layouts.layout = n })))
                : layouts.switchToNextLayout()
            Keys.onReturnPressed: layouts.switchToNextLayout()
            property int turned: 0
            onWheel: wheel => { // a touchpad sends many small steps
                turned += wheel.angleDelta.y;
                if (Math.abs(turned) >= 120) {
                    turned > 0 ? layouts.switchToPreviousLayout() : layouts.switchToNextLayout();
                    turned = 0;
                }
            }
            PC.Label {
                anchors.centerIn: parent
                text: (keys.now?.displayName || keys.now?.shortName || "").toUpperCase()
                font.pixelSize: 11
                font.weight: Font.Bold
            }
        }
    }
}
