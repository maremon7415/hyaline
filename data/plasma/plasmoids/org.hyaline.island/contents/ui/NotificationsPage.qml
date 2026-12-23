// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami
import org.kde.notificationmanager as Notifications
import org.kde.plasma.components as PC
import "../../../../../hyaline/kit"

// Everything apps said, stacked by app. Swipe a card sideways to throw it away.
Item {
    id: page

    required property var island
    property bool active: false

    readonly property var history: island.notifications
    readonly property var settings: island.notificationSettings
    readonly property date quietUntil: settings.notificationsInhibitedUntil
    readonly property bool quiet: !isNaN(quietUntil.getTime()) && quietUntil > island.now

    function beQuiet(until) {
        settings.notificationsInhibitedUntil = until;
        if (!until) {
            settings.revokeApplicationInhibitions();
        }
        settings.save();
    }
    function hours(count) {
        return new Date(Date.now() + count * 3600000);
    }
    function morning() {
        const now = new Date();
        return new Date(now.getFullYear(), now.getMonth(), now.getDate() + (now.getHours() < 7 ? 0 : 1), 8);
    }
    function seen() {
        history.lastRead = new Date();
    }

    onActiveChanged: if (active) seen()

    // Plasma can stack by app too, but in 6.8.4 its stacked list loses its order when one of them is closed.
    // So the stacks are made here from the plain list: `rows` holds "app …" and "note …" keys in the order shown.
    readonly property int stackLimit: 2
    property var unfolded: [] // apps that show all of theirs
    property var notes: ({}) // by id
    property var stacks: ({}) // notes by app, newest first

    function appOf(note) {
        return note.model.desktopEntry || note.model.notifyRcName || note.model.applicationName || "";
    }
    function arrange() {
        const byId = {};
        const byApp = {};
        const order = [];
        for (let i = 0; i < letters.count; ++i) {
            const note = letters.objectAt(i);
            if (note?.model) {
                const app = appOf(note);
                byId[note.noteId] = note;
                if (!byApp[app]) {
                    byApp[app] = [];
                    order.push(app);
                }
                byApp[app].push(note);
            }
        }
        notes = byId;
        stacks = byApp;
        const wanted = order.reduce((all, app) => all.concat(byApp[app].length > 1 ? "app " + app : [],
            byApp[app].slice(0, unfolded.includes(app) ? undefined : stackLimit).map(n => "note " + n.noteId)), []);
        for (let i = rows.count - 1; i >= 0; --i) {
            if (!wanted.includes(rows.get(i).key)) {
                rows.remove(i);
            }
        }
        wanted.forEach((key, i) => {
            let at = i;
            while (at < rows.count && rows.get(at).key !== key) {
                at++;
            }
            if (at === rows.count) {
                rows.insert(i, { key: key });
            } else if (at !== i) {
                rows.move(at, i, 1);
            }
        });
    }
    // clear() of the model keeps the ones still on screen.
    function closeAll(list) {
        list.map(n => n.index).sort((a, b) => b - a).forEach(row => history.close(history.index(row, 0)));
    }
    onUnfoldedChanged: arrange()

    Opener {
        id: opener
        island: page.island
        active: page.active
    }

    ListModel { id: rows }
    Instantiator {
        id: letters
        model: page.history
        delegate: QtObject {
            required property var model
            required property int index
            // Plasma numbers jobs and notifications apart, each from 1
            readonly property string noteId: (model.type === Notifications.Notifications.JobType ? "job " : "") + (model.notificationId ?? "")
        }
        onObjectAdded: Qt.callLater(page.arrange)
        onObjectRemoved: Qt.callLater(page.arrange)
    }
    Connections {
        target: page.history
        function onCountChanged() {
            if (page.active) {
                page.seen();
            }
        }
    }

    RowLayout {
        anchors.fill: parent
        spacing: 10

        // ======== the stack ========
        Card {
            Layout.fillWidth: true
            Layout.fillHeight: true

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 26
                    PC.Label {
                        Layout.fillWidth: true
                        text: i18n("Notifications")
                        font.pixelSize: 14
                        font.weight: Font.DemiBold
                    }
                    DropButton {
                        id: sweep
                        visible: feed.count > 0
                        implicitHeight: 26
                        implicitWidth: sweepText.implicitWidth + 24
                        text: i18n("Clear all")
                        Accessible.name: i18n("Clear all notifications")
                        onClicked: page.closeAll(Object.values(page.notes))
                        contentItem: PC.Label {
                            id: sweepText
                            text: sweep.text
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                    }
                }

                ListView {
                    id: feed
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 6
                    boundsBehavior: Flickable.StopAtBounds
                    model: rows
                    add: Transition {
                        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Kirigami.Units.longDuration }
                        NumberAnimation { property: "scale"; from: 0.85; to: 1; duration: Kirigami.Units.longDuration * 1.6; easing.type: Easing.OutBack }
                    }
                    remove: Transition {
                        NumberAnimation { property: "opacity"; to: 0; duration: Kirigami.Units.longDuration }
                    }
                    displaced: Transition { // also finishes an interrupted add
                        NumberAnimation { properties: "opacity,scale"; to: 1; duration: Kirigami.Units.longDuration }
                        NumberAnimation { properties: "x,y"; duration: Kirigami.Units.longDuration * 1.4; easing.type: Easing.OutCubic }
                    }

                    TodayEmpty {
                        anchors.centerIn: parent
                        width: parent.width - 32
                        shown: feed.count === 0
                        glyph: "bell"
                        title: i18n("All caught up")
                        hint: i18n("What your apps tell you is kept here.")
                    }
                    delegate: Loader {
                        id: row
                        required property string key
                        required property int index
                        readonly property bool header: key.startsWith("app ")
                        readonly property string name: key.slice(key.indexOf(" ") + 1)
                        readonly property var stack: header ? page.stacks[name] ?? [] : []
                        readonly property var note: (header ? stack[0] : page.notes[name]) ?? null
                        width: ListView.view.width
                        sourceComponent: header ? stackHead : letter
                        z: item?.away ? 1 : 0
                    }
                }
            }
        }

        // ======== quiet time ========
        ColumnLayout {
            Layout.preferredWidth: 196
            Layout.maximumWidth: 196
            Layout.fillHeight: true
            spacing: 10

            Card {
                Layout.fillWidth: true
                implicitHeight: quietBox.implicitHeight + 24
                ColumnLayout {
                    id: quietBox
                    x: 12
                    y: 12
                    width: parent.width - 24
                    spacing: 8

                    ToggleRow {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 38
                        glyph: page.quiet ? "bell-off" : "bell"
                        title: i18n("Do not disturb")
                        subtitle: !page.quiet ? i18n("Off")
                            : page.quietUntil - page.island.now > 7 * 24 * 3600000 ? i18n("Until you turn it off")
                            : i18n("Until %1", Shared.time(page.quietUntil, false))
                        on: page.quiet
                        tint: "#8e7bff"
                        onToggled: page.beQuiet(page.quiet ? undefined : page.hours(24 * 365))
                    }
                    Repeater {
                        model: [
                            { label: i18n("For 1 hour"), until: () => page.hours(1) },
                            { label: i18n("For 4 hours"), until: () => page.hours(4) },
                            { label: i18n("Until tomorrow morning"), until: () => page.morning() }
                        ]
                        DropButton {
                            id: span
                            required property var modelData
                            Layout.fillWidth: true
                            implicitHeight: 30
                            text: modelData.label
                            onClicked: page.beQuiet(modelData.until())
                            contentItem: PC.Label {
                                text: span.text
                                font.pixelSize: 12
                                elide: Text.ElideRight
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }
                        }
                    }
                }
            }
            Card {
                Layout.fillWidth: true
                implicitHeight: 62
                ToggleRow {
                    anchors.fill: parent
                    anchors.margins: 12
                    glyph: page.settings.notificationSoundsInhibited ? "volume-muted" : "volume-2"
                    title: i18n("Sounds")
                    subtitle: on ? i18n("On") : i18n("Silent")
                    on: !page.settings.notificationSoundsInhibited
                    onToggled: {
                        page.settings.notificationSoundsInhibited = on;
                        page.settings.save();
                    }
                }
            }
            Item { Layout.fillHeight: true }
            DropButton {
                id: more
                Layout.fillWidth: true
                implicitHeight: 34
                text: i18n("Choose per app…")
                Accessible.name: i18n("Notification settings per app")
                onClicked: {
                    page.island.expanded = false;
                    KCM.KCMLauncher.openSystemSettings("kcm_notifications");
                }
                contentItem: PC.Label {
                    text: more.text
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }
        }
    }

    Component {
        id: stackHead
        Item {
            id: head
            readonly property var model: parent?.note?.model ?? ({})
            readonly property string app: parent?.name ?? ""
            readonly property int hidden: (parent?.stack.length ?? 0) - page.stackLimit
            readonly property bool open: page.unfolded.includes(app)
            implicitHeight: 28
            Kirigami.Icon {
                x: 4
                anchors.verticalCenter: parent.verticalCenter
                width: 18
                height: 18
                source: head.model?.applicationIconName || (typeof head.model?.iconName === "string" ? head.model?.iconName : "") || "hyaline-bell-symbolic"
                fallback: "hyaline-bell-symbolic"
            }
            PC.Label {
                x: 30
                width: fold.x - x - 6
                anchors.verticalCenter: parent.verticalCenter
                text: head.model?.applicationName || i18n("System")
                textFormat: Text.PlainText
                font.pixelSize: 12
                font.weight: Font.DemiBold
                elide: Text.ElideRight
                opacity: 0.9
            }
            GlyphButton {
                id: fold
                anchors.right: wipe.left
                anchors.verticalCenter: parent.verticalCenter
                visible: head.hidden > 0
                plain: true
                size: 24
                glyph: "chevron-right"
                rotation: head.open ? -90 : 90
                text: head.open ? i18n("Show less") : i18np("Show 1 more", "Show %1 more", head.hidden)
                onClicked: page.unfolded = head.open ? page.unfolded.filter(a => a !== head.app) : [...page.unfolded, head.app]
                Behavior on rotation { NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic } }
            }
            GlyphButton {
                id: wipe
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                plain: true
                size: 24
                glyph: "close"
                glyphSize: 10
                text: i18n("Clear this app")
                onClicked: page.closeAll(head.parent.stack)
            }
        }
    }

    Component {
        id: letter
        Item {
            id: note
            readonly property var model: parent?.note?.model ?? ({})
            readonly property string body: page.island.plain(model?.body ?? "")
            readonly property bool job: model?.type === Notifications.Notifications.JobType
            readonly property bool running: job && model?.jobState !== Notifications.Notifications.JobStateStopped
            readonly property bool near: hover.hovered || shut.visualFocus
            readonly property bool away: face.x !== 0
            property bool wide: false // shows the whole text

            function throwAway() {
                page.closeAll(parent.note && !running ? [parent.note] : []); // Plasma keeps a running job
            }
            function open() {
                opener.open(page.history, page.history.index(parent.note.index, 0), model, throwAway, () => wide = !wide);
            }

            implicitHeight: Math.max(50, texts.implicitHeight + 18)
            Accessible.role: Accessible.ListItem
            Accessible.name: [model?.applicationName, model?.summary, body].filter(Boolean).join(", ")

            Glyph { // what lies under a card that is being thrown away
                anchors.verticalCenter: parent.verticalCenter
                x: face.x > 0 ? 14 : parent.width - width - 14
                name: "trash"
                size: 16
                color: Kirigami.Theme.negativeTextColor
                visible: note.away
                opacity: Math.min(1, Math.abs(face.x) / 90)
            }
            Rectangle {
                id: face
                width: parent.width
                height: parent.height
                radius: 14
                color: Shared.ink(Kirigami.Theme.textColor, note.near ? 0.11 : 0.06)
                opacity: 1 - Math.min(0.6, Math.abs(x) / 300)
                Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }
                HoverHandler { id: hover }
                TapHandler { onTapped: note.open() }
                TapHandler {
                    acceptedButtons: Qt.MiddleButton
                    onTapped: note.throwAway()
                }
                DragHandler {
                    id: swipe
                    enabled: !note.running
                    yAxis.enabled: false
                    onActiveChanged: {
                        if (!active) {
                            const gone = Math.abs(face.x) > 90;
                            settle.to = gone ? Math.sign(face.x) * face.width : 0;
                            settle.gone = gone;
                            settle.start();
                        }
                    }
                }
                NumberAnimation {
                    id: settle
                    property bool gone: false
                    target: face
                    property: "x"
                    duration: Kirigami.Units.longDuration * 1.2
                    easing.type: gone ? Easing.OutCubic : Easing.OutBack
                    onFinished: if (gone) note.throwAway()
                }

                NoteIcon {
                    x: 10
                    y: 10
                    width: 30
                    height: 30
                    image: note.model?.image
                    icon: note.model?.applicationIconName || (typeof note.model?.iconName === "string" ? note.model?.iconName : "")
                }
                ColumnLayout {
                    id: texts
                    x: 50
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 60
                    spacing: 1
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        PC.Label {
                            id: title
                            Layout.fillWidth: true
                            text: note.model?.summary ?? ""
                            textFormat: Text.PlainText
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                            wrapMode: Text.Wrap
                            maximumLineCount: note.wide ? 6 : note.body ? 1 : 2
                            elide: Text.ElideRight
                        }
                        PC.Label {
                            Layout.alignment: Qt.AlignTop
                            text: note.running ? i18n("%1%", note.model?.percentage) : page.island.ago(note.model?.updated ?? note.model?.created)
                            font.pixelSize: 11
                            font.features: { "tnum": 1 }
                            opacity: note.near ? 0 : 0.55
                        }
                    }
                    PC.Label {
                        id: message
                        Layout.fillWidth: true
                        Layout.rightMargin: 12 // beside the arrow
                        visible: text.length > 0
                        text: note.body
                        textFormat: Text.PlainText
                        font.pixelSize: 12
                        opacity: 0.8
                        wrapMode: Text.Wrap
                        maximumLineCount: note.wide ? 20 : 2
                        elide: Text.ElideRight
                    }
                    Rectangle {
                        visible: note.running
                        Layout.fillWidth: true
                        Layout.topMargin: 5
                        implicitHeight: 5
                        radius: 2.5
                        color: Shared.ink(Kirigami.Theme.textColor, 0.14)
                        Rectangle {
                            width: Math.max(height, parent.width * (note.model?.percentage ?? 0) / 100)
                            height: parent.height
                            radius: parent.radius
                            color: Shared.mark(Kirigami.Theme.highlightColor, Kirigami.Theme.textColor)
                        }
                    }
                    Row {
                        visible: actions.count > 0
                        Layout.topMargin: 6
                        spacing: 6
                        Repeater {
                            id: actions
                            model: {
                                const labels = note.model?.actionLabels ?? [];
                                return Array.from(note.model?.actionNames ?? [], (name, i) => ({ name: name, label: labels[i] || name }));
                            }
                            DropButton {
                                id: action
                                required property var modelData
                                implicitHeight: 26
                                implicitWidth: Math.min(150, actionText.implicitWidth + 24)
                                text: modelData.label
                                tint: Shared.ink(Kirigami.Theme.textColor, 0.13)
                                onClicked: opener.act(page.history, page.history.index(note.parent.note.index, 0), note.model, modelData.name)
                                contentItem: PC.Label {
                                    id: actionText
                                    text: action.text
                                    textFormat: Text.PlainText
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                }
                            }
                        }
                    }
                }
                GlyphButton {
                    id: more
                    visible: note.wide || title.truncated || message.truncated
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: 5
                    plain: true
                    size: 24
                    glyph: "chevron-right"
                    glyphSize: 10
                    rotation: note.wide ? -90 : 90
                    text: note.wide ? i18n("Show less") : i18n("Show all of it")
                    onClicked: note.wide = !note.wide
                }
                GlyphButton {
                    id: shut
                    visible: !note.running
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 5
                    size: 24
                    glyph: "close"
                    glyphSize: 10
                    text: i18n("Dismiss")
                    Accessible.name: i18n("Dismiss %1", note.model?.summary ?? "")
                    opacity: note.near ? 1 : 0
                    onActiveFocusChanged: if (activeFocus) feed.positionViewAtIndex(note.parent.index, ListView.Contain)
                    onClicked: note.throwAway()
                }
            }
        }
    }
}
