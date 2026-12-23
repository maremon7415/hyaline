// SPDX-License-Identifier: GPL-3.0-or-later
import QtCore
import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import "../../../../../hyaline/kit"

PlasmoidItem {
    id: root

    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: (Shared.widgetCards ? PlasmaCore.Types.DefaultBackground : PlasmaCore.Types.ShadowBackground) | PlasmaCore.Types.ConfigurableBackground
    Plasmoid.contextualActions: [CustomizeAction { part: "notes" }]

    // The checklist is the one in the island's Today page. The note belongs to this widget.
    Settings {
        id: store
        category: "Widget" + (Plasmoid.configuration.noteId || Plasmoid.id) // a widget that was moved or switched off gets its note back
        location: StandardPaths.writableLocation(StandardPaths.GenericConfigLocation) + "/hyaline-notesrc"
        property string note: ""
        property int page: 0
        // New keys go last: at load, Qt resets every key that is declared after one missing in the file.
    }

    fullRepresentation: ColumnLayout {
        id: card

        property string undo // the list before the last removal
        property string mine // the list as this widget last wrote or read it
        readonly property int done: Shared.tasks.filter(t => t.done).length
        readonly property int open: Shared.tasks.length - done

        Layout.minimumWidth: 176
        Layout.minimumHeight: 128
        Layout.preferredWidth: 320
        Layout.preferredHeight: 320
        spacing: 8

        function save(was) { // "was" is what Undo brings back; any other change ends the offer
            const next = [];
            for (let i = 0; i < rows.count; ++i) {
                next.push({ text: rows.get(i).label, done: rows.get(i).done });
            }
            mine = JSON.stringify(next.filter(t => t.text.trim()));
            Shared.tasksJson = mine;
            undo = was ?? "";
            if (undo) {
                forget.restart();
            }
        }
        function load() {
            mine = Shared.tasksJson;
            // Only the rows that differ are touched, so the rest keeps its place, focus and animation.
            const next = Shared.tasks;
            const same = (a, b) => rows.get(a).label === next[b].text;
            let head = 0;
            while (head < Math.min(rows.count, next.length) && same(head, head)) {
                head++;
            }
            let tail = 0;
            while (tail < Math.min(rows.count, next.length) - head && same(rows.count - 1 - tail, next.length - 1 - tail)) {
                tail++;
            }
            if (rows.count > head + tail) {
                rows.remove(head, rows.count - head - tail);
            }
            for (let i = head; i < next.length - tail; ++i) {
                rows.insert(i, { label: next[i].text, done: next[i].done });
            }
            next.forEach((t, i) => rows.setProperty(i, "done", t.done));
        }
        function remove(i) {
            const was = Shared.tasksJson;
            rows.remove(i);
            save(was);
        }
        function clearDone() {
            const was = Shared.tasksJson;
            for (let i = rows.count - 1; i >= 0; --i) {
                if (rows.get(i).done) {
                    rows.remove(i);
                }
            }
            save(was);
        }

        ListModel { id: rows }
        Shade { applet: root }
        Component.onCompleted: load()
        Connections { // the note of an earlier widget arrives just after this one is made
            target: Plasmoid.configuration
            function onNoteIdChanged() {
                note.text = store.note;
                tabs.current = store.page;
            }
        }
        Connections {
            target: Shared
            function onTasksChanged() { // not onTasksJsonChanged: that one comes before `tasks` is up to date
                if (Shared.tasksJson !== card.mine) { // changed in the island
                    card.undo = "";
                    card.load();
                }
            }
        }
        Timer {
            id: forget
            interval: 7000
            onTriggered: card.undo = ""
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            GooTabs {
                id: tabs
                Layout.preferredWidth: Math.min(168, card.width * 0.56)
                implicitHeight: 30
                labels: [i18n("To-do"), i18n("Note")]
                onCurrentChanged: store.page = current
                Component.onCompleted: current = store.page
            }
            Item { Layout.fillWidth: true }
            WordButton {
                visible: tabs.current === 0 && (card.undo.length > 0 || card.done > 0)
                Layout.maximumWidth: card.width * 0.38
                size: 26
                text: card.undo ? i18n("Undo") : i18n("Clear done")
                onClicked: {
                    if (card.undo) {
                        Shared.tasksJson = card.undo;
                        card.undo = "";
                    } else {
                        card.clearDone();
                    }
                }
            }
            PC.Label {
                visible: tabs.current === 0 && card.done === 0 && !card.undo && card.open > 0
                text: i18n("%1 left", card.open)
                font.pixelSize: 12
                font.features: { "tnum": 1 }
                opacity: 0.8
            }
        }

        // ======== checklist ========
        Item {
            visible: tabs.current === 0
            Layout.fillWidth: true
            Layout.fillHeight: true

            Empty {
                anchors.fill: parent
                visible: rows.count === 0
                glyph: "check"
                title: i18n("Nothing to do")
                hint: i18n("Write the next small thing below.")
            }
            ListView {
                id: list
                anchors.fill: parent
                model: rows
                clip: true
                spacing: 2
                boundsBehavior: Flickable.StopAtBounds
                keyNavigationEnabled: false
                QQC.ScrollBar.vertical: PC.ScrollBar { policy: list.contentHeight > list.height ? QQC.ScrollBar.AsNeeded : QQC.ScrollBar.AlwaysOff }

                add: Transition {
                    NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Kirigami.Units.longDuration }
                    NumberAnimation { property: "scale"; from: 0.9; to: 1; duration: Kirigami.Units.longDuration * 1.6; easing.type: Easing.OutBack }
                }
                remove: Transition { NumberAnimation { property: "opacity"; to: 0; duration: Kirigami.Units.longDuration } }
                displaced: Transition {
                    NumberAnimation { property: "y"; duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic }
                    NumberAnimation { properties: "opacity,scale"; to: 1; duration: Kirigami.Units.longDuration } // finishes an interrupted add
                }

                delegate: Item {
                    id: task
                    required property int index
                    required property string label
                    required property bool done

                    width: ListView.view.width
                    implicitHeight: Math.max(32, words.implicitHeight + 12)
                    HoverHandler { id: over }

                    PC.AbstractButton {
                        id: tick
                        width: 32
                        height: 32
                        hoverEnabled: true
                        Accessible.role: Accessible.CheckBox
                        Accessible.name: task.label
                        Accessible.checkable: true
                        Accessible.checked: task.done
                        onActiveFocusChanged: if (activeFocus) list.positionViewAtIndex(task.index, ListView.Contain)
                        onClicked: {
                            bead.splash(11, 11);
                            rows.setProperty(task.index, "done", !task.done);
                            card.save();
                        }
                        Keys.onReturnPressed: click()
                        Keys.onDeletePressed: card.remove(task.index)
                        transform: Jelly { body: tick; down: tick.down }

                        contentItem: Item {
                            Drop {
                                id: bead
                                anchors.centerIn: parent
                                width: 24
                                height: 24
                                tint: task.done ? "#34c97e" : Shared.ink(Kirigami.Theme.textColor, tick.hovered ? 0.34 : 0.16)
                                Glyph {
                                    anchors.centerIn: parent
                                    size: 14
                                    name: "check"
                                    color: "white"
                                    opacity: task.done ? 1 : 0
                                    scale: task.done ? 1 : 0.3
                                    Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
                                    Behavior on scale { NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutBack; easing.overshoot: 2.5 } }
                                }
                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: -1
                                    radius: height / 2
                                    color: "transparent"
                                    border.width: tick.visualFocus ? 2 : task.done ? 0 : 1.2
                                    border.color: tick.visualFocus ? Kirigami.Theme.focusColor : Shared.ink(Kirigami.Theme.textColor, 0.55)
                                }
                            }
                        }
                    }
                    // Always editable: click the words and type.
                    TextEdit {
                        id: words
                        anchors { left: tick.right; leftMargin: 6; right: parent.right; rightMargin: 28; top: parent.top; bottom: parent.bottom } // the whole row takes the click
                        verticalAlignment: TextEdit.AlignVCenter
                        text: task.label
                        textFormat: TextEdit.PlainText
                        wrapMode: TextEdit.Wrap
                        color: Kirigami.Theme.textColor
                        selectionColor: Kirigami.Theme.highlightColor
                        selectByMouse: true
                        font.family: Kirigami.Theme.defaultFont.family
                        font.pixelSize: 14
                        font.weight: Font.Medium
                        font.strikeout: task.done && !activeFocus
                        opacity: task.done ? 0.55 : 1
                        activeFocusOnTab: false
                        Accessible.name: i18n("Edit %1", task.label)
                        Behavior on opacity { NumberAnimation { duration: Kirigami.Units.longDuration } }

                        property string before
                        function store() {
                            const next = text.replace(/\s+/g, " ").trim().slice(0, 200);
                            if (next && next !== task.label) {
                                rows.setProperty(task.index, "label", next);
                                card.save();
                            }
                            return next;
                        }
                        onTextChanged: if (activeFocus && !draft.running) draft.start()
                        onActiveFocusChanged: {
                            if (activeFocus) {
                                before = task.label;
                                text = text; // unbound, or the draft save would write back into the line being typed
                            } else if (store()) {
                                text = Qt.binding(() => task.label);
                            } else {
                                Qt.callLater(card.remove, task.index); // emptied
                            }
                        }
                        Timer { // a crash in the middle of a line costs a second of typing
                            id: draft
                            interval: 1000
                            onTriggered: if (words.activeFocus) words.store()
                        }
                        Keys.onReturnPressed: entry.forceActiveFocus()
                        Keys.onEnterPressed: entry.forceActiveFocus()
                        Keys.onTabPressed: nextItemInFocusChain().forceActiveFocus(Qt.TabFocusReason)
                        Keys.onBacktabPressed: nextItemInFocusChain(false).forceActiveFocus(Qt.BacktabFocusReason)
                        Keys.onEscapePressed: {
                            text = before;
                            entry.forceActiveFocus();
                        }
                    }
                    GlyphButton {
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        plain: true
                        size: 26
                        glyph: "close"
                        glyphSize: 12
                        text: i18n("Remove")
                        Accessible.name: i18n("Remove %1", task.label)
                        opacity: over.hovered || visualFocus ? 0.9 : 0
                        onClicked: card.remove(task.index)
                    }
                }
            }
        }
        QQC.TextField {
            id: entry
            visible: tabs.current === 0
            Layout.fillWidth: true
            implicitHeight: 36
            leftPadding: 38
            rightPadding: 14
            placeholderText: i18n("Add an item")
            placeholderTextColor: Qt.alpha(Kirigami.Theme.textColor, 0.75)
            color: Kirigami.Theme.textColor
            Accessible.name: placeholderText
            maximumLength: 200
            font.pixelSize: 14
            onAccepted: {
                if (text.trim()) {
                    rows.append({ label: text.trim(), done: false });
                    card.save();
                    clear();
                    list.positionViewAtEnd();
                }
            }
            background: Rectangle {
                radius: height / 2
                color: Shared.pane(Kirigami.Theme.textColor, entry.activeFocus ? 0.5 : 0.30)
                border.width: entry.activeFocus ? 2 : 1
                border.color: entry.activeFocus ? Kirigami.Theme.focusColor : Shared.ink(Kirigami.Theme.textColor, 0.16)
                Glyph { x: 13; anchors.verticalCenter: parent.verticalCenter; size: 15; name: "plus"; opacity: 0.8 }
            }
        }

        // ======== note ========
        QQC.ScrollView {
            visible: tabs.current === 1
            Layout.fillWidth: true
            Layout.fillHeight: true
            QQC.ScrollBar.horizontal.policy: QQC.ScrollBar.AlwaysOff

            QQC.TextArea {
                id: note
                placeholderText: i18n("Write anything. It saves itself.")
                placeholderTextColor: Qt.alpha(Kirigami.Theme.textColor, 0.75)
                color: Kirigami.Theme.textColor
                selectionColor: Kirigami.Theme.highlightColor
                textFormat: TextEdit.PlainText
                wrapMode: TextEdit.Wrap
                selectByMouse: true
                font.pixelSize: 15
                font.weight: Font.Medium
                padding: 12
                Accessible.name: i18n("Note")
                Component.onCompleted: text = store.note
                onTextChanged: if (!writing.running) writing.start()
                Component.onDestruction: store.note = text
                background: Rectangle {
                    radius: 18
                    color: Shared.pane(Kirigami.Theme.textColor, note.activeFocus ? 0.20 : 0.12)
                    border.width: 1
                    border.color: note.activeFocus ? Kirigami.Theme.focusColor : Shared.ink(Kirigami.Theme.textColor, 0.14)
                    Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }
                }
            }
        }
        // Runs on while typing, so a crash costs a second of words at most.
        Timer {
            id: writing
            interval: 1000
            onTriggered: store.note = note.text
        }
    }
}
