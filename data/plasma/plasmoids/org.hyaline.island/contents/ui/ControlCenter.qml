// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support
import org.kde.plasma.private.sessions as Sessions
import "../../../../../hyaline/kit"

FocusScope {
    id: center

    required property var island
    readonly property bool open: island.expanded
    property bool settled: false // false while closed, so resetting the tab never animates

    function run(command) {
        island.expanded = false;
        shell.connectSource(command);
    }
    function enter() {
        settled = true;
        forceActiveFocus();
        entrance.restart();
    }

    Layout.preferredWidth: 656
    Layout.minimumWidth: Layout.preferredWidth
    Layout.maximumWidth: Layout.preferredWidth
    Layout.preferredHeight: 510
    Layout.minimumHeight: Layout.preferredHeight
    Layout.maximumHeight: Layout.preferredHeight

    Keys.onEscapePressed: {
        if (!pages.itemAt(tabs.current).item?.back?.()) {
            island.expanded = false;
        }
    }
    // The first opening creates this item, with `open` already true.
    Component.onCompleted: if (open && !settled) enter()
    onOpenChanged: {
        if (open) {
            enter();
        } else {
            settled = false;
            tabs.current = 0;
        }
    }

    // One transform and one opacity on the whole sheet, so the entrance never relayouts.
    ParallelAnimation {
        id: entrance
        NumberAnimation { target: sheet; property: "opacity"; from: 0; to: 1; duration: Kirigami.Units.longDuration * 0.8; easing.type: Easing.OutCubic }
        NumberAnimation { target: sheet; property: "scale"; from: 0.93; to: 1; duration: Kirigami.Units.longDuration * 1.9; easing.type: Easing.OutBack; easing.overshoot: 1.6 }
    }

    P5Support.DataSource { id: shell; engine: "executable"; onNewData: name => disconnectSource(name) }
    Sessions.SessionManagement { id: session }

    ColumnLayout {
        id: sheet
        anchors.fill: parent
        spacing: 10
        transformOrigin: Item.Top

        GooTabs {
            id: tabs
            Layout.fillWidth: true
            labels: [i18n("Controls"), i18n("Today"), i18n("Notifications"), i18n("System")]
            badges: [0, 0, center.island.notifications.unreadNotificationsCount, 0]
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            Repeater {
                id: pages
                model: ["ControlsPage.qml", "TodayPage.qml", "NotificationsPage.qml", "SystemPage.qml"]
                Loader {
                    id: page
                    required property int index
                    required property string modelData
                    readonly property bool current: index === tabs.current
                    readonly property bool shown: current && status === Loader.Ready
                    property bool visited: false
                    property int side: 1 // where it waits: -1 left, 1 right

                    width: parent.width
                    height: parent.height
                    // Controls stays loaded, so opening the popup is instant.
                    active: index === 0 || center.open && visited
                    asynchronous: index > 0
                    x: shown ? 0 : side * 44
                    opacity: shown ? 1 : 0
                    visible: opacity > 0
                    enabled: current
                    Component.onCompleted: setSource(modelData, { island: center.island })
                    onLoaded: item.active = Qt.binding(() => center.open && page.current)

                    Connections {
                        target: tabs
                        function onCurrentChanged() {
                            if (page.current) {
                                page.visited = true;
                            } else {
                                page.side = page.index < tabs.current ? -1 : 1;
                            }
                        }
                    }
                    Connections {
                        target: center
                        function onOpenChanged() { page.visited = false; }
                    }
                    Behavior on x {
                        enabled: center.settled
                        NumberAnimation { duration: Kirigami.Units.longDuration * 1.4; easing.type: Easing.OutCubic }
                    }
                    Behavior on opacity {
                        enabled: center.settled
                        NumberAnimation { duration: Kirigami.Units.longDuration * 1.1; easing.type: Easing.OutCubic }
                    }
                }
            }
        }

        // ======== bottom: shortcuts ========
        Card {
            Layout.fillWidth: true
            implicitHeight: 54
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 8
                GlyphButton { glyph: "camera"; text: i18n("Screenshot an area"); onClicked: center.run("spectacle --region") }
                GlyphButton { glyph: "clipboard"; text: i18n("Clipboard history"); onClicked: center.run("gdbus call --session --dest org.kde.klipper --object-path /klipper --method org.kde.klipper.klipper.showKlipperPopupMenu") }
                GlyphButton { glyph: "search"; text: i18n("Search"); onClicked: center.run("gdbus call --session --dest org.kde.krunner --object-path /App --method org.kde.krunner.App.display") }
                GlyphButton { glyph: "folder"; text: i18n("Files"); onClicked: center.run("xdg-open \"$HOME\"") }
                GlyphButton { glyph: "terminal"; text: i18n("Terminal"); onClicked: center.run("app=$(kreadconfig6 --group General --key TerminalService --default org.kde.konsole.desktop); kstart --application \"${app%.desktop}\" >/dev/null 2>&1") }
                GlyphButton { glyph: "calculator"; text: i18n("Calculator"); onClicked: center.run("kstart --application org.kde.kcalc >/dev/null 2>&1") }
                GlyphButton { glyph: "settings"; text: i18n("System Settings"); onClicked: center.run("kstart --application systemsettings >/dev/null 2>&1") }
                Item { Layout.fillWidth: true }
                GlyphButton { glyph: "lock"; text: i18n("Lock screen"); visible: session.canLock; onClicked: { center.island.expanded = false; session.lock(); } }
                GlyphButton { glyph: "sleep"; text: i18n("Sleep"); visible: session.canSuspend; onClicked: { center.island.expanded = false; session.suspend(); } }
                GlyphButton { glyph: "power"; text: i18n("Shut down or restart…"); onClicked: { center.island.expanded = false; session.requestLogoutPrompt(); } }
            }
        }
    }
}
