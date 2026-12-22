// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC
import "../../../../../hyaline/kit"

Item {
    id: page

    required property var island
    property bool active: false

    component Fade: Transition {
        NumberAnimation { properties: "opacity,scale"; to: 1; duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic }
        NumberAnimation { properties: "x,y"; duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic }
    }
    component BeadList: ListView {
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        add: Transition {
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Kirigami.Units.longDuration }
            NumberAnimation { property: "scale"; from: 0.85; to: 1; duration: Kirigami.Units.longDuration * 1.6; easing.type: Easing.OutBack }
        }
        remove: Transition {
            NumberAnimation { property: "opacity"; to: 0; duration: Kirigami.Units.longDuration }
            NumberAnimation { property: "scale"; to: 0.85; duration: Kirigami.Units.longDuration; easing.type: Easing.InCubic }
        }
        // Also finishes an interrupted add.
        displaced: Fade {}
    }

    RowLayout {
        anchors.fill: parent
        spacing: 10
        uniformCellSizes: true

        // ======== weather ========
        Card {
            Layout.fillWidth: true
            Layout.fillHeight: true
            WeatherFace {
                anchors.fill: parent
                anchors.margins: 12
                active: page.active
            }
        }

        // ======== to-do ========
        Card {
            Layout.fillWidth: true
            Layout.fillHeight: true

            // Shared.tasks is replaced on every change; this keeps the rows that stayed, so only
            // the ones that came or went animate.
            ListModel {
                id: rows
                function sync() {
                    const next = Shared.tasks;
                    let head = 0;
                    while (head < Math.min(count, next.length) && get(head).label === next[head].text) {
                        head++;
                    }
                    let tail = 0;
                    while (tail < Math.min(count, next.length) - head && get(count - 1 - tail).label === next[next.length - 1 - tail].text) {
                        tail++;
                    }
                    if (count > head + tail) {
                        remove(head, count - head - tail);
                    }
                    for (let i = head; i < next.length - tail; i++) {
                        insert(i, { label: next[i].text, done: next[i].done });
                    }
                    next.forEach((t, i) => setProperty(i, "done", t.done));
                }
                Component.onCompleted: sync()
            }
            Connections {
                target: Shared
                function onTasksChanged() { rows.sync(); }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 24
                    PC.Label {
                        Layout.fillWidth: true
                        text: i18n("To-do")
                        font.pixelSize: 14
                        font.weight: Font.DemiBold
                    }
                    PC.Label {
                        readonly property int open: Shared.tasks.filter(t => !t.done).length
                        visible: Shared.tasks.length > 0
                        text: open ? i18n("%1 left", open) : i18n("All done")
                        color: open ? Kirigami.Theme.textColor : Kirigami.Theme.positiveTextColor
                        opacity: open ? 0.6 : 1
                        font.pixelSize: 11
                        font.features: { "tnum": 1 }
                    }
                }
                BeadList {
                    id: todo
                    model: rows
                    spacing: 2

                    TodayEmpty {
                        anchors.centerIn: parent
                        width: parent.width - 16
                        shown: rows.count === 0
                        glyph: "check"
                        title: i18n("Nothing to do")
                        hint: i18n("Write down the next small thing below.")
                    }
                    delegate: Item {
                        id: task
                        required property int index
                        required property string label
                        required property bool done
                        readonly property bool near: over.hovered || line.visualFocus || bin.visualFocus

                        width: ListView.view.width
                        implicitHeight: Math.max(36, words.implicitHeight + 16)
                        HoverHandler { id: over }

                        DropButton {
                            id: line
                            anchors.fill: parent
                            radius: 12
                            tint: "transparent"
                            hoverTint: Shared.ink(Kirigami.Theme.textColor, 0.08)
                            strength: task.near || down ? 0.7 : 0
                            Accessible.name: task.label
                            Accessible.role: Accessible.CheckBox
                            Accessible.checkable: true
                            Accessible.checked: task.done
                            onActiveFocusChanged: if (activeFocus) todo.positionViewAtIndex(task.index, ListView.Contain)
                            onClicked: {
                                bead.splash(bead.width / 2, bead.height / 2);
                                Shared.toggleTask(task.index);
                            }
                            Keys.onDeletePressed: Shared.removeTask(task.index)

                            Drop {
                                id: bead
                                x: 7
                                y: 8
                                width: 20
                                height: 20
                                tint: task.done ? Kirigami.Theme.positiveTextColor : Shared.ink(Kirigami.Theme.textColor, 0.14)
                                Glyph {
                                    anchors.centerIn: parent
                                    size: 12
                                    name: "check"
                                    color: "#12141b"
                                    opacity: task.done ? 1 : 0
                                    scale: task.done ? 1 : 0.3
                                    Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
                                    Behavior on scale { NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutBack; easing.overshoot: 2.5 } }
                                }
                            }
                            PC.Label {
                                id: words
                                anchors.left: bead.right
                                anchors.leftMargin: 9
                                anchors.right: parent.right
                                anchors.rightMargin: 28
                                anchors.verticalCenter: parent.verticalCenter
                                text: task.label
                                textFormat: Text.PlainText
                                wrapMode: Text.Wrap
                                font.pixelSize: 13
                                font.strikeout: task.done
                                opacity: task.done ? 0.45 : 1
                                Behavior on opacity { NumberAnimation { duration: Kirigami.Units.longDuration } }
                            }
                        }
                        GlyphButton {
                            id: bin
                            anchors.right: parent.right
                            anchors.rightMargin: 4
                            anchors.verticalCenter: parent.verticalCenter
                            plain: true
                            size: 24
                            glyph: "close"
                            glyphSize: 11
                            text: i18n("Remove")
                            Accessible.name: i18n("Remove %1", task.label)
                            opacity: task.near ? 0.85 : 0
                            onClicked: Shared.removeTask(task.index)
                        }
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    PC.TextField {
                        id: entry
                        function submit() {
                            if (text.trim()) {
                                Shared.addTask(text.trim());
                                clear();
                                todo.positionViewAtEnd();
                            }
                        }
                        Layout.fillWidth: true
                        implicitHeight: 34
                        leftPadding: 13
                        rightPadding: 13
                        placeholderText: i18n("Add a task")
                        Accessible.name: placeholderText
                        maximumLength: 200
                        font.pixelSize: 13
                        onAccepted: submit()
                        background: Rectangle {
                            radius: height / 2
                            color: Shared.well(Kirigami.Theme.textColor, 0.28)
                            border.width: entry.activeFocus ? 2 : 1
                            border.color: entry.activeFocus ? Kirigami.Theme.focusColor : Shared.ink(Kirigami.Theme.textColor, 0.08)
                        }
                    }
                    GlyphButton {
                        size: 34
                        glyph: "plus"
                        glyphSize: 14
                        on: entry.text.trim().length > 0
                        text: i18n("Add task")
                        onClicked: {
                            entry.submit();
                            entry.forceActiveFocus();
                        }
                    }
                }
            }
        }
    }
}
