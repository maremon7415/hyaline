// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.extras as PlasmaExtras
import org.kde.private.desktopcontainment.folder as Folder
import "../../../../../hyaline/kit"

// The Downloads folder over its icon, newest first. Files open with a click and can be dragged out.
PlasmaCore.AppletPopup {
    id: stack

    required property var dock

    readonly property int columns: 4
    readonly property int cell: 108
    readonly property int most: 3 // rows, then it scrolls
    readonly property int lines: Math.max(1, Math.min(most, Math.ceil(grid.count / columns)))

    function open() {
        dock.stackOpen = true;
        visible = true;
        requestActivate();
        grid.currentIndex = 0;
        grid.forceActiveFocus();
        grid.positionViewAtBeginning();
        rise.restart();
    }
    function run(row) {
        if (row >= 0 && row < grid.count) {
            files.run(row);
            visible = false;
        }
    }
    function menuFor(item) {
        fileMenu.createObject(stack, { visualParent: item, url: item.url }).openRelative();
    }

    popupDirection: Qt.TopEdge
    margin: Kirigami.Units.largeSpacing
    animated: true
    hideOnWindowDeactivate: true
    onVisibleChanged: if (!visible) dock.stackOpen = false

    Folder.FolderModel {
        id: files
        url: stack.dock.stackFolder
        sortMode: 2 // KDirModel's column for the time of the last change
        sortDesc: true
        sortDirsFirst: false
        previews: true
        previewPlugins: [] // KDE's usual ones, and none at all when this is left out
        usedByContainment: false
        viewAdapter: seen
    }
    Folder.ItemViewAdapter { // makes pictures of the files in view only
        id: seen
        adapterView: grid
        adapterModel: files
        adapterIconSize: 128
        adapterVisibleArea: Qt.rect(grid.contentX, grid.contentY, grid.width, grid.height)
        Component.onCompleted: grid.movementEnded.connect(viewScrolled)
    }
    Component {
        id: fileMenu
        PlasmaExtras.Menu {
            id: menu
            required property url url
            placement: PlasmaExtras.Menu.BottomPosedLeftAlignedPopup
            onStatusChanged: if (status === PlasmaExtras.Menu.Closed) destroy()
            PlasmaExtras.MenuItem {
                text: i18n("Open")
                icon: "document-open"
                onClicked: stack.run(menu.visualParent?.index ?? -1) // files may have come or gone meanwhile
            }
            PlasmaExtras.MenuItem {
                text: i18n("Show in Folder")
                icon: "document-open-folder"
                onClicked: {
                    stack.dock.reveal(menu.url);
                    stack.visible = false;
                }
            }
            PlasmaExtras.MenuItem { separator: true }
            PlasmaExtras.MenuItem {
                text: i18n("Move to Trash")
                icon: "user-trash"
                onClicked: stack.dock.trash([menu.url])
            }
        }
    }

    mainItem: FocusScope {
        // The popup takes its size from the layout hints only.
        Layout.minimumWidth: stack.columns * stack.cell + 24 + 16 // the last is for the scroll bar
        Layout.maximumWidth: Layout.minimumWidth
        Layout.minimumHeight: 24 + 36 + 8 + stack.lines * stack.cell
        Layout.maximumHeight: Layout.minimumHeight

        Keys.onEscapePressed: stack.visible = false

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 8

            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 36
                PC.Label {
                    Layout.fillWidth: true
                    Layout.leftMargin: 10
                    text: i18n("Downloads")
                    font.pixelSize: 16
                    font.weight: Font.DemiBold
                    Accessible.role: Accessible.Heading
                }
                WordButton {
                    size: 30
                    text: i18n("Open Folder")
                    onClicked: {
                        Qt.openUrlExternally(stack.dock.stackFolder);
                        stack.visible = false;
                    }
                }
            }
            GridView {
                id: grid
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                cellWidth: stack.cell
                cellHeight: stack.cell
                boundsBehavior: Flickable.StopAtBounds
                model: files
                focus: true
                keyNavigationEnabled: true
                PC.ScrollBar.vertical: PC.ScrollBar {}
                Keys.onReturnPressed: stack.run(currentIndex)
                Keys.onEnterPressed: stack.run(currentIndex)
                Keys.onMenuPressed: if (currentItem) stack.menuFor(currentItem)
                transform: Translate { id: shift }
                NumberAnimation { id: rise; target: shift; property: "y"; from: Shared.lively ? 26 : 0; to: 0; duration: 260; easing.type: Easing.OutCubic }

                PC.Label {
                    anchors.centerIn: parent
                    visible: grid.count === 0 && files.status !== Folder.FolderModel.Listing
                    text: i18n("Nothing here yet")
                    opacity: 0.7
                }
                delegate: Item {
                    id: file

                    required property int index
                    required property string display
                    required property var decoration
                    required property url url

                    width: stack.cell
                    height: stack.cell
                    Accessible.role: Accessible.Button
                    Accessible.name: display
                    Accessible.onPressAction: stack.run(index)

                    Drag.dragType: Drag.Automatic
                    Drag.supportedActions: Qt.CopyAction | Qt.MoveAction | Qt.LinkAction
                    Drag.mimeData: ({ "text/uri-list": url.toString().replace(/[^\x21-\x7e]+|"/g, encodeURIComponent) + "\r\n" })
                    Drag.active: pull.active
                    Drag.onDragFinished: stack.visible = false

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 3
                        radius: 16
                        color: Kirigami.Theme.textColor
                        opacity: touch.containsMouse || file.GridView.isCurrentItem && grid.activeFocus ? 0.13 : 0
                        Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
                    }
                    Kirigami.Icon {
                        id: face
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 10
                        width: 56
                        height: 56
                        roundToIconSize: false
                        animated: false
                        source: file.decoration
                        fallback: "unknown"
                        transform: Jelly { body: face; down: touch.pressed; amount: 1.4 }
                    }
                    PC.Label {
                        anchors { top: face.bottom; topMargin: 4; left: parent.left; right: parent.right; leftMargin: 7; rightMargin: 7 }
                        text: file.display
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
                        onPressed: face.grabToImage(shot => file.Drag.imageSource = shot.url)
                        onClicked: event => event.button === Qt.RightButton ? stack.menuFor(file) : stack.run(file.index)
                    }
                    DragHandler { // only starts the drag, the file itself stays in the grid
                        id: pull
                        target: null
                    }
                }
            }
        }
    }
}
