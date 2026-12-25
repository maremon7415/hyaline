// SPDX-License-Identifier: GPL-3.0-or-later
import Qt.labs.folderlistmodel
import QtCore
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.ksvg as KSvg
import org.kde.layershell as LayerShell
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5Support
import org.kde.plasma.plasmoid
import org.kde.plasma.workspace.dbus as DBus
import org.kde.taskmanager as TaskManager
import "../../../../../hyaline/kit"
import "wave.js" as Wave

// shortcut: a horizontal dock at the bottom edge only, teach IconRow a second axis if side docks are wanted.
PlasmoidItem {
    id: dock

    readonly property alias tasks: tasks
    readonly property alias badges: badges
    readonly property alias stage: stage
    readonly property var roles: TaskManager.AbstractTasksModel
    readonly property bool animated: Kirigami.Units.longDuration > 1 // Plasma says 1, not 0, when animations are off

    // Shrinks when the row would not fit the screen.
    readonly property int iconSize: {
        const wanted = Math.round(height * 0.75);
        const fits = Screen.width * 0.94 / (tasks.count + 3) / (1.02 + Shared.dockGap);
        return Math.max(16, Math.min(wanted, fits));
    }
    readonly property int ground: Math.round((height + iconSize) / 2) - 2
    readonly property var geo: ({
        apps: tasks.count, icon: iconSize, line: 1, launcher: Shared.dockApps, stack: Shared.dockStack, trash: Shared.dockTrash,
        // a wave larger than usual needs wider gaps to take its room from
        gap: Math.round(iconSize * (Shared.dockGap + Math.max(0, Shared.dockZoom - 1.6) * 0.33)),
        peak: Shared.dockZoom, tight: 0, spill: 6
    })
    readonly property var home: Wave.rest(geo)
    // Slots after the apps; the one right after them is the line.
    readonly property int stackSlot: geo.apps + 1
    readonly property int trashSlot: geo.apps + 2
    readonly property int launcherSlot: geo.apps + 3

    // The wave. `pointer` is where the pointer is; `source` the point of the resting row found there.
    property real pointer: 0
    readonly property bool dragging: dragSlot >= 0
    readonly property bool pointed: mouse.containsMouse || dragging || drop.containsDrag
    readonly property bool engaged: !menu && (!sheetOpen || drop.containsDrag) && (pointed || focusSlot >= 0) // a file may be dragged here out of a sheet
    property real strength: engaged && live ? 1 : 0
    readonly property real source: pointed || focusSlot < 0 ? Wave.source(geo, home, pointer, strength) : home.c[focusSlot]
    readonly property var wave: Wave.layout(geo, home, source, strength)
    readonly property int hotSlot: engaged ? Wave.nearest(geo, home, source) : -1

    property int focusSlot: -1
    property int dragSlot: -1
    property bool reordering: false // slots change under the icons, not the other way round
    property int pressedSlot: -1
    property var menu: null
    property int menuSlot: -1
    property real menuClosedAt: 0
    property bool launcherOpen: false
    property bool stackOpen: false
    readonly property bool sheetOpen: launcherOpen || stackOpen
    property int closedSlot: -1 // whose sheet the press on the dock has just closed

    // Pictures of an app's windows: after a short rest on its icon, until the pointer has left both.
    readonly property bool previewing: (previews.item?.slot ?? -1) >= 0
    readonly property int lookedAt: Shared.dockPreviews && engaged && mouse.containsMouse && !dragging && pressedSlot < 0
        && hotSlot < geo.apps && hotSlot !== spent && resting.iconAt(hotSlot)?.running ? hotSlot : -1
    property int spent: -1 // clicked, so no pictures until the pointer has moved on
    onHotSlotChanged: if (hotSlot !== spent) spent = -1
    onLookedAtChanged: lookAgain()
    function lookAgain() {
        peek.interval = !previewing ? 450 : lookedAt >= 0 ? 120 : 260;
        peek.restart();
    }

    // The stage is a window of its own, mapped only while something moves.
    property int lifts: 0
    readonly property bool wanted: engaged || present && (strength !== 0 || lifts > 0)
    property bool raised: false
    // A panel does not say when it is hidden, so tell from what makes it hide: icons must not jump over an empty edge.
    readonly property int hiding: panel?.visibilityMode ?? 0 // 1: always, 2: from windows
    readonly property bool shown: engaged || sheetOpen || previewing || Shared.dockWanted || tasks.anyTaskDemandsAttention || !(hiding === 1 || hiding === 2 && touching.count > 0)
    property bool present: true
    readonly property var panel: Window.window
    property bool live: false // the stage has a frame on screen, the panel can stop drawing its icons

    readonly property string stackFolder: StandardPaths.writableLocation(StandardPaths.DownloadLocation)
    property string trashLabel: i18n("Trash")
    readonly property bool trashFull: trashFiles.known && trashFiles.count > 0

    signal hop(int slot)

    function index(slot) {
        return tasks.makeModelIndex(slot);
    }
    function get(index, role) {
        return tasks.data(index, role);
    }
    function labelOf(slot) {
        return resting.iconAt(slot)?.label ?? "";
    }
    function windowsOf(slot) {
        const list = [];
        for (let i = 0; i < tasks.rowCount(index(slot)); ++i) {
            list.push(tasks.makeModelIndex(slot, i));
        }
        return list;
    }

    function activate(slot, modifiers) {
        if (slot === launcherSlot) {
            toggleLauncher();
        } else if (slot === stackSlot) {
            pile.active = true; // built on first use, then kept
            pile.item.open();
        } else if (slot === trashSlot) {
            Qt.openUrlExternally("trash:/");
        } else if (slot < geo.apps) {
            const task = index(slot); // for an app with several windows, all of them
            if (modifiers & Qt.ShiftModifier) {
                newInstance(slot);
            } else if (get(task, roles.IsActive)) {
                if (Shared.dockClick === "minimize") {
                    tasks.requestToggleMinimized(task);
                } else if (Shared.dockClick === "next") {
                    cycle(slot, 1);
                }
            } else {
                if (get(task, roles.IsLauncher)) {
                    hop(slot);
                } else if (get(task, roles.IsMinimized)) {
                    tasks.requestToggleMinimized(task);
                }
                tasks.requestActivate(get(task, roles.IsGroupParent) ? lastUsed(slot) : task);
            }
        }
    }
    function toggleLauncher() {
        if (launcherOpen) {
            closeLauncher();
        } else {
            sheet.asynchronous = false; // finishes at once when it is still being built
            sheet.active = true;
            sheet.item.open();
        }
    }
    function closeLauncher() {
        if (sheet.item) {
            sheet.item.visible = false;
        }
    }
    function closeSheets() {
        closeLauncher();
        if (pile.item) {
            pile.item.visible = false;
        }
    }
    function newInstance(slot) {
        if (slot < geo.apps && get(index(slot), roles.CanLaunchNewInstance)) {
            hop(slot);
            tasks.requestNewInstance(index(slot));
        }
    }
    function lastUsed(slot) {
        const age = w => Number(get(w, roles.LastActivated) ?? 0);
        return windowsOf(slot).reduce((a, b) => age(b) > age(a) ? b : a);
    }
    // The wheel goes through the windows of one app.
    function cycle(slot, step) {
        const windows = slot >= 0 && slot < geo.apps ? windowsOf(slot) : [];
        if (windows.length > 0) {
            const active = windows.findIndex(w => get(w, roles.IsActive));
            tasks.requestActivate(active >= 0 ? windows[(active + step + windows.length) % windows.length] : lastUsed(slot));
        }
    }

    function openMenu(slot) {
        if (Date.now() - menuClosedAt < 250 && menuSlot === slot) {
            return; // this press has just closed it
        }
        menuSlot = slot;
        previews.item?.hide();
        menu = (slot === trashSlot ? trashMenu : slot === stackSlot ? stackMenu : appMenu).createObject(dock, { dock: dock, slot: slot });
        menu.openAt(resting.iconAt(slot));
    }
    function menuGone(which) {
        if (menu === which) { // another one may be open already
            menu = null;
        }
        menuClosedAt = Date.now();
        which.destroy(1000); // the chosen action still runs in it
    }

    function confirmEmpty() {
        emptyDialog.createObject(dock, { visualParent: resting.iconAt(trashSlot) }).visible = true;
    }

    function run(command) {
        shell.connectSource(command);
    }
    function quoted(urls) {
        return urls.map(u => "'" + u.toString().replace(/'/g, "'\\''") + "'").join(" ");
    }
    function trash(urls) {
        const files = urls.filter(u => u.toString().startsWith("file:"));
        if (files.length > 0) {
            run("kioclient move " + quoted(files) + " trash:/");
        }
    }
    function reveal(url) {
        DBus.SessionBus.asyncCall({ service: "org.freedesktop.FileManager1", path: "/org/freedesktop/FileManager1", iface: "org.freedesktop.FileManager1",
            member: "ShowItems", signature: "(ass)", arguments: [[url.toString()], ""] });
    }
    function dropped(urls, slot) {
        if (slot === trashSlot) {
            trash(urls);
        } else if (slot === stackSlot) { // a copy, except of what is there already
            const files = urls.filter(u => u.toString().replace(/[/][^/]*$/, "") !== stackFolder.toString());
            if (files.length > 0) {
                run("kioclient copy " + quoted(files.concat(stackFolder)));
            }
        } else if (urls.every(u => /\.desktop$/.test(u))) {
            urls.forEach(u => tasks.requestAddLauncher(u));
        } else if (slot < geo.apps) {
            tasks.requestOpenUrls(index(slot), urls);
        }
    }

    function adopt() { // hands the tint to Plasma's Panel.qml, as kit/BarShape.qml does for the bar
        let found = parent;
        while (found && found.floatingTranslucentItemOffset === undefined) {
            found = found.parent;
        }
        tint.parent = found?.containment?.parent ?? null;
    }

    // Panels are placed by the compositor, so ask where the row is each time it matters.
    function place() {
        const at = resting.mapToGlobal(0, 0);
        stage.left = Math.round(at.x) - stage.side - Screen.virtualX;
        stage.below = Screen.virtualY + Screen.height - Math.round(at.y + resting.height);
    }
    function publish() {
        for (let i = 0; i < geo.apps; ++i) {
            const item = resting.iconAt(i);
            if (item?.running) {
                tasks.requestPublishDelegateGeometry(index(i), Qt.rect(0, 0, 0, 0), item);
            }
        }
    }

    preferredRepresentation: fullRepresentation
    toolTipMainText: ""
    toolTipSubText: ""
    Plasmoid.constraintHints: Plasmoid.CanFillArea
    Plasmoid.contextualActions: [CustomizeAction { page: "DockPage.qml" }]
    // Never AcceptingInputStatus: Plasma then gives the first icon keyboard focus, which can close the launcher and leaves the wave standing.
    Plasmoid.status: tasks.anyTaskDemandsAttention || Shared.dockWanted || sheetOpen || previewing ? PlasmaCore.Types.NeedsAttentionStatus : PlasmaCore.Types.PassiveStatus
    activationTogglesExpanded: false // the Meta key opens the launcher below
    Layout.preferredWidth: home.width + 2 * geo.spill
    Layout.minimumWidth: Layout.preferredWidth
    Layout.maximumWidth: Layout.preferredWidth
    Layout.fillHeight: true

    Behavior on strength {
        enabled: dock.animated
        SpringAnimation { spring: 5; damping: 0.38; epsilon: 0.002 }
    }

    onWantedChanged: {
        if (wanted) {
            lower.stop();
            place();
            live = raised; // still mapped from a moment ago
            raised = true;
        } else {
            live = false;
            lower.restart();
        }
    }
    onHomeChanged: settle.restart()
    Component.onCompleted: {
        Shared.docks = Shared.docks.concat(dock);
        Qt.callLater(adopt); // the panel view adopts its containment after the applets exist
    }
    Component.onDestruction: Shared.docks = Shared.docks.filter(d => d !== dock)
    onShownChanged: if (shown) present = true

    Connections {
        target: Plasmoid
        function onActivated() { dock.toggleLauncher(); }
    }
    Loader {
        id: sheet
        readonly property var owner: dock
        active: false
        asynchronous: true
        sourceComponent: Launcher {
            dock: sheet.owner
            visualParent: sheet.owner
        }
    }
    Timer { // built in small steps once the login rush is over, so the first press of Meta is as quick as the next
        interval: 8000
        running: true
        onTriggered: sheet.active = true
    }
    Loader {
        id: pile
        readonly property var owner: dock
        active: false
        sourceComponent: Stack {
            dock: pile.owner
            visualParent: resting.iconAt(pile.owner.stackSlot)
        }
    }

    Loader {
        id: previews
        readonly property var owner: dock
        active: false
        sourceComponent: Preview {
            dock: previews.owner
            onHoveredChanged: previews.owner.lookAgain()
        }
    }
    Timer {
        id: peek
        onTriggered: {
            if (dock.lookedAt >= 0) {
                previews.active = true; // built on first use, then kept
                dock.place();
                previews.item.show(dock.lookedAt);
            } else if (previews.item && !previews.item.hovered) {
                previews.item.hide();
            }
        }
    }
    NumberKeys {
        owner: dock
        onPressed: slot => {
            if (slot < geo.apps && Shared.dockPanel === dock.panel) { // one dock answers when there are several
                // again and again: through all windows of the app
                if (get(index(slot), roles.IsActive) && windowsOf(slot).length > 1) {
                    cycle(slot, 1);
                } else {
                    activate(slot, 0);
                }
            }
        }
    }
    Badges {
        id: badges
        active: plain(tasks.activeTask.valid ? tasks.data(tasks.activeTask, dock.roles.AppId) : "")
    }

    Connections {
        target: dock.panel
        function onXChanged() { dock.place(); }
        function onYChanged() { dock.place(); }
        function onWidthChanged() { dock.place(); }
        function onHeightChanged() { dock.place(); }
    }
    Timer { // the panel waits a moment before it hides
        interval: 400
        running: !dock.shown
        onTriggered: dock.present = false
    }

    Timer {
        id: lower // the panel has to show its icons again before the stage goes
        interval: 80
        onTriggered: dock.raised = false
    }
    Timer {
        id: settle // window geometry follows a new width a little later
        interval: 400
        onTriggered: dock.publish()
    }

    TaskManager.TasksModel {
        id: tasks
        screenGeometry: Plasmoid.containment.screenGeometry
        activity: activities.currentActivity
        virtualDesktop: desktops.currentDesktop
        filterByActivity: true
        filterByVirtualDesktop: Shared.dockFrom !== "all"
        filterByScreen: Shared.dockFrom === "screen"
        groupMode: TaskManager.TasksModel.GroupApplications
        sortMode: TaskManager.TasksModel.SortManual
        hideActivatedLaunchers: true
        launchInPlace: true
        separateLaunchers: true
        onLauncherListChanged: Plasmoid.configuration.launchers = launcherList
        Component.onCompleted: launcherList = Plasmoid.configuration.launchers
        onDataChanged: settle.restart()
    }
    TaskManager.TasksModel {
        id: touching
        groupMode: TaskManager.TasksModel.GroupDisabled
        activity: activities.currentActivity
        virtualDesktop: desktops.currentDesktop
        filterByActivity: true
        filterByVirtualDesktop: true
        filterMinimized: true
        filterHidden: true
        filterByRegion: TaskManager.RegionFilterMode.Intersect
        regionGeometry: dock.panel ? Qt.rect(dock.panel.x, dock.panel.y, dock.panel.width, dock.panel.height) : Qt.rect(0, 0, 0, 0)
    }
    TaskManager.ActivityInfo { id: activities }
    TaskManager.VirtualDesktopInfo { id: desktops }
    Connections {
        target: Plasmoid.configuration
        function onLaunchersChanged() {
            tasks.launcherList = Plasmoid.configuration.launchers;
        }
    }

    // shortcut: sees the home trash only, use KIO's trash:/ listing if trashes on other disks must count.
    FolderListModel {
        id: trashFiles
        property bool known: false // without the folder the model would list another one
        showHidden: true
        showDirs: true
    }
    P5Support.DataSource {
        engine: "executable"
        connectedSources: ["t=\"${XDG_DATA_HOME:-$HOME/.local/share}/Trash\"; mkdir -p -m 700 \"$t\" \"$t/files\" \"$t/info\""]
        onNewData: source => {
            disconnectSource(source);
            trashFiles.folder = StandardPaths.writableLocation(StandardPaths.GenericDataLocation) + "/Trash/files";
            trashFiles.known = true;
        }
    }
    P5Support.DataSource {
        id: shell
        engine: "executable"
        onNewData: source => disconnectSource(source)
    }

    IconRow {
        id: resting
        dock: dock
        wave: dock.home
        x: Math.round((dock.width - width) / 2)
        width: dock.home.width
        height: dock.height
        opacity: dock.live ? 0 : 1
        onXChanged: dock.place()
    }

    MouseArea {
        id: mouse
        property int grabbed: -1
        property real grabX: 0
        // The menu swallows the release; without this the area stays pressed and hovered for good.
        function letGo() {
            visible = false;
            visible = true;
        }

        anchors.fill: parent
        anchors.bottomMargin: -12 // down to the screen edge, across the gap under the floating panel
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        onPositionChanged: event => {
            dock.pointer = event.x - resting.x;
            if (dock.dragging) {
                const to = dock.hotSlot === dock.launcherSlot ? 0 : Math.min(dock.hotSlot, tasks.count - 1);
                const from = dock.dragSlot;
                if (to !== from) {
                    dock.reordering = true;
                    if (tasks.move(from, to)) {
                        dock.dragSlot = to;
                    }
                    dock.reordering = false;
                }
            } else if (pressedButtons & Qt.LeftButton && grabbed >= 0 && grabbed < tasks.count && Math.abs(event.x - grabX) > dock.iconSize * 0.4) { // a hasty click may slip a little
                dock.dragSlot = grabbed;
                dock.pressedSlot = -1;
            }
        }
        onEntered: dock.pointer = mouseX - resting.x
        onPressed: event => {
            dock.pointer = event.x - resting.x;
            grabbed = Wave.nearest(dock.geo, dock.home, dock.source); // hotSlot is -1 under an open menu
            grabX = event.x;
            dock.spent = grabbed;
            previews.item?.hide();
            if (event.button === Qt.RightButton) {
                if (grabbed === dock.geo.apps || grabbed === dock.launcherSlot) {
                    event.accepted = false; // the line and the launcher: the panel's own menu
                } else {
                    dock.openMenu(grabbed);
                    Qt.callLater(letGo);
                }
            } else if (dock.menu) {
                grabbed = -1; // this click only closes the menu
            } else {
                dock.pressedSlot = grabbed;
                dock.closedSlot = dock.launcherOpen ? dock.launcherSlot : dock.stackOpen ? dock.stackSlot : -1;
            }
        }
        onReleased: event => {
            dock.pressedSlot = -1;
            if (dock.dragging) {
                dock.dragSlot = -1;
                tasks.syncLaunchers();
            } else if (grabbed < 0 || !containsMouse) {
                return;
            } else if (event.button === Qt.LeftButton) {
                dock.closeSheets();
                if (grabbed !== dock.closedSlot) {
                    dock.activate(grabbed, event.modifiers);
                }
            } else if (event.button === Qt.MiddleButton) {
                dock.newInstance(grabbed);
            }
        }
        property int turned: 0
        onWheel: event => {
            turned += event.angleDelta.y;
            if (Math.abs(turned) >= 120) {
                dock.cycle(dock.hotSlot, turned > 0 ? -1 : 1);
                turned = 0;
            }
        }
        onCanceled: {
            dock.pressedSlot = -1;
            dock.dragSlot = -1;
        }
    }
    DropArea {
        id: drop
        anchors.fill: parent
        onPositionChanged: drag => dock.pointer = drag.x - resting.x
        onDropped: event => {
            if (event.hasUrls) {
                dock.dropped(event.urls, dock.hotSlot);
                event.accept(Qt.CopyAction);
            }
        }
    }

    // The panel's own background is bare glass: blur and a lit rim. How dense it looks is laid on top, behind the icons.
    KSvg.FrameSvgItem {
        id: tint
        anchors.fill: parent
        z: -1
        visible: Shared.dockFill > 0
        opacity: usedPrefix ? Math.min(1, Shared.dockFill) : 0 // another Plasma theme brings its own panel
        imagePath: "widgets/panel-background"
        prefix: [Shared.dockFill < 1 ? "smoke" : "slab"]
    }
    Binding {
        target: Plasmoid.containment
        property: "backgroundHints"
        value: PlasmaCore.Types.NoBackground
        when: Shared.dockFill < 0
    }

    // A panel window is only as tall as the panel, so the wave is drawn in a second one on top of it.
    // It takes no input and is unmapped at rest. The "dock" scope keeps KWin from animating it.
    Window {
        id: stage

        readonly property int side: 160 // room for a long name over the first or last icon
        property int left: 0
        property int below: 0

        LayerShell.Window.scope: "dock"
        LayerShell.Window.screen: dock.panel?.screenToFollow ?? null // Qt moves a window off a monitor that goes away, and never back
        LayerShell.Window.layer: LayerShell.Window.LayerOverlay // the panel rises in its own layer when it gets the keyboard
        LayerShell.Window.anchors: LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorBottom
        LayerShell.Window.margins.left: left
        LayerShell.Window.margins.bottom: below
        LayerShell.Window.exclusionZone: -1
        LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone
        screen: Application.screens.find(s => s.name === dock.Screen.name) ?? null
        flags: Qt.FramelessWindowHint | Qt.WindowTransparentForInput | Qt.WindowDoesNotAcceptFocus
        color: "transparent"
        width: resting.width + 2 * side
        height: dock.ground + Math.round(dock.iconSize * dock.geo.peak) + 48
        visible: dock.raised
        LayerShell.Window.onScreenChanged: if (visible) visible = false // a mapped surface stays where it is, the next lines map it again
        onVisibleChanged: {
            if (!visible && dock.raised) { // also when it was closed with its monitor
                Qt.callLater(() => stage.visible = Qt.binding(() => dock.raised));
            }
        }
        onFrameSwapped: {
            if (dock.wanted && !dock.live) {
                dock.live = true;
            }
        }

        IconRow {
            id: moving
            stage: true
            dock: dock
            wave: dock.wave
            x: stage.side
            y: parent.height - height
            width: resting.width
            height: resting.height
        }
        Bubble {
            readonly property int slot: !Shared.dockNames || dock.previewing || dock.hotSlot === dock.geo.apps || dock.dragging ? -1 : dock.hotSlot
            text: slot >= 0 ? dock.labelOf(slot) : text
            opacity: slot >= 0 ? Math.min(1, dock.strength) : 0
            x: Math.max(4, Math.min(parent.width - width - 4, moving.x + (dock.wave.c[slot] ?? 0) - width / 2))
            y: moving.y + dock.ground - dock.iconSize * (dock.wave.s[slot] ?? 1) - (moving.iconAt(slot)?.lift ?? 0) - height - 6
        }
    }

    Component {
        id: appMenu
        AppMenu {}
    }
    Component {
        id: stackMenu
        StackMenu {}
    }
    Component {
        id: trashMenu
        TrashMenu {}
    }
    Component {
        id: emptyDialog
        EmptyTrash {
            onAccepted: dock.run("ktrash6 --empty")
        }
    }
}
