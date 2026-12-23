// SPDX-License-Identifier: GPL-3.0-or-later
import QtCore
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5Support
import org.kde.plasma.private.kicker as Kicker
import org.kde.plasma.private.sessions as Sessions
import org.kde.plasma.plasmoid
import "../../../../../hyaline/kit"

// All apps on one sheet of glass above the dock: search, categories, grid. The search also finds files and system actions.
PlasmaCore.AppletPopup {
    id: launcher

    required property var dock

    readonly property int columns: 7
    readonly property int cell: 104
    property int category: 0 // 0 is all apps
    property var rows: ({ all: -1, recent: -1, categories: [] })
    readonly property var recentModel: rows.recent >= 0 ? root.modelForRow(rows.recent) : null
    readonly property string query: field.text.trim()
    readonly property bool searching: query.length > 0
    property var files: [] // { name, hint, path, icon }
    readonly property var actions: query.length < 2 ? [] : [
        { name: i18n("Shut Down"), words: "shutdown power off turn off", icon: "system-shutdown", can: session.canShutdown, act: () => session.requestShutdown() },
        { name: i18n("Restart"), words: "reboot", icon: "system-reboot", can: session.canReboot, act: () => session.requestReboot() },
        { name: i18n("Sleep"), words: "suspend", icon: "system-suspend", can: session.canSuspend, act: () => session.suspend() },
        { name: i18n("Lock Screen"), words: "lockscreen", icon: "system-lock-screen", can: session.canLock, act: () => session.lock() },
        { name: i18n("Log Out"), words: "logout sign out", icon: "system-log-out", can: session.canLogout, act: () => session.requestLogout() }
    ].filter(a => {
        const known = (a.name + " " + a.words).toLowerCase().split(" ");
        return a.can && query.toLowerCase().split(/\s+/).every(w => known.some(k => k.startsWith(w)));
    })
    readonly property var web: query.length < 2 || !Shared.webSearch ? [] : [{ name: i18n("Search the web for “%1”", query), hint: "DuckDuckGo", icon: "internet-web-browser",
        act: () => Qt.openUrlExternally("https://duckduckgo.com/?q=" + encodeURIComponent(query)) }]
    readonly property var extras: actions.concat(files, web) // the list under the apps
    // a whole name typed out means the action, not the first app that has the word somewhere
    readonly property bool direct: actions.length > 0 && actions[0].name.toLowerCase().replace(/\s/g, "") === query.toLowerCase().replace(/\s/g, "")
    property int extraRow: -1 // the one chosen with the arrow keys
    property string asked: "" // the running file search
    property bool pending: false // Return came before the results
    readonly property var shownModel: searching ? found.count > 0 ? found.modelForRow(0) : null
        : category > 0 ? root.modelForRow(rows.categories[category - 1].row) : rows.all >= 0 ? root.modelForRow(rows.all) : null

    function open() {
        field.text = "";
        pending = false;
        extraRow = -1;
        category = 0;
        dock.launcherOpen = true;
        visible = true;
        requestActivate();
        field.forceActiveFocus();
        grid.positionViewAtBeginning();
        rise.restart();
    }
    function launch(model, row) {
        if (model && row >= 0 && row < model.count) {
            model.trigger(row, "", null);
            visible = false;
        }
    }
    function openExtra(extra) {
        visible = false;
        if (extra.act) {
            extra.act();
        } else {
            Qt.openUrlExternally("file://" + extra.path.split("/").map(encodeURIComponent).join("/"));
        }
    }
    function launchFirst() { // once every search that may bring something better has answered
        if (direct) {
            openExtra(actions[0]);
        } else if (found.querying || !(shownModel?.count > 0) && (asked !== "" || pause.running)) {
            pending = true;
        } else {
            pending = false;
            if (shownModel?.count > 0) {
                launch(shownModel, Math.max(0, grid.currentIndex));
            } else if (extras.length > 0) {
                openExtra(extras[0]);
            }
        }
    }
    function toExtra(row) {
        extraRow = Math.min(row, extras.length - 1);
        if (extraRow < 0) {
            grid.currentIndex = Math.max(0, grid.count - 1);
            (grid.count > 0 ? grid : field).forceActiveFocus();
            return;
        }
        extraKeys.forceActiveFocus();
        const top = grid.footerItem.y + grid.footerItem.titleHeight + extraRow * grid.footerItem.rowHeight;
        grid.contentY = Math.max(grid.originY, Math.min(Math.max(grid.contentY, top + grid.footerItem.rowHeight - grid.height), top));
    }
    function menuFor(item, model, row) {
        entryMenu.createObject(launcher, { dock: dock, visualParent: item, source: model, row: row, app: item.favoriteId, actions: item.actionList }).openRelative();
    }
    // Rows of the root model: recent apps when there are any, all apps, then one per category.
    function sort() {
        const next = { all: -1, recent: -1, categories: [] };
        for (let i = 0; i < root.count; ++i) {
            const list = root.modelForRow(i);
            if (list?.toString().startsWith("RecentUsageModel")) {
                next.recent = i; // fills a moment later
            } else if (!list || list.count === 0) {
                continue;
            } else if (next.all < 0) {
                next.all = i;
            } else {
                next.categories.push({ row: i, name: root.data(root.index(i, 0), Qt.DisplayRole) });
            }
        }
        category = 0;
        rows = next;
    }

    popupDirection: Qt.TopEdge
    margin: Kirigami.Units.largeSpacing
    animated: true
    hideOnWindowDeactivate: true
    onVisibleChanged: {
        if (!visible) {
            dock.launcherOpen = false;
            pending = false; // closed before the results came: nothing may open any more
        }
    }

    Kicker.RootModel {
        id: root
        autoPopulate: false
        appletInterface: launcher.dock
        appNameFormat: 0
        flat: true
        sorted: true
        showSeparators: false
        showAllApps: true
        showAllAppsCategorized: false
        showTopLevelItems: false
        showRecentApps: true
        showRecentDocs: false
        showRecentFolders: false
        showPowerSession: false
        showFavoritesPlaceholder: false
        onRefreshed: launcher.sort()
        Component.onCompleted: refresh()
    }
    Kicker.RunnerModel {
        id: found
        appletInterface: launcher.dock
        mergeResults: true
        runners: ["krunner_services", "krunner_systemsettings", "calculator", "unitconverter"]
        query: launcher.query
        onQueryingChanged: if (!querying && launcher.pending) launcher.launchFirst()
    }
    onQueryChanged: {
        const words = query.toLowerCase().split(/\s+/);
        files = query.length > 1 ? files.filter(f => words.every(w => f.name.toLowerCase().includes(w))) : []; // the rest comes in a moment
        extraRow = -1;
        pause.restart();
    }
    Timer {
        id: pause
        interval: 200
        onTriggered: {
            launcher.asked = "";
            if (launcher.query.length > 1) {
                const quote = text => "'" + text.replace(/'/g, "'\\''") + "'";
                const script = decodeURIComponent(Qt.resolvedUrl("../../../../../hyaline/find.sh").toString().replace("file://", ""));
                launcher.asked = "bash " + quote(script) + " " + quote(launcher.query);
                finder.connectSource(launcher.asked);
            }
        }
    }
    P5Support.DataSource {
        id: finder
        engine: "executable"
        onNewData: (source, data) => {
            disconnectSource(source);
            if (source !== launcher.asked) {
                return; // typed on meanwhile
            }
            launcher.asked = "";
            const home = decodeURIComponent(StandardPaths.writableLocation(StandardPaths.HomeLocation).toString().replace("file://", ""));
            const onWeb = launcher.web.length > 0 && launcher.extraRow === launcher.extras.length - 1;
            launcher.files = data.stdout.split("\n").filter(Boolean).map(line => {
                const [icon, path] = line.split("\t");
                const cut = path.lastIndexOf("/");
                return { icon: icon, path: path, name: path.slice(cut + 1), hint: path.slice(0, cut).replace(home, "~") };
            });
            if (onWeb) { // the files go in before that row, so the choice moves along
                launcher.extraRow = launcher.extras.length - 1;
            }
            if (launcher.pending) {
                launcher.launchFirst();
            }
        }
    }
    Sessions.SessionManagement { id: session }
    Component {
        id: entryMenu
        LauncherMenu {}
    }

    component AppCell: Item {
        id: app

        required property int index
        required property var model
        property var source
        property bool current: false
        readonly property string favoriteId: model.favoriteId ?? ""
        readonly property var actionList: model.actionList ?? []

        width: launcher.cell
        height: launcher.cell
        Accessible.role: Accessible.Button
        Accessible.name: model.display ?? ""
        Accessible.onPressAction: launcher.launch(source, index)

        Rectangle {
            anchors.fill: parent
            anchors.margins: 3
            radius: 16
            color: Kirigami.Theme.textColor
            opacity: touch.containsMouse || app.current ? 0.13 : 0
            Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
        }
        Kirigami.Icon {
            id: face
            anchors.horizontalCenter: parent.horizontalCenter
            y: 11
            width: 52
            height: 52
            roundToIconSize: false
            animated: false
            source: app.model.decoration
            fallback: "application-x-executable"
            transform: Jelly { body: face; down: touch.pressed; amount: 1.4 }
        }
        PC.Label {
            anchors { top: face.bottom; topMargin: 5; left: parent.left; right: parent.right; leftMargin: 7; rightMargin: 7 }
            text: app.model.display ?? ""
            textFormat: Text.PlainText
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            maximumLineCount: 2
            lineHeight: 0.9
            elide: Text.ElideRight
            font.pixelSize: 12
        }
        MouseArea {
            id: touch
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: event => event.button === Qt.RightButton ? launcher.menuFor(app, app.source, app.index) : launcher.launch(app.source, app.index)
        }
    }

    mainItem: FocusScope {
        id: sheet
        // The popup takes its size from the layout hints only.
        Layout.minimumWidth: launcher.columns * launcher.cell + 24 + 16 // the last is for the scroll bar
        Layout.maximumWidth: Layout.minimumWidth
        Layout.minimumHeight: Math.min(600, Math.round(launcher.dock.Screen.height * 0.68))
        Layout.maximumHeight: Layout.minimumHeight

        Keys.onEscapePressed: launcher.searching ? field.text = "" : launcher.visible = false
        // Typing anywhere goes to the search field.
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Backspace) {
                field.text = field.text.slice(0, -1);
            } else if (event.text.trim().length > 0 && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
                field.text += event.text;
            } else {
                return;
            }
            field.forceActiveFocus();
            event.accepted = true;
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 10

            PC.TextField {
                id: field
                Layout.fillWidth: true
                implicitHeight: 40
                leftPadding: 40
                rightPadding: 16
                focus: true
                font.pixelSize: 15
                placeholderText: i18n("Search apps, files and actions")
                Accessible.name: placeholderText
                maximumLength: 120
                background: Rectangle {
                    radius: height / 2
                    color: Shared.well(Kirigami.Theme.textColor, 0.28)
                    border.width: 1
                    border.color: Shared.ink(Kirigami.Theme.textColor, field.activeFocus ? 0.28 : 0.10)
                }
                onTextChanged: {
                    grid.currentIndex = 0;
                    launcher.pending = false;
                }
                onAccepted: launcher.launchFirst()
                Keys.onDownPressed: {
                    if (grid.count === 0 && launcher.extras.length > 0) {
                        launcher.toExtra(0);
                        return;
                    }
                    grid.currentIndex = Math.max(0, grid.currentIndex);
                    grid.forceActiveFocus();
                }
                Glyph {
                    x: 14
                    anchors.verticalCenter: parent.verticalCenter
                    name: "search"
                    size: 17
                    opacity: 0.7
                }
            }

            ListView {
                id: chips
                Layout.fillWidth: true
                implicitHeight: 30
                visible: !launcher.searching
                orientation: ListView.Horizontal
                spacing: 4
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: [i18n("All")].concat(launcher.rows.categories.map(c => c.name))
                currentIndex: launcher.category
                highlightFollowsCurrentItem: true
                highlightMoveDuration: Kirigami.Units.longDuration
                delegate: DropButton {
                    required property int index
                    required property string modelData
                    readonly property bool chosen: index === launcher.category
                    width: chip.implicitWidth + 19
                    height: 30
                    text: modelData
                    tint: chosen ? Kirigami.Theme.highlightColor : Shared.ink(Kirigami.Theme.textColor, 0.08)
                    checked: chosen
                    Accessible.name: modelData
                    onClicked: {
                        launcher.category = index;
                        grid.positionViewAtBeginning();
                        rise.restart();
                    }
                    contentItem: PC.Label {
                        id: chip
                        text: parent.modelData
                        textFormat: Text.PlainText
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        color: parent.chosen ? Shared.over(Kirigami.Theme.highlightColor) : Kirigami.Theme.textColor
                    }
                }
                WheelHandler { // a wheel only turns one way, the row runs the other
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: event => {
                        const most = Math.max(0, chips.contentWidth - chips.width);
                        chips.contentX = Math.max(0, Math.min(most, chips.contentX - (event.angleDelta.y || event.angleDelta.x) / 2));
                    }
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                GridView {
                    id: grid
                    anchors.fill: parent
                    clip: true
                    cellWidth: launcher.cell
                    cellHeight: launcher.cell
                    boundsBehavior: Flickable.StopAtBounds
                    model: launcher.shownModel
                    currentIndex: 0
                    keyNavigationEnabled: true
                    PC.ScrollBar.vertical: PC.ScrollBar {}
                    header: launcher.searching || launcher.category > 0 || !(launcher.recentModel?.count > 0) ? null : recentRow
                    footer: launcher.searching && launcher.extras.length > 0 ? extraList : null
                    delegate: AppCell {
                        source: launcher.shownModel
                        current: GridView.isCurrentItem && (grid.activeFocus || launcher.searching && !launcher.direct && launcher.extraRow < 0)
                    }
                    Keys.onReturnPressed: launcher.launch(launcher.shownModel, currentIndex)
                    Keys.onEnterPressed: launcher.launch(launcher.shownModel, currentIndex)
                    Keys.onMenuPressed: if (currentItem) launcher.menuFor(currentItem, launcher.shownModel, currentIndex)
                    Keys.onUpPressed: event => {
                        if (currentIndex < launcher.columns) {
                            field.forceActiveFocus();
                        } else {
                            event.accepted = false;
                        }
                    }
                    Keys.onDownPressed: event => {
                        if (launcher.searching && launcher.extras.length > 0 && currentIndex + launcher.columns >= count) {
                            launcher.toExtra(0);
                        } else {
                            event.accepted = false;
                        }
                    }
                }
                Item {
                    id: extraKeys
                    Keys.onDownPressed: launcher.toExtra(launcher.extraRow + 1)
                    Keys.onUpPressed: launcher.toExtra(launcher.extraRow - 1)
                    Keys.onReturnPressed: launcher.openExtra(launcher.extras[launcher.extraRow])
                    Keys.onEnterPressed: launcher.openExtra(launcher.extras[launcher.extraRow])
                }
                Component {
                    id: extraList
                    Column {
                        id: list
                        readonly property int titleHeight: title.height
                        readonly property int rowHeight: 46
                        width: grid.width
                        PC.Label { id: title; x: 10; topPadding: 6; bottomPadding: 4; text: launcher.actions.length === 0 ? launcher.files.length === 0 ? i18n("Web") : i18n("Files") : launcher.files.length === 0 ? i18n("Actions") : i18n("Actions and files"); font.pixelSize: 12; font.weight: Font.DemiBold; opacity: 0.7 }
                        Repeater {
                            model: launcher.extras
                            MouseArea {
                                id: row
                                required property var modelData
                                required property int index
                                width: list.width - 16
                                height: list.rowHeight
                                hoverEnabled: true
                                Accessible.role: Accessible.Button
                                Accessible.name: modelData.path ? i18nc("file name, folder", "%1 in %2", modelData.name, modelData.hint) : modelData.name
                                Accessible.onPressAction: launcher.openExtra(modelData)
                                onClicked: launcher.openExtra(modelData)
                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: 1
                                    radius: 12
                                    color: Kirigami.Theme.textColor
                                    opacity: row.containsMouse || launcher.extraRow === row.index || row.index === 0 && launcher.extraRow < 0 && (launcher.direct || grid.count === 0 && !found.querying) ? 0.13 : 0
                                    Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
                                }
                                Kirigami.Icon {
                                    x: 10
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 30
                                    height: 30
                                    source: row.modelData.icon
                                    fallback: "unknown"
                                }
                                Column {
                                    anchors { left: parent.left; leftMargin: 52; right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                                    PC.Label { width: parent.width; text: row.modelData.name; textFormat: Text.PlainText; elide: Text.ElideMiddle; font.pixelSize: 13 }
                                    PC.Label { width: parent.width; visible: text.length > 0; text: row.modelData.hint ?? ""; textFormat: Text.PlainText; elide: Text.ElideMiddle; font.pixelSize: 11; opacity: 0.6 }
                                }
                            }
                        }
                    }
                }
                Component {
                    id: recentRow
                    Column {
                        width: grid.width
                        PC.Label { x: 10; text: i18n("Recent"); font.pixelSize: 12; font.weight: Font.DemiBold; opacity: 0.7 }
                        Row {
                            Repeater {
                                model: launcher.recentModel
                                AppCell {
                                    source: launcher.recentModel
                                    visible: index < launcher.columns
                                }
                            }
                        }
                        PC.Label { x: 10; topPadding: 6; bottomPadding: 2; text: i18n("All apps"); font.pixelSize: 12; font.weight: Font.DemiBold; opacity: 0.7 }
                    }
                }
                PC.Label {
                    anchors.centerIn: parent
                    visible: launcher.searching && !found.querying && grid.count === 0 && launcher.extras.length === 0 && launcher.asked === "" && !pause.running
                    text: i18n("Nothing matches “%1”", launcher.query)
                    textFormat: Text.PlainText
                    opacity: 0.7
                }

                transform: Translate { id: lift }
                ParallelAnimation {
                    id: rise
                    NumberAnimation { target: lift; property: "y"; from: Kirigami.Units.longDuration > 1 ? 18 : 0; to: 0; duration: Kirigami.Units.longDuration * 2; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
                    NumberAnimation { target: grid; property: "opacity"; from: 0; to: 1; duration: Kirigami.Units.longDuration }
                }
            }
        }
    }
}
