// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.kwin as KWin
import org.kde.plasma.components as PC
import org.kde.plasma.core as PlasmaCore

// Alt+Tab: a strip of glass with one large icon per window. No thumbnails: KWin already
// shows the chosen window itself behind the strip, and icons are there on the first frame.
KWin.TabBoxSwitcher {
    id: tabBox

    currentIndex: strip.object?.currentIndex ?? currentIndex

    Instantiator {
        id: strip
        active: tabBox.visible
        delegate: Strip {}
    }

    component Strip: PlasmaCore.Dialog {
        id: dialog

        property alias currentIndex: list.currentIndex
        readonly property rect area: tabBox.screenGeometry
        // Icons shrink before the strip has to scroll.
        readonly property int cell: Math.max(68, Math.min(108, Math.floor((area.width * 0.86 - 40) / Math.max(1, list.count))))

        location: PlasmaCore.Types.Floating
        flags: Qt.ToolTip | Qt.X11BypassWindowManagerHint
        visible: tabBox.visible
        x: area.x + (area.width - width) / 2
        y: area.y + (area.height - height) / 2

        mainItem: Item {
            id: face
            readonly property bool light: Kirigami.Theme.textColor.hslLightness < 0.5
            // "Report — Writer" reads as app and title; a caption without a dash is only a name.
            readonly property var words: (list.currentItem?.caption ?? "").split(/ [—–-] /)
            readonly property string app: words[words.length - 1]
            readonly property string title: words.slice(0, -1).join(" — ")

            width: Math.max(260, Math.min(list.count * dialog.cell, dialog.area.width * 0.86)) + 8
            height: dialog.cell + 50

            ListView {
                id: list
                anchors.horizontalCenter: parent.horizontalCenter
                y: 4
                width: Math.min(contentWidth, parent.width - 8)
                height: dialog.cell
                orientation: ListView.Horizontal
                boundsBehavior: Flickable.StopAtBounds
                clip: contentWidth > width
                focus: true
                keyNavigationWraps: true
                model: tabBox.model
                currentIndex: tabBox.currentIndex
                highlightMoveDuration: Kirigami.Units.shortDuration
                highlightMoveVelocity: -1

                highlight: Item {
                    Rectangle {
                        anchors { fill: parent; margins: 2 }
                        radius: 22
                        gradient: Gradient {
                            GradientStop { position: 0; color: Qt.alpha(Kirigami.Theme.textColor, face.light ? 0.10 : 0.30) }
                            GradientStop { position: 1; color: Qt.alpha(Kirigami.Theme.textColor, face.light ? 0.06 : 0.13) }
                        }
                        border { width: 1; color: Qt.alpha(Kirigami.Theme.textColor, face.light ? 0.14 : 0.34) }
                    }
                }
                delegate: Item {
                    required property int index
                    required property var model
                    readonly property string caption: model.caption ?? ""

                    width: dialog.cell
                    height: dialog.cell
                    Accessible.role: Accessible.ListItem
                    Accessible.name: caption

                    Kirigami.Icon {
                        anchors.centerIn: parent
                        width: Math.round(dialog.cell * 0.72)
                        height: width
                        roundToIconSize: false
                        animated: false
                        source: parent.model.icon
                        opacity: parent.model.minimized ? 0.5 : 1
                    }
                    TapHandler {
                        onTapped: list.model.activate(parent.index)
                    }
                }
            }

            Rectangle { // shade, so the name reads on a white wallpaper too
                anchors { fill: label; leftMargin: -14; rightMargin: -14; topMargin: -5; bottomMargin: -5 }
                visible: label.visible
                radius: height / 2
                color: face.light ? Qt.rgba(1, 1, 1, 0.62) : Qt.rgba(0, 0, 0, 0.42)
                border { width: 1; color: Qt.alpha(Kirigami.Theme.textColor, 0.10) }
            }
            Row {
                id: label
                readonly property real room: parent.width - 44

                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 9 }
                spacing: 8
                visible: list.count > 0
                PC.Label {
                    id: app
                    width: Math.min(implicitWidth, label.room * (more.visible ? 0.6 : 1))
                    text: label.parent.app
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    font { pixelSize: 14; weight: Font.DemiBold }
                }
                PC.Label {
                    id: more
                    visible: text !== ""
                    width: Math.min(implicitWidth, label.room - app.width - label.spacing)
                    anchors.baseline: app.baseline
                    text: label.parent.title
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    font.pixelSize: 13
                    opacity: 0.8
                }
            }
            PC.Label {
                anchors.centerIn: parent
                visible: list.count === 0
                text: i18nd("kwin", "No open windows")
            }

            Connections {
                target: tabBox
                function onCurrentIndexChanged() {
                    list.currentIndex = tabBox.currentIndex;
                }
            }
            Keys.onLeftPressed: list.decrementCurrentIndex()
            Keys.onRightPressed: list.incrementCurrentIndex()
        }

        onSceneGraphError: () => {
            // Left empty on purpose: without a handler Qt Quick aborts KWin on a graphics reset.
        }
    }
}
