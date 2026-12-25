// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.layershell as LayerShell
import org.kde.pipewire as PipeWire
import org.kde.plasma.components as PC
import org.kde.plasma.core as PlasmaCore
import org.kde.taskmanager as TaskManager
import "../../../../../hyaline/kit"

// Live pictures of an app's windows, over its icon. The streams run only while this is open.
PlasmaCore.Window {
    id: sheet

    required property var dock

    property int slot: -1 // whose windows; -1 is closed
    property string app: ""
    property var windows: [] // { id, task, shape }
    property int tick: 0 // titles have changed
    readonly property bool hovered: over.hovered
    readonly property int most: 8 // the menu of the icon lists them all
    readonly property int gap: 10
    readonly property int tall: { // smaller when they would not fit the screen
        const wide = windows.reduce((sum, w) => sum + w.shape, 0);
        return Math.min(136, Math.floor((dock.Screen.width * 0.9 - gap * (windows.length + 1)) / Math.max(1, wide)));
    }

    function show(which) {
        app = dock.get(dock.index(which), dock.roles.AppId);
        slot = which;
        windows = collect();
    }
    function hide() {
        slot = -1;
        windows = []; // ends the streams
    }
    function collect() {
        const tasks = dock.tasks, count = tasks.rowCount(dock.index(slot));
        const found = count > 0 ? [...Array(Math.min(count, most)).keys()].map(i => tasks.makePersistentModelIndex(slot, i)) : [tasks.makePersistentModelIndex(slot)];
        return found.map(task => {
            const area = tasks.data(task, dock.roles.Geometry);
            return {
                task: task, id: tasks.data(task, dock.roles.WinIdList)?.[0] ?? "",
                shape: area?.height > 0 ? Math.max(0.8, Math.min(1.9, area.width / area.height)) : 1.5
            };
        }).filter(w => w.id !== "");
    }
    function refresh() {
        if (slot < 0) {
            return;
        }
        const next = dock.get(dock.index(slot), dock.roles.AppId) === app ? collect() : [];
        if (next.length === 0) {
            hide();
        } else if (next.map(w => w.id).join() !== windows.map(w => w.id).join()) {
            windows = next; // only then, or a new title would restart every stream
        } else {
            ++tick;
        }
    }

    LayerShell.Window.scope: "dock" // KWin does not animate it
    LayerShell.Window.screen: dock.panel?.screenToFollow ?? null
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.anchors: LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorBottom
    LayerShell.Window.margins.left: left
    LayerShell.Window.margins.bottom: below
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone
    // Never moves the window, but a Plasma window has no `screen` and Qt derives it from this.
    x: dock.Screen.virtualX + left
    y: dock.Screen.virtualY + 40

    // In steps of 4, which are whole pixels at every quarter scale.
    readonly property int left: {
        const centre = dock.stage.left + dock.stage.side + (dock.home.c[slot] ?? 0);
        return Math.round(Math.max(8, Math.min(dock.Screen.width - width - 8, centre - width / 2)) / 4) * 4;
    }
    readonly property int below: Math.ceil((dock.stage.below + dock.height - dock.ground + dock.iconSize * dock.geo.peak + 8) / 4) * 4
    onLeftChanged: update() // a layer surface moves with its next frame
    onBelowChanged: update()
    width: Math.ceil((row.width + 2 * gap + leftPadding + rightPadding) / 4) * 4
    height: Math.ceil((row.height + 2 * gap + topPadding + bottomPadding) / 4) * 4
    readonly property bool wanted: slot >= 0 && windows.length > 0
    visible: wanted
    LayerShell.Window.onScreenChanged: if (visible) visible = false // as the stage of the dock
    onVisibleChanged: {
        if (!visible) {
            Qt.callLater(() => sheet.visible = Qt.binding(() => sheet.wanted));
        }
    }

    Connections {
        target: sheet.dock.tasks
        enabled: sheet.slot >= 0
        function onDataChanged() { Qt.callLater(sheet.refresh); }
        function onRowsInserted() { Qt.callLater(sheet.refresh); }
        function onRowsRemoved() { Qt.callLater(sheet.refresh); }
    }

    mainItem: Item {
        width: sheet.width - sheet.leftPadding - sheet.rightPadding
        height: sheet.height - sheet.topPadding - sheet.bottomPadding

        HoverHandler { id: over }
        Row {
            id: row
            anchors.centerIn: parent
            spacing: sheet.gap

            Repeater {
                model: sheet.windows
                MouseArea {
                    id: card

                    required property var modelData
                    readonly property var task: modelData.task
                    readonly property string title: { sheet.tick; return sheet.dock.get(task, Qt.DisplayRole) ?? ""; }
                    readonly property bool minimized: { sheet.tick; return sheet.dock.get(task, sheet.dock.roles.IsMinimized) === true; }
                    readonly property bool closable: { sheet.tick; return sheet.dock.get(task, sheet.dock.roles.IsClosable) === true; }

                    width: Math.max(120, Math.round(sheet.tall * modelData.shape))
                    height: sheet.tall + 26
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                    Accessible.role: Accessible.Button
                    Accessible.name: title
                    Accessible.onPressAction: raise()
                    onClicked: event => event.button === Qt.MiddleButton ? sheet.dock.tasks.requestClose(task) : raise()

                    function raise() {
                        if (minimized) {
                            sheet.dock.tasks.requestToggleMinimized(task);
                        }
                        sheet.dock.tasks.requestActivate(task);
                        sheet.hide();
                    }

                    Rectangle {
                        width: parent.width
                        height: sheet.tall
                        radius: 10
                        color: Shared.well(Kirigami.Theme.textColor, 0.22)
                        border.width: card.containsMouse ? 2 : 1
                        border.color: card.containsMouse ? Kirigami.Theme.highlightColor : Shared.ink(Kirigami.Theme.textColor, 0.14)

                        Kirigami.Icon { // until the first frame, and for a minimized window, which draws none
                            anchors.centerIn: parent
                            width: 48
                            height: 48
                            visible: !stream.ready
                            source: sheet.dock.get(card.task, Qt.DecorationRole)
                            fallback: "application-x-executable"
                        }
                        PipeWire.PipeWireSourceItem {
                            id: stream
                            anchors.fill: parent
                            anchors.margins: 4
                            nodeId: request.nodeId
                            visible: !card.minimized // a hidden one never starts, so do not wait for `ready` here
                            TaskManager.ScreencastingRequest {
                                id: request
                                uuid: card.minimized ? "" : card.modelData.id
                            }
                        }
                        GlyphButton {
                            anchors { top: parent.top; right: parent.right; margins: 6 }
                            size: 24
                            glyph: "close"
                            text: i18n("Close window")
                            tint: Qt.alpha(Kirigami.Theme.backgroundColor, 0.85)
                            hoverTint: Kirigami.Theme.negativeTextColor
                            visible: card.closable && (card.containsMouse || hovered)
                            onClicked: sheet.dock.tasks.requestClose(card.task)
                        }
                    }
                    PC.Label {
                        anchors { bottom: parent.bottom; left: parent.left; right: parent.right; leftMargin: 4; rightMargin: 4 }
                        height: 20
                        text: card.title
                        textFormat: Text.PlainText
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                        font.pixelSize: 12
                    }
                }
            }
        }
    }
}
