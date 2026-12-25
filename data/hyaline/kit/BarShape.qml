// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.ksvg as KSvg
import org.kde.plasma.plasmoid
import org.kde.taskmanager as TaskManager

// Gives the panel that hosts it two shapes: a short floating capsule on the empty desktop, and a full-width
// strip on the screen edge under a maximized window. Plasma's own floating panel does the moving, blur region and
// reserved space; this only changes when it attaches and how wide it floats. If Plasma's panel view ever looks
// different, nothing is found and the panel stays an ordinary floating one.
Item {
    id: shape

    readonly property string mode: Shared.barMode

    property Item view: null // Plasma's Panel.qml
    property Item surface: null // the background that Plasma moves
    readonly property real float: view?.floatingness ?? 0
    // The clock sits exactly in the middle. Plasma's own spacers forget the margins of the panel, so they get their size here.
    readonly property Item row: parent?.parent?.parent ?? null // widget, its container, the panel's layout
    readonly property var parts: { // widths left of the clock, the clock itself, right of it
        const sums = [0, 0, 0];
        let part = 0;
        for (const cell of row?.children ?? []) {
            const name = cell.applet?.plasmoid?.pluginName;
            if (!name || !cell.visible || name === "org.kde.plasma.panelspacer") {
                continue;
            }
            const wanted = Math.min(cell.Layout.maximumWidth, Math.max(cell.Layout.minimumWidth, cell.Layout.preferredWidth));
            if (name === "org.hyaline.island") {
                sums[1] = wanted;
                part = 2;
            } else {
                sums[part] += wanted + row.columnSpacing;
            }
        }
        return sums;
    }
    readonly property real spare: Math.max(0, (row?.width ?? 0) - parts[0] - parts[1] - parts[2] - 8)
    readonly property real before: Math.max(0, Math.min(spare, ((row?.width ?? 0) - parts[1]) / 2 - parts[0] - 4))
    readonly property real needed: 2 * Math.max(parts[0], parts[2]) + Math.max(parts[1], 280) + 56 // the clock grows to about 280 for a level, the bar should not
    property real pill: Math.max(700, needed, (view?.width ?? 0) * Shared.barWidth / 100)
    readonly property int narrowing: view ? Math.max(0, (view.width - pill) / 2) : 0
    Behavior on pill {
        enabled: shape.float > 0
        NumberAnimation { duration: Kirigami.Units.longDuration * 1.4; easing.type: Easing.OutCubic }
    }

    function adopt() {
        let found = parent;
        while (found && found.floatingTranslucentItemOffset === undefined) {
            found = found.parent;
        }
        const face = found?.children.find(c => c.anchors.fill?.imagePath !== undefined)?.anchors.fill;
        const stage = found?.containment?.parent;
        if (!face || !stage) {
            return;
        }
        const panel = found.Window.window;
        if (!panel.floating) {
            panel.floating = true; // a bar from an older Hyaline; "attached" is a mode here
        }
        surface = face;
        view = found;
        face.x = Qt.binding(() => Math.round(found.leftFloatingPadding + shape.narrowing * shape.float));
        face.width = Qt.binding(() => found.width - 2 * face.x);
        stage.width = Qt.binding(() => face.width);
        found.touchingWindowDirect = Qt.binding(() => shape.mode === "attached" || shape.mode !== "float" && windows.count > 0);
        capsule.parent = stage;
        const spacers = row.children.map(c => c.applet).filter(a => a?.optimalSize !== undefined);
        if (spacers.length === 2) {
            spacers[0].optimalSize = Qt.binding(() => shape.before);
            spacers[1].optimalSize = Qt.binding(() => shape.spare - shape.before);
        }
    }

    Component.onCompleted: Qt.callLater(adopt) // the panel view adopts its containment after the applets exist

    TaskManager.VirtualDesktopInfo { id: desktops }
    TaskManager.ActivityInfo { id: activities }
    TaskManager.TasksModel {
        id: windows
        readonly property rect screen: Plasmoid.containment.screenGeometry
        filterByCurrentVirtualDesktop: true
        filterByActivity: true
        filterByScreen: true
        filterMinimized: true
        filterHidden: true
        filterNotMaximized: shape.mode === "auto"
        filterByRegion: shape.mode === "touch" ? TaskManager.RegionFilterMode.Intersect : TaskManager.RegionFilterMode.Disabled
        regionGeometry: Qt.rect(screen.x, screen.y, screen.width, (shape.view?.height ?? 0) + 1)
        screenGeometry: screen
        virtualDesktop: desktops.currentDesktop
        activity: activities.currentActivity
        groupMode: TaskManager.TasksModel.GroupDisabled
    }

    // Shade and rim of the capsule. The attached strip has none, its colour comes from the window below.
    KSvg.FrameSvgItem {
        id: capsule
        anchors.fill: parent
        z: -1
        visible: opacity > 0
        opacity: shape.float
        imagePath: "widgets/panel-background"
        prefix: "pill"
    }
}
