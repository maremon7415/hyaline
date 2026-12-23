// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC
import org.kde.plasma.plasma5support as P5Support
import org.kde.plasma.plasmoid
import org.kde.plasma.private.sessions as Sessions
import org.kde.taskmanager as TaskManager
import "../../../../../hyaline/kit"

PlasmoidItem {
    id: root

    property string appName: ""

    function refreshApp() {
        const i = tasks.activeTask;
        if (i.valid) {
            appName = tasks.data(i, TaskManager.AbstractTasksModel.AppName);
        } else if (tasks.count === 0) {
            appName = "";
        } else if (![...Array(tasks.count).keys()].some(n => tasks.data(tasks.index(n, 0), TaskManager.AbstractTasksModel.AppName) === appName)) {
            appName = ""; // closed, and the rest is minimized
        } // otherwise a panel popup took focus: keep naming the app behind it
    }
    // Also called by the right-click menus of the widgets: `part` is the kind of widget to show.
    function customize(page, part) {
        window.active = true;
        window.item.open(page ?? "", part ?? "");
    }
    function run(command) {
        shell.connectSource(command);
    }

    // Plasma recolours itself for a new wallpaper, but the app window theme has to be made again for it.
    readonly property color accent: Kirigami.Theme.highlightColor
    onAccentChanged: follow.restart()
    Timer {
        id: follow
        interval: 3000
        onTriggered: Shared.changeLook("follow")
    }

    preferredRepresentation: compactRepresentation
    Plasmoid.contextualActions: [CustomizeAction { page: "AppearancePage.qml" }]
    Component.onCompleted: Shared.customizer = root
    Component.onDestruction: if (Shared.customizer === root) Shared.customizer = null
    toolTipMainText: ""
    toolTipSubText: ""

    TaskManager.TasksModel {
        id: tasks
        groupMode: TaskManager.TasksModel.GroupDisabled
        onActiveTaskChanged: root.refreshApp()
        onCountChanged: root.refreshApp()
    }

    Sessions.SessionManagement {
        id: session
    }

    P5Support.DataSource {
        id: shell
        engine: "executable"
        onNewData: source => disconnectSource(source)
    }

    Loader {
        id: window
        active: false // built on first use, then kept
        sourceComponent: Customize {}
    }

    compactRepresentation: MouseArea {
        id: compact
        Layout.preferredWidth: row.implicitWidth + 16
        Layout.minimumWidth: Layout.preferredWidth
        hoverEnabled: true
        activeFocusOnTab: true
        Accessible.name: i18n("System menu")
        Accessible.role: Accessible.Button
        onClicked: root.expanded = !root.expanded
        Keys.onReturnPressed: root.expanded = !root.expanded
        Keys.onSpacePressed: root.expanded = !root.expanded

        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            radius: 7
            color: Kirigami.Theme.textColor
            opacity: root.expanded ? 0.18 : (compact.containsMouse || compact.activeFocus ? 0.10 : 0)
            Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
        }

        Row {
            id: row
            anchors.centerIn: parent
            spacing: 10
            Kirigami.Icon {
                anchors.verticalCenter: parent.verticalCenter
                width: 18
                height: 18
                source: "hyaline-logo-symbolic"
                isMask: true
                color: Kirigami.Theme.textColor
            }
            PC.Label {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, 200)
                visible: text.length > 0
                text: window.item?.active ? i18n("Customize Hyaline") : root.appName // Plasma would call it "Plasma"
                textFormat: Text.PlainText
                elide: Text.ElideRight
                font.weight: Font.Bold
            }
        }
    }

    fullRepresentation: ColumnLayout {
        id: menu

        component Entry: PC.AbstractButton {
            id: entry
            property string glyph
            property string shortcut

            Layout.fillWidth: true
            implicitHeight: 32
            hoverEnabled: true
            onClicked: root.expanded = false

            background: Rectangle {
                radius: 9
                color: Kirigami.Theme.highlightColor
                opacity: entry.down ? 1 : (entry.hovered || entry.visualFocus ? 0.85 : 0)
            }
            contentItem: RowLayout {
                spacing: 10
                Kirigami.Icon {
                    Layout.leftMargin: 6
                    implicitWidth: 17
                    implicitHeight: 17
                    source: "hyaline-" + entry.glyph + "-symbolic"
                    isMask: true
                    color: Kirigami.Theme.textColor
                }
                PC.Label {
                    Layout.fillWidth: true
                    text: entry.text
                    elide: Text.ElideRight
                }
                PC.Label {
                    Layout.rightMargin: 8
                    text: entry.shortcut
                    opacity: 0.6
                    font: Kirigami.Theme.smallFont
                }
            }
        }
        component Line: Rectangle {
            Layout.fillWidth: true
            Layout.leftMargin: 8
            Layout.rightMargin: 8
            Layout.topMargin: 4
            Layout.bottomMargin: 4
            implicitHeight: 1
            color: Kirigami.Theme.textColor
            opacity: 0.12
        }

        Layout.preferredWidth: 248
        Layout.minimumWidth: 248
        Layout.maximumWidth: 248
        Layout.preferredHeight: implicitHeight
        Layout.maximumHeight: implicitHeight
        spacing: 1

        Entry { glyph: "monitor"; text: i18n("About This Computer"); onClicked: KCM.KCMLauncher.openSystemSettings("kcm_about-distro") }
        Line {}
        Entry { glyph: "palette"; text: i18n("Customize Hyaline…"); onClicked: root.customize() }
        Entry { glyph: "settings"; text: i18n("System Settings…"); onClicked: root.run("kstart --application systemsettings >/dev/null 2>&1") }
        Entry { glyph: "bag"; text: i18n("Software…"); onClicked: root.run("kstart --application org.kde.discover >/dev/null 2>&1") }
        Entry { glyph: "search"; text: i18n("Search…"); shortcut: "Alt+Space"; onClicked: root.run("gdbus call --session --dest org.kde.krunner --object-path /App --method org.kde.krunner.App.display") }
        Line {}
        Entry { glyph: "stop"; text: i18n("Force Quit a Window…"); onClicked: root.run("gdbus call --session --dest org.kde.KWin --object-path /KWin --method org.kde.KWin.killWindow") }
        Line {}
        Entry { glyph: "sleep"; text: i18n("Sleep"); visible: session.canSuspend; onClicked: session.suspend() }
        Entry { glyph: "restart"; text: i18n("Restart…"); visible: session.canReboot; onClicked: session.requestReboot() }
        Entry { glyph: "power"; text: i18n("Shut Down…"); visible: session.canShutdown; onClicked: session.requestShutdown() }
        Line {}
        Entry { glyph: "lock"; text: i18n("Lock Screen"); visible: session.canLock; onClicked: session.lock() }
        Entry { glyph: "logout"; text: i18n("Log Out…"); visible: session.canLogout; onClicked: session.requestLogout() }
    }
}
