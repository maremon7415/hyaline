// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.kirigami as Kirigami
import "../../../../../hyaline/kit"

Item {
    id: strip

    required property var dock
    required property var wave
    property bool stage: false // the moving copy, drawn above the panel

    function iconAt(slot) {
        return slot === dock.launcherSlot ? launcher : slot === dock.trashSlot ? trash : slot === dock.stackSlot ? stack : apps.itemAt(slot);
    }

    component Entry: DockIcon {
        id: entry
        property string label

        row: strip
        activeFocusOnTab: !strip.stage
        Accessible.ignored: strip.stage
        Accessible.role: Accessible.Button
        Accessible.description: progress >= 0 ? i18nc("progress of a copy or download", "%1% done", Math.round(progress * 100)) : ""
        Accessible.name: badge > 0 ? i18ncp("app name, unread notifications", "%2, %1 new notification", "%2, %1 new notifications", badge, label) : label
        Accessible.focusable: true
        Accessible.onPressAction: dock.activate(slot, 0)
        onActiveFocusChanged: dock.focusSlot = activeFocus ? slot : dock.focusSlot === slot ? -1 : dock.focusSlot
        Keys.onPressed: event => {
            switch (event.key) {
            case Qt.Key_Return:
            case Qt.Key_Enter:
            case Qt.Key_Space:
                dock.activate(slot, event.modifiers);
                focus = false;
                break;
            case Qt.Key_Menu:
                dock.openMenu(slot);
                break;
            case Qt.Key_Left:
            case Qt.Key_Right:
                nextItemInFocusChain(event.key === Qt.Key_Right).forceActiveFocus(Qt.TabFocusReason);
                break;
            default:
                return;
            }
            event.accepted = true;
        }
    }

    Entry {
        id: launcher
        slot: strip.dock.launcherSlot
        visible: Shared.dockApps
        label: i18n("Apps")
        source: "hyaline-apps"
    }
    Repeater {
        id: apps
        model: strip.dock.tasks
        delegate: Entry {
            required property var model
            required property int index
            slot: index
            // the shell's own windows all come as "Plasma"
            readonly property bool customize: Shared.customizing && /plasmashell/.test(model.AppId)
            label: customize ? i18n("Customize Hyaline") : model.AppName || model.display
            source: customize ? "hyaline-customize" : model.decoration
            running: model.IsWindow || model.IsGroupParent
            starting: model.IsStartup
            attention: model.IsDemandingAttention
            badge: strip.dock.badges.of(model.AppId)
            progress: strip.dock.badges.progressOf(model.AppId)
        }
    }
    Rectangle {
        visible: Shared.dockStack || Shared.dockTrash
        x: Math.round(strip.wave.c[strip.dock.geo.apps] - width / 2)
        y: strip.dock.ground - strip.dock.iconSize * 0.92
        width: 1
        height: Math.round(strip.dock.iconSize * 0.84)
        color: Kirigami.Theme.textColor
        opacity: 0.22
    }
    Entry {
        id: stack
        slot: strip.dock.stackSlot
        visible: Shared.dockStack
        label: i18n("Downloads")
        source: "folder-downloads"
    }
    Entry {
        id: trash
        slot: strip.dock.trashSlot
        visible: Shared.dockTrash
        label: strip.dock.trashLabel
        source: strip.dock.trashFull ? "user-trash-full" : "user-trash"
    }
}
