// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../../../../../hyaline/kit"

MouseArea {
    id: pill

    required property var island

    // The panel is laid out once per state change; only the capsule inside is animated.
    Layout.preferredWidth: row.implicitWidth + 28
    Layout.minimumWidth: Layout.preferredWidth
    hoverEnabled: true
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: i18n("Control center, %1", row.clockText) + (row.unread ? ", " + i18np("%1 unread notification", "%1 unread notifications", row.unread) : "")
    function toggle() {
        island.expanded = !island.expanded;
    }
    onPressed: mouse => surface.splash(mouse.x, mouse.y)
    onClicked: toggle()
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
            surface.splash(width / 2, height / 2);
            toggle();
            event.accepted = true;
        }
    }

    Item {
        id: bead
        anchors.fill: parent
        transform: Jelly { body: bead; down: pill.pressed }

        Drop {
            id: surface
            anchors.centerIn: parent
            width: pill.width
            height: Math.min(pill.height, 32)
            tint: Shared.pane(Kirigami.Theme.textColor, pill.island.expanded ? 0.55 : pill.containsMouse ? 0.24 : 0.34)
            Behavior on width { NumberAnimation { duration: Kirigami.Units.longDuration * 1.6; easing.type: Easing.OutBack; easing.overshoot: 1.1 } }
            Rectangle {
                anchors.fill: parent
                anchors.margins: 1
                visible: pill.activeFocus
                radius: height / 2
                color: "transparent"
                border.width: 2
                border.color: Kirigami.Theme.focusColor
            }
        }

        PillFace {
            id: row
            anchors.centerIn: parent
            island: pill.island
        }
    }

    // Beside the pill: brightness on the left, volume on the right. Plasma's spacers there are empty bar.
    readonly property Item cell: island.parent
    function spacer(way) {
        const cells = Array.from(cell?.parent?.children ?? []).filter(c => c.visible && c.applet);
        const next = cells[cells.indexOf(cell) + way];
        return next?.applet.plasmoid?.pluginName === "org.kde.plasma.panelspacer" ? next.width : 0;
    }
    LevelStrip { pill: pill; levels: pill.island.levels; kind: "brightness"; before: true; gap: pill.spacer(-1) }
    LevelStrip { pill: pill; levels: pill.island.levels; kind: "volume"; before: false; gap: pill.spacer(1) }

    Loader {
        active: pill.island.toastsEnabled
        sourceComponent: Toasts {
            host: pill
            skin: surface
            island: pill.island
            onPillShareChanged: bead.opacity = 1 - pillShare
        }
    }
}
