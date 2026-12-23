// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC
import org.kde.plasma.core as PlasmaCore
import "../../../../../hyaline/kit"

// The "Customize Hyaline" window. Every control acts at once, so the desktop itself is the preview.
PlasmaCore.Window {
    id: window

    property int page: 0
    readonly property var pages: [
        { name: i18n("Appearance"), glyph: "palette", hue: "#4f9dff", file: "AppearancePage.qml" },
        { name: i18n("Dock"), glyph: "dock", hue: "#8d6bff", file: "DockPage.qml" },
        { name: i18n("Top bar"), glyph: "topbar", hue: "#e0609a", file: "BarPage.qml" },
        { name: i18n("Windows"), glyph: "window", hue: "#f0883e", file: "WindowsPage.qml" },
        { name: i18n("Motion"), glyph: "drop", hue: "#22b3a6", file: "MotionPage.qml" },
        { name: i18n("Desktop widgets"), glyph: "widgets", hue: "#3dae5c", file: "WidgetsPage.qml" }
    ]
    readonly property bool closeAtLeft: look.now.left.includes("X")

    property string part // the kind of widget whose settings are wanted

    function open(file, wanted) {
        look.load();
        if (file) {
            page = pages.findIndex(p => p.file === file);
        }
        part = "";
        part = wanted;
        visible = true;
        requestActivate();
        nav.itemAt(page).forceActiveFocus();
        rise.restart();
    }
    function resetAll() {
        look.set(look.defaults);
        Shared.resetLook();
        if (Shared.dockPanel) {
            Shared.dockPanel.thickness = 52;
            Shared.dockPanel.visibilityMode = 2;
        }
    }

    onVisibleChanged: Shared.customizing = visible

    title: i18n("Customize Hyaline")
    width: 860
    height: 640
    minimumWidth: width
    maximumWidth: width
    minimumHeight: height
    maximumHeight: height

    Look { id: look }

    mainItem: FocusScope {
        id: sheet
        focus: true
        Keys.onEscapePressed: window.visible = false

        NumberAnimation {
            id: rise
            target: sheet
            property: "opacity"
            from: 0
            to: 1
            duration: Kirigami.Units.longDuration
            easing.type: Easing.OutCubic
        }
        DragHandler {
            target: null
            grabPermissions: PointerHandler.TakeOverForbidden
            onActiveChanged: if (active) window.startSystemMove()
        }

        Card { // sidebar
            id: side
            width: 212
            height: parent.height

            RowLayout {
                id: heading
                x: window.closeAtLeft ? 38 : 12
                y: 10
                spacing: 9
                Kirigami.Icon { source: "hyaline-customize"; implicitWidth: 28; implicitHeight: 28 }
                PC.Label {
                    text: "Hyaline"
                    font.pixelSize: 16
                    font.weight: Font.Bold
                }
            }
            Column {
                id: list
                anchors { left: parent.left; right: parent.right; top: heading.bottom; margins: 8; topMargin: 14 }
                spacing: 2
                Accessible.role: Accessible.PageTabList

                Repeater {
                    id: nav
                    model: window.pages
                    PC.AbstractButton {
                        id: tab
                        required property int index
                        required property var modelData
                        readonly property bool current: index === window.page

                        function go(i) {
                            if (i >= 0 && i < nav.count) {
                                window.page = i;
                                nav.itemAt(i).forceActiveFocus(Qt.TabFocusReason);
                            }
                        }

                        width: list.width
                        height: 38
                        hoverEnabled: true
                        text: modelData.name
                        Accessible.role: Accessible.PageTab
                        Accessible.name: text
                        Accessible.selected: current
                        onClicked: window.page = index
                        Keys.onReturnPressed: click()
                        Keys.onUpPressed: go(index - 1)
                        Keys.onDownPressed: go(index + 1)

                        background: Drop {
                            radius: 11
                            tint: Shared.ink(Kirigami.Theme.textColor, tab.current ? 0.17 : tab.hovered ? 0.07 : 0)
                            strength: tab.current ? 0.7 : 0
                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: 1
                                visible: tab.visualFocus
                                radius: 11
                                color: "transparent"
                                border.width: 2
                                border.color: Kirigami.Theme.focusColor
                            }
                        }
                        contentItem: RowLayout {
                            spacing: 10
                            Rectangle {
                                Layout.leftMargin: 5
                                implicitWidth: 25
                                implicitHeight: 25
                                radius: 7.5
                                gradient: Gradient {
                                    GradientStop { position: 0; color: Qt.lighter(tab.modelData.hue, 1.18) }
                                    GradientStop { position: 1; color: Qt.darker(tab.modelData.hue, 1.12) }
                                }
                                Glyph {
                                    anchors.centerIn: parent
                                    width: 16
                                    height: 16
                                    name: tab.modelData.glyph
                                    color: "white"
                                }
                            }
                            PC.Label {
                                Layout.fillWidth: true
                                text: tab.text
                                font.pixelSize: 13
                                font.weight: tab.current ? Font.DemiBold : Font.Normal
                                elide: Text.ElideRight
                            }
                        }
                    }
                }
            }

            // Asks once, in place.
            ColumnLayout {
                id: reset
                property bool asking: false
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 10 }
                spacing: 8

                PC.Label {
                    Layout.fillWidth: true
                    visible: reset.asking
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    font.pixelSize: 11
                    opacity: 0.8
                    text: i18n("Put every option back? Your widgets and pinned apps stay.")
                }
                RowLayout {
                    spacing: 8
                    TextButton {
                        id: ask
                        Layout.fillWidth: true
                        visible: !reset.asking
                        text: i18n("Reset to defaults")
                        onClicked: {
                            reset.asking = true;
                            keep.forceActiveFocus(Qt.TabFocusReason);
                        }
                    }
                    TextButton {
                        id: keep
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        visible: reset.asking
                        text: i18n("Keep")
                        onClicked: {
                            reset.asking = false;
                            ask.forceActiveFocus();
                        }
                    }
                    TextButton {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        visible: reset.asking
                        text: i18n("Reset")
                        tint: Kirigami.Theme.highlightColor
                        onClicked: {
                            window.resetAll();
                            reset.asking = false;
                            ask.forceActiveFocus();
                        }
                    }
                }
            }
        }

        PC.Label {
            id: headline
            anchors { left: side.right; leftMargin: 30; top: parent.top; topMargin: 12 }
            text: window.pages[window.page].name
            font.pixelSize: 21
            font.weight: Font.Bold
            Accessible.role: Accessible.Heading
        }
        PC.ScrollView {
            id: scroll
            anchors { left: side.right; leftMargin: 16; right: parent.right; top: headline.bottom; topMargin: 12; bottom: parent.bottom }
            contentWidth: availableWidth
            PC.ScrollBar.horizontal.policy: PC.ScrollBar.AlwaysOff

            Loader {
                id: body
                width: scroll.availableWidth
                source: window.pages[window.page].file
                onLoaded: {
                    item.look = look;
                    scroll.contentItem.contentY = 0;
                    if (item.part !== undefined) {
                        item.part = Qt.binding(() => window.part);
                    }
                    arrive.restart();
                }
                Connections {
                    target: body.item
                    ignoreUnknownSignals: true
                    function onFound(group) {
                        const view = scroll.contentItem;
                        view.contentY = Math.max(0, Math.min(group.y - 4, view.contentHeight - view.height));
                    }
                }
                transform: Translate { id: shift }
                ParallelAnimation {
                    id: arrive
                    NumberAnimation { target: body; property: "opacity"; from: 0; to: 1; duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic }
                    NumberAnimation { target: shift; property: "y"; from: Kirigami.Units.longDuration > 1 ? 14 : 0; to: 0; duration: Kirigami.Units.longDuration * 1.3; easing.type: Easing.OutCubic }
                }
            }
        }

        // On the same side as on every other window.
        PC.AbstractButton {
            id: close
            x: window.closeAtLeft ? 5 : parent.width - width
            y: window.closeAtLeft ? 8 : 0
            width: 32
            height: 32
            hoverEnabled: true
            Accessible.name: i18n("Close")
            onClicked: window.visible = false
            Keys.onReturnPressed: click()
            background: Item {
                Rectangle {
                    anchors.centerIn: parent
                    width: 14
                    height: 14
                    radius: 7
                    color: close.down ? "#c74d47" : "#ff635c"
                    border.width: close.visualFocus ? 2 : 0
                    border.color: Kirigami.Theme.textColor
                }
            }
            contentItem: Item {
                Glyph {
                    anchors.centerIn: parent
                    width: 11
                    height: 11
                    visible: close.hovered
                    name: "close"
                    color: "#4d1512"
                }
            }
        }
    }
}
