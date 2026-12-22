// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC
import org.kde.plasma.core as PlasmaCore

// A menu on one sheet of glass. Submenus slide in, as on a phone, so nothing opens at the side.
// `items` is a list of plain objects, all fields but `text` optional:
// { text, hint, icon, glyph, separator, enabled, mark: "check" | "radio", on, danger, children, key, act }
PlasmaCore.AppletPopup {
    id: menu

    property var items: []
    property string title
    property var trail: [] // keys of the submenus the user went into
    property real closedAt: 0
    signal entered(var item) // a submenu is about to show, a lazy source can fill it now
    signal closed

    readonly property var crumbs: { // the open submenu and its parents, by key, so it survives a refresh of `items`
        const found = [];
        let list = items;
        for (const key of trail) {
            const next = list.find((i, n) => (i.key ?? n) === key);
            if (!next?.children) {
                break;
            }
            found.push(next);
            list = next.children;
        }
        return found;
    }
    readonly property var shown: crumbs.length > 0 ? crumbs[crumbs.length - 1].children : items
    readonly property bool iconed: shown.some(i => i.icon || i.glyph || i.mark)

    function openAt(item) {
        visualParent = item;
        trail = [];
        list.hot = -1;
        list.measure();
        visible = true;
        requestActivate();
        page.forceActiveFocus();
    }
    function enter(item, index) {
        trail = [...trail, item.key ?? index];
        entered(item);
        turn(1);
    }
    function back() {
        if (crumbs.length > 0) {
            trail = trail.slice(0, -1);
            turn(-1);
        } else {
            visible = false;
        }
    }
    function turn(way) {
        list.hot = -1;
        list.measure();
        flick.contentY = 0;
        if (Shared.lively) {
            slide.from = 34 * way;
            slide.restart();
            fade.restart();
        }
    }
    function usable(item) {
        return Boolean(item) && !item.separator && item.enabled !== false;
    }
    function step(by) {
        for (let n = 0, i = list.hot; n < shown.length; ++n) {
            i = i < 0 && by < 0 ? shown.length - 1 : (i + by + shown.length) % shown.length;
            if (usable(shown[i])) {
                list.hot = i;
                const row = rows.itemAt(i);
                flick.contentY = Math.max(row.y + row.height - flick.height, Math.min(flick.contentY, row.y), 0);
                return;
            }
        }
    }
    function pick(index) {
        const item = shown[index];
        if (!usable(item) || blink.running) {
            return;
        }
        if (item.children) {
            enter(item, index);
        } else {
            blink.chosen = item;
            blink.restart();
        }
    }

    popupDirection: Qt.BottomEdge
    margin: 6
    animated: true
    hideOnWindowDeactivate: true
    onVisibleChanged: {
        if (!visible) {
            closedAt = Date.now();
            closed();
        }
    }

    // The chosen row blinks once before the menu goes, so the eye sees what was picked.
    SequentialAnimation {
        id: blink
        property var chosen: null
        NumberAnimation { target: glow; property: "opacity"; to: 0.25; duration: Shared.lively ? 55 : 0 }
        NumberAnimation { target: glow; property: "opacity"; to: 1; duration: Shared.lively ? 55 : 0 }
        onFinished: {
            const act = chosen?.act;
            menu.visible = false;
            if (act) {
                Qt.callLater(act);
            }
        }
    }

    // Plasma pads a popup for text; a menu wants its rows closer to the rim.
    mainItem: Item {
        readonly property int spill: 6
        implicitWidth: page.width - 2 * spill
        implicitHeight: page.height - 2 * spill
        width: implicitWidth
        height: implicitHeight

        FocusScope {
            id: page

            readonly property real most: (menu.visualParent?.Screen.height ?? Screen.height) - 120 // of this screen, not of all together
            x: -6
            y: -6
            width: Math.max(200, Math.min(380, Math.max(list.natural, head.visible ? head.implicitWidth : 0)))
            height: (head.visible ? head.height : 0) + Math.min(list.implicitHeight, most)
            focus: true
            Accessible.role: Accessible.PopupMenu
            Accessible.name: menu.title

            Keys.onUpPressed: menu.step(-1)
            Keys.onDownPressed: menu.step(1)
            Keys.onReturnPressed: menu.pick(list.hot)
            Keys.onEnterPressed: menu.pick(list.hot)
            Keys.onSpacePressed: menu.pick(list.hot)
            Keys.onRightPressed: if (menu.shown[list.hot]?.children) menu.pick(list.hot)
            Keys.onLeftPressed: if (menu.crumbs.length > 0) menu.back()
            Keys.onEscapePressed: menu.back()

            // The way back, only inside a submenu.
            Item {
                id: head
                visible: menu.crumbs.length > 0
                width: parent.width
                height: 34
                implicitWidth: name.implicitWidth + 64

                Rectangle {
                    anchors { fill: parent; bottomMargin: 4 }
                    radius: 12
                    color: Kirigami.Theme.textColor
                    opacity: over.containsMouse ? 0.12 : 0
                }
                Glyph {
                    x: 8
                    y: 8
                    size: 14
                    name: "chevron-left"
                }
                PC.Label {
                    id: name
                    anchors { left: parent.left; right: parent.right; leftMargin: 30; rightMargin: 12 }
                    height: 30
                    verticalAlignment: Text.AlignVCenter
                    text: menu.crumbs[menu.crumbs.length - 1]?.text ?? ""
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                }
                MouseArea {
                    id: over
                    anchors.fill: parent
                    hoverEnabled: true
                    Accessible.role: Accessible.Button
                    Accessible.name: i18nd("plasma_applet_org.hyaline.island", "Back")
                    onClicked: menu.back()
                }
            }

            Flickable {
                id: flick
                y: head.visible ? head.height : 0
                width: parent.width
                height: parent.height - y
                contentHeight: list.implicitHeight
                interactive: contentHeight > height + 1
                boundsBehavior: Flickable.StopAtBounds
                clip: interactive

                Drop {
                    id: glow
                    readonly property Item row: rows.itemAt(list.hot)
                    visible: row !== null && menu.usable(menu.shown[list.hot])
                    x: list.x
                    y: row?.y ?? 0
                    width: list.width
                    height: row?.height ?? 0
                    radius: 12
                    tint: menu.shown[list.hot]?.danger ? Qt.alpha(Kirigami.Theme.negativeTextColor, list.deep - 0.03) : Qt.alpha(Kirigami.Theme.highlightColor, list.deep)
                    Behavior on y {
                        enabled: glow.visible && Shared.lively
                        NumberAnimation { duration: 90; easing.type: Easing.OutCubic }
                    }
                }

                Column {
                    id: list

                    property int hot: -1
                    property real natural: 0
                    readonly property real deep: Kirigami.Theme.textColor.hslLightness > 0.5 ? 0.78 : 0.94 // white glass pales what lies on it
                    function measure() { // a Column only knows the widths it gave out itself
                        natural = [...Array(rows.count).keys()].reduce((most, i) => Math.max(most, rows.itemAt(i)?.implicitWidth ?? 0), 0);
                    }
                    width: flick.width

                    NumberAnimation { id: slide; target: list; property: "x"; to: 0; duration: 220; easing.type: Easing.OutCubic }
                    NumberAnimation { id: fade; target: list; property: "opacity"; from: 0; to: 1; duration: 160 }

                    Repeater {
                        id: rows
                        model: menu.shown
                        onItemAdded: Qt.callLater(list.measure)

                        Item {
                            id: row

                            required property var modelData
                            required property int index
                            readonly property bool on: menu.usable(modelData)
                            readonly property bool note: !on && !modelData.separator // says something, does nothing
                            readonly property bool lit: on && list.hot === index
                            readonly property int lead: menu.iconed ? 36 : 12

                            width: list.width
                            height: modelData.separator ? 11 : note ? 25 : 30
                            implicitWidth: modelData.separator ? 0 : lead + label.implicitWidth + (side.text ? side.implicitWidth + 28 : 0) + (modelData.children ? 30 : 0) + 14
                            Accessible.role: modelData.separator ? Accessible.Separator : Accessible.MenuItem
                            Accessible.name: modelData.text ?? ""
                            Accessible.checkable: Boolean(modelData.mark)
                            Accessible.checked: modelData.on === true
                            Accessible.onPressAction: menu.pick(index)

                            Rectangle {
                                visible: row.modelData.separator === true
                                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 12 }
                                height: 1
                                color: Qt.alpha(Kirigami.Theme.textColor, 0.14)
                            }
                            Glyph {
                                visible: Boolean(row.modelData.mark && row.modelData.on || row.modelData.glyph)
                                x: 11
                                anchors.verticalCenter: parent.verticalCenter
                                size: row.modelData.mark === "radio" ? 8 : 15
                                transform: Translate { x: row.modelData.mark === "radio" ? 4 : 0 }
                                name: row.modelData.glyph ?? "check"
                                source: row.modelData.mark === "radio" ? "hyaline-dot-symbolic" : "hyaline-" + name + "-symbolic"
                                color: label.color
                            }
                            Kirigami.Icon {
                                visible: !row.modelData.mark && !row.modelData.glyph && Boolean(row.modelData.icon)
                                x: 11
                                anchors.verticalCenter: parent.verticalCenter
                                width: 16
                                height: 16
                                source: row.modelData.icon ?? ""
                                fallback: ""
                                color: label.color
                                opacity: row.on ? 1 : 0.5
                            }
                            PC.Label {
                                id: label
                                x: row.lead
                                width: Math.min(implicitWidth, parent.width - x - (side.text ? side.implicitWidth + 28 : 0) - (row.modelData.children ? 30 : 0) - 10)
                                height: parent.height
                                verticalAlignment: Text.AlignVCenter
                                text: row.modelData.text ?? ""
                                textFormat: Text.PlainText
                                elide: Text.ElideMiddle
                                font.pixelSize: row.note ? 12 : 13
                                color: row.lit ? Shared.over(row.modelData.danger ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.highlightColor) : row.modelData.danger ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
                                opacity: row.note ? 0.64 : 1
                            }
                            PC.Label {
                                id: side
                                anchors { right: parent.right; rightMargin: 12 }
                                height: parent.height
                                verticalAlignment: Text.AlignVCenter
                                text: row.modelData.hint ?? ""
                                textFormat: Text.PlainText
                                font.pixelSize: 12
                                color: label.color
                                opacity: row.lit ? 0.85 : 0.6
                            }
                            Glyph {
                                visible: Boolean(row.modelData.children)
                                anchors { right: parent.right; rightMargin: 9; verticalCenter: parent.verticalCenter }
                                size: 12
                                name: "chevron-right"
                                color: label.color
                                opacity: row.lit ? 0.9 : 0.6
                            }
                            MouseArea {
                                anchors.fill: parent
                                enabled: row.on
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                onPositionChanged: list.hot = row.index // not onEntered: the menu may open under a resting pointer
                                onExited: if (list.hot === row.index) list.hot = -1
                                onPressed: event => {
                                    list.hot = row.index;
                                    glow.splash(event.x, event.y);
                                }
                                onClicked: menu.pick(row.index)
                            }
                        }
                    }
                }
            }
        }
    }
}
