// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Effects
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.workspace.dbus as DBus

// An app that put an icon in the tray (StatusNotifierItem).
TrayCell {
    id: app

    required property var model
    required property var tray
    property bool tucked: false // this row holds the ones behind the arrow

    readonly property string key: tray.keyOf(model)
    readonly property string source: model.DataEngineSource
    readonly property string service: source.slice(0, source.indexOf("/"))
    readonly property string path: source.slice(source.indexOf("/"))
    readonly property bool calls: model.Status === "NeedsAttention"
    readonly property bool hiddenByUser: tray.hidden.includes(key)
    readonly property bool resting: !calls && (hiddenByUser || model.Status === "Passive")

    label: model.ToolTipTitle || model.Title || model.Id
    active: tray.menuOwner === app
    visible: tucked === resting && model.effectiveStatus !== 0

    // Names and calls of org.kde.StatusNotifierItem.
    function ask(member, args, signature, wrong) {
        const reply = DBus.SessionBus.asyncCall({ service: service, path: path, iface: "org.kde.StatusNotifierItem", member: member, arguments: args, signature: signature });
        reply.finished.connect(() => reply.isError && wrong && wrong());
    }
    function spot() {
        const p = app.mapToGlobal(0, app.height);
        return [new DBus.int32(Math.round(p.x)), new DBus.int32(Math.round(p.y))];
    }
    function openMenu() {
        tray.openAppMenu(app);
    }
    function foreignMenu() { // no menu we can read, so the app has to draw its own
        ask("ContextMenu", spot(), "(ii)");
    }
    function use() {
        if (model.ItemIsMenu) {
            openMenu();
            return;
        }
        tray.raise(service);
        ask("Activate", spot(), "(ii)", openMenu);
    }

    onClicked: event => {
        if (event.button === Qt.MiddleButton) {
            ask("SecondaryActivate", spot(), "(ii)");
        } else if (event.button === Qt.RightButton) {
            openMenu();
        } else {
            use();
        }
    }
    onWheel: wheel => {
        if (wheel.angleDelta.y !== 0) {
            ask("Scroll", [new DBus.int32(wheel.angleDelta.y), "vertical"], "(is)");
        }
    }
    activeFocusOnTab: !tucked || tray.unfolded
    Keys.onReturnPressed: use()
    Keys.onMenuPressed: openMenu()

    PlasmaCore.ToolTipArea {
        parent: app
        anchors.fill: parent
        active: tray.menuOwner === null
        mainText: app.label
        subText: app.model.ToolTipSubTitle ?? ""
        textFormat: Text.PlainText
    }

    Kirigami.Icon {
        id: picture
        anchors.fill: parent
        source: app.calls ? app.model.AttentionIcon || app.model.AttentionIconName || app.model.decoration : app.model.decoration
        animated: false
        roundToIconSize: false
        visible: !effect.visible
        color: Kirigami.Theme.textColor
        readonly property bool plain: /-symbolic$/.test(app.model.IconName ?? "")
        isMask: plain
    }
    // Every app draws in its own style. In one light tone they read as a set; the colours come back under the pointer.
    MultiEffect {
        id: effect
        anchors.fill: parent
        source: picture
        visible: !picture.plain && !app.tray.coloured
        saturation: app.containsMouse || app.active || app.calls ? 0 : -1
        contrast: app.containsMouse || app.active || app.calls ? 0 : -0.45
        brightness: app.containsMouse || app.active || app.calls ? 0 : 0.27
        Behavior on saturation { NumberAnimation { duration: Kirigami.Units.shortDuration } }
        Behavior on contrast { NumberAnimation { duration: Kirigami.Units.shortDuration } }
        Behavior on brightness { NumberAnimation { duration: Kirigami.Units.shortDuration } }
    }
    Rectangle { // wants attention
        visible: app.calls
        anchors { right: parent.right; top: parent.top; margins: -2 }
        width: 7
        height: 7
        radius: 3.5
        color: Kirigami.Theme.negativeTextColor
    }
}
