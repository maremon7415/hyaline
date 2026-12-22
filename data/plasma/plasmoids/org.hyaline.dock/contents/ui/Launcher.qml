// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.private.kicker as Kicker
import org.kde.plasma.plasmoid
import "../../../../../hyaline/kit"

// All apps on one sheet of glass above the dock: search, categories, grid.
PlasmaCore.AppletPopup {
    id: launcher

    required property var dock

    readonly property int columns: 7
    readonly property int cell: 104
    property int category: 0 // 0 is all apps
    property var rows: ({ all: -1, recent: -1, categories: [] })
    readonly property var recentModel: rows.recent >= 0 ? root.modelForRow(rows.recent) : null
    readonly property bool searching: field.text.trim().length > 0
    property bool pending: false // Return came before the results
    readonly property var shownModel: searching ? found.count > 0 ? found.modelForRow(0) : null
        : category > 0 ? root.modelForRow(rows.categories[category - 1].row) : rows.all >= 0 ? root.modelForRow(rows.all) : null

    function open() {
        field.text = "";
        pending = false;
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
    onVisibleChanged: if (!visible) dock.launcherOpen = false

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
        query: field.text.trim()
        onQueryingChanged: {
            if (!querying && launcher.pending) {
                launcher.pending = false;
                launcher.launch(launcher.shownModel, 0);
            }
        }
    }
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
                placeholderText: i18n("Search apps")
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
                onAccepted: {
                    if (launcher.searching && (found.querying || !(launcher.shownModel?.count > 0))) {
                        launcher.pending = true;
                    } else {
                        launcher.launch(launcher.shownModel, Math.max(0, grid.currentIndex));
                    }
                }
                Keys.onDownPressed: {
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
                    delegate: AppCell {
                        source: launcher.shownModel
                        current: GridView.isCurrentItem && (grid.activeFocus || launcher.searching)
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
                    visible: launcher.searching && !found.querying && grid.count === 0
                    text: i18n("No app matches “%1”", field.text.trim())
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
