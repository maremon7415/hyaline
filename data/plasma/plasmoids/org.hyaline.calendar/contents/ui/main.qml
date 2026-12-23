// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.clock as PlasmaClock
import org.kde.plasma.components as PC
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.plasma.workspace.calendar as PlasmaCalendar
import "../../../../../hyaline/kit"

PlasmoidItem {
    id: root

    readonly property string dayKey: clock.dateTime.toDateString() // changes once a day, the clock every minute
    property date today: new Date()
    property var picked: null // a date, or null for "whatever comes next"
    property var coming: [] // events of the picked day, or the next ones from today

    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: (Shared.widgetCards ? PlasmaCore.Types.DefaultBackground : PlasmaCore.Types.ShadowBackground) | PlasmaCore.Types.ConfigurableBackground
    Plasmoid.contextualActions: [CustomizeAction { part: "calendar" }]
    onDayKeyChanged: {
        today = clock.dateTime;
        home();
    }

    function home() {
        picked = null;
        month.resetToToday();
        Qt.callLater(gather);
    }
    function pick(date) {
        picked = date.toDateString() === dayKey ? null : date;
        month.goToYearAndMonth(date.getFullYear(), date.getMonth() + 1);
        Qt.callLater(gather);
    }
    function turn(by) {
        by > 0 ? month.nextMonth() : month.previousMonth();
    }
    function plusDays(date, n) {
        return new Date(date.getFullYear(), date.getMonth(), date.getDate() + n);
    }
    function daysTo(date) {
        return Math.round((plusDays(date, 0) - plusDays(today, 0)) / 864e5);
    }
    function away(date) {
        const n = daysTo(date);
        return n === 0 ? i18n("Today") : n === 1 ? i18n("Tomorrow") : n === -1 ? i18n("Yesterday") : n > 0 ? i18np("in 1 day", "in %1 days", n) : i18np("1 day ago", "%1 days ago", -n);
    }
    function gather() {
        const from = picked ?? today;
        const found = [];
        const seen = new Set();
        for (let i = 0; i < (picked ? 1 : 35) && found.length < 6; ++i) {
            const day = plusDays(from, i);
            for (const e of month.daysModel.eventsForDate(new Date(day.getFullYear(), day.getMonth(), day.getDate(), 12))) {
                const key = e.title + e.startDateTime.getTime();
                if (!seen.has(key) && (picked || e.isAllDay || e.endDateTime > clock.dateTime)) { // a trip of five days is one entry
                    seen.add(key);
                    found.push({ title: e.title, day: day, start: e.startDateTime, allDay: e.isAllDay, tint: e.eventColor });
                }
            }
        }
        if (picked || found.length > 0 || month.month === today.getMonth() + 1) { // other months are not loaded with today's events
            coming = found;
        }
    }

    PlasmaClock.Clock { id: clock }
    PlasmaCalendar.EventPluginsManager { id: plugins }
    Instantiator {
        // Holidays need no setup, PIM events exist only where Akonadi does.
        model: plugins.model
        delegate: QtObject {
            required property string pluginId
            readonly property bool wanted: pluginId === "pimevents" || pluginId === "holidaysevents" && Shared.holidays
            function apply() {
                const others = plugins.enabledPlugins.filter(p => p !== pluginId);
                if (wanted !== plugins.enabledPlugins.includes(pluginId)) {
                    plugins.enabledPlugins = wanted ? others.concat(pluginId) : others;
                }
            }
            onWantedChanged: apply()
            Component.onCompleted: apply()
        }
    }
    PlasmaCalendar.Calendar {
        id: month
        days: 7
        weeks: 6
        firstDayOfWeek: Shared.firstDay
        today: root.today
        Component.onCompleted: daysModel.setPluginsManager(plugins)
    }
    Connections {
        target: month.daysModel
        function onAgendaUpdated() { Qt.callLater(root.gather); }
    }

    fullRepresentation: Item {
        id: card

        readonly property bool wide: width >= 280 && width > height * 1.45 // the date beside the month
        readonly property bool tiny: !wide && (width < 210 || height < 210) // the date alone
        readonly property date shown: root.picked ?? root.today
        readonly property color accent: Kirigami.Theme.textColor.hslLightness > 0.5 ? Qt.lighter(Kirigami.Theme.highlightColor, 1.35) : Shared.mark(Kirigami.Theme.highlightColor, Kirigami.Theme.textColor)

        Layout.minimumWidth: 128
        Layout.minimumHeight: 112
        Layout.preferredWidth: 320
        Layout.preferredHeight: 320

        Shade { applet: root }

        component Event: RowLayout {
            id: event
            required property var modelData
            property bool full: true // with the day at the end
            spacing: 8
            Rectangle {
                Layout.preferredWidth: 3.5
                Layout.preferredHeight: 15
                radius: 1.75
                color: String(event.modelData.tint) || card.accent
            }
            PC.Label {
                Layout.fillWidth: true
                text: event.modelData.title
                textFormat: Text.PlainText
                elide: Text.ElideRight
                font.pixelSize: 13
                font.weight: Font.DemiBold
            }
            PC.Label {
                visible: event.full && text.length > 0
                text: {
                    const time = event.modelData.allDay ? "" : Shared.time(event.modelData.start);
                    const day = root.picked ? "" : root.away(event.modelData.day);
                    return root.daysTo(event.modelData.day) === 0 && time ? time : day || time;
                }
                font.pixelSize: 12
                opacity: 0.82
            }
        }

        // ======== the date in large type ========
        Column {
            id: big
            readonly property int size: Math.max(34, Math.min(84, card.height * 0.44, card.width * 0.5))
            visible: card.wide || card.tiny
            anchors.verticalCenter: parent.verticalCenter
            width: card.wide ? Math.min(150, card.width * 0.34) : card.width
            PC.Label {
                width: parent.width
                text: card.shown.toLocaleDateString(Qt.locale(), "dddd")
                color: card.accent
                elide: Text.ElideRight
                font.pixelSize: 15
                font.weight: Font.Bold
            }
            PC.Label {
                height: big.size * 1.12 // the font's own line is much taller than its figures
                verticalAlignment: Text.AlignVCenter
                text: card.shown.getDate()
                font.pixelSize: big.size
                font.weight: Font.Light
                font.features: { "tnum": 1 }
            }
            PC.Label {
                visible: card.tiny
                width: parent.width
                text: card.shown.toLocaleDateString(Qt.locale(), "MMMM yyyy")
                elide: Text.ElideRight
                font.pixelSize: 13
                opacity: 0.85
            }
            Column {
                visible: card.wide
                width: parent.width
                topPadding: 4
                spacing: 1
                PC.Label {
                    width: parent.width
                    text: root.coming[0]?.title ?? i18n("Nothing planned")
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                }
                PC.Label {
                    width: parent.width
                    visible: root.coming.length > 0
                    text: root.coming.length > 0 ? root.away(root.coming[0].day) : ""
                    elide: Text.ElideRight
                    font.pixelSize: 12
                    opacity: 0.82
                }
            }
        }

        // ======== the month ========
        ColumnLayout {
            visible: !card.tiny
            anchors { fill: parent; leftMargin: card.wide ? big.width + 14 : 0 }
            spacing: 0

            RowLayout {
                Layout.fillWidth: true
                spacing: 2
                PC.Label {
                    id: title
                    Layout.fillWidth: true
                    Layout.leftMargin: 8
                    text: Qt.locale().standaloneMonthName(month.month - 1) + (month.year === root.today.getFullYear() ? "" : " " + month.year)
                    elide: Text.ElideRight
                    font.pixelSize: card.wide ? 14 : 20
                    font.weight: Font.DemiBold
                }
                WordButton {
                    size: 24
                    visible: root.picked !== null || month.month !== root.today.getMonth() + 1 || month.year !== root.today.getFullYear()
                    text: i18n("Today")
                    onClicked: root.home()
                }
                GlyphButton { plain: true; size: card.wide ? 24 : 30; glyph: "chevron-left"; text: i18n("Previous month"); onClicked: root.turn(-1) }
                GlyphButton { plain: true; size: card.wide ? 24 : 30; glyph: "chevron-right"; text: i18n("Next month"); onClicked: root.turn(1) }
            }
            Item {
                id: grid

                readonly property real cell: width / 7
                readonly property real head: card.wide ? 15 : 20
                readonly property int firstRow: Math.floor(month.daysModel.indexOfFirstCurrentEntry / 7)
                readonly property int rows: Math.ceil((month.daysModel.indexOfFirstCurrentEntry % 7 + new Date(month.year, month.month, 0).getDate()) / 7)
                readonly property real line: Math.min((height - head) / rows, cell)
                readonly property int bead: Math.floor(Math.min(cell, line, 36)) - 1

                Layout.fillWidth: true
                Layout.fillHeight: true
                property bool byKey: true // the focus ring stays away from the mouse
                activeFocusOnTab: true
                Accessible.role: Accessible.Table
                Accessible.name: card.shown.toLocaleDateString(Qt.locale(), Locale.LongFormat) + (root.picked && root.coming.length ? ", " + root.coming.map(e => e.title).join(", ") : "")

                Keys.onPressed: event => {
                    const step = { [Qt.Key_Left]: -1, [Qt.Key_Right]: 1, [Qt.Key_Up]: -7, [Qt.Key_Down]: 7 }[event.key];
                    event.accepted = true;
                    byKey = true;
                    if (step) {
                        root.pick(root.plusDays(card.shown, step));
                    } else if (event.key === Qt.Key_PageUp || event.key === Qt.Key_PageDown) {
                        root.turn(event.key === Qt.Key_PageUp ? -1 : 1);
                    } else if (event.key === Qt.Key_Home || (event.key === Qt.Key_Escape && root.picked)) {
                        root.home();
                    } else {
                        event.accepted = false;
                    }
                }

                Repeater {
                    model: 7
                    PC.Label {
                        required property int index
                        x: index * grid.cell
                        width: grid.cell
                        horizontalAlignment: Text.AlignHCenter
                        text: Qt.locale().standaloneDayName((month.firstDayOfWeek + index) % 7, Locale.NarrowFormat)
                        font.pixelSize: card.wide ? 10 : 11
                        font.weight: Font.DemiBold
                        opacity: 0.7
                    }
                }
                Item {
                    id: sheet
                    y: grid.head
                    width: parent.width
                    height: parent.height - y

                    Repeater {
                        model: month.daysModel
                        Item {
                            id: day
                            required property int index
                            required property int dayNumber
                            required property int monthNumber
                            required property int yearNumber
                            required property bool isCurrent
                            required property int eventCount
                            readonly property date date: new Date(yearNumber, monthNumber - 1, dayNumber)
                            readonly property bool isToday: date.toDateString() === root.dayKey
                            readonly property bool chosen: root.picked?.toDateString() === date.toDateString()
                            readonly property int row: Math.floor(index / 7) - grid.firstRow

                            visible: row >= 0 && row < grid.rows
                            x: index % 7 * grid.cell
                            y: row * grid.line
                            width: grid.cell
                            height: grid.line

                            Loader {
                                anchors.centerIn: parent
                                active: day.isToday || day.chosen
                                sourceComponent: Drop {
                                    width: grid.bead
                                    height: grid.bead
                                    tint: day.isToday ? Kirigami.Theme.highlightColor : Shared.ink(Kirigami.Theme.textColor, 0.22)
                                }
                            }
                            Rectangle {
                                anchors.centerIn: parent
                                width: grid.bead
                                height: width
                                radius: width / 2
                                readonly property bool ringed: grid.activeFocus && grid.byKey && day.date.toDateString() === card.shown.toDateString()
                                visible: pointer.index === day.index || ringed
                                color: Shared.ink(Kirigami.Theme.textColor, pointer.index === day.index ? 0.16 : 0)
                                border.width: ringed ? 2 : 0
                                border.color: Kirigami.Theme.focusColor
                            }
                            PC.Label {
                                anchors.centerIn: parent
                                text: day.dayNumber
                                font.pixelSize: Math.max(10, Math.min(16, Math.round(grid.line * 0.5)))
                                font.weight: day.isToday ? Font.Bold : day.isCurrent ? Font.Medium : Font.Normal
                                font.features: { "tnum": 1 }
                                color: day.isToday ? Shared.over(Kirigami.Theme.highlightColor) : Kirigami.Theme.textColor
                                opacity: day.isCurrent ? 1 : 0.42
                            }
                            Rectangle { // something is on that day
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: parent.height / 2 + Math.min(parent.height / 2 - height, grid.bead * 0.27)
                                width: 4
                                height: 4
                                radius: 2
                                visible: day.eventCount > 0 && day.isCurrent
                                color: day.isToday ? Shared.over(Kirigami.Theme.highlightColor) : card.accent
                            }
                        }
                    }
                    ParallelAnimation {
                        id: slide
                        property real from: 0
                        NumberAnimation { target: sheet; property: "x"; from: slide.from; to: 0; duration: 260; easing.type: Easing.OutCubic }
                        NumberAnimation { target: sheet; property: "opacity"; from: 0; to: 1; duration: 200 }
                    }
                    Connections {
                        target: month
                        property int last: month.year * 12 + month.month
                        function onMonthChanged() {
                            const now = month.year * 12 + month.month;
                            if (Shared.lively && now !== last) {
                                slide.from = now > last ? 26 : -26;
                                slide.restart();
                            }
                            last = now;
                        }
                    }
                }
                MouseArea {
                    id: pointer
                    readonly property int index: containsMouse && mouseY > grid.head ? (Math.floor((mouseY - grid.head) / grid.line) + grid.firstRow) * 7 + Math.floor(mouseX / grid.cell) : -1
                    property int wheel: 0
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        const first = root.plusDays(new Date(month.year, month.month - 1, 1), -month.daysModel.indexOfFirstCurrentEntry);
                        if (index >= 0 && index < (grid.firstRow + grid.rows) * 7) {
                            root.pick(root.plusDays(first, index));
                            grid.byKey = false;
                            grid.forceActiveFocus(Qt.MouseFocusReason);
                        }
                    }
                    onWheel: event => {
                        wheel += event.angleDelta.y; // touchpads send many small steps
                        if (Math.abs(wheel) >= 120) {
                            root.turn(-wheel);
                            wheel = 0;
                        }
                    }
                }
            }

            // ======== what comes next ========
            ColumnLayout {
                id: agenda
                readonly property int lines: Math.max(1, Math.floor((card.height - 262) / 22)) // the size never follows the content, so the month stays put
                Layout.fillWidth: true
                Layout.leftMargin: 8
                Layout.rightMargin: 8
                Layout.topMargin: 4
                Layout.minimumHeight: lines * 22
                Layout.maximumHeight: Layout.minimumHeight
                visible: !card.wide
                spacing: 3

                RowLayout {
                    visible: root.picked !== null || root.coming.length === 0
                    Layout.fillWidth: true
                    PC.Label {
                        Layout.fillWidth: true
                        text: card.shown.toLocaleDateString(Qt.locale(), "dddd, d MMMM")
                        elide: Text.ElideRight
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                    }
                    PC.Label {
                        text: root.picked ? root.away(root.picked) : i18n("Week %1", (root.today, month.currentWeek()))
                        font.pixelSize: 12
                        opacity: 0.82
                    }
                }
                Repeater {
                    model: root.coming.slice(0, agenda.lines - (root.picked ? 1 : 0))
                    Event { Layout.fillWidth: true }
                }
                Item { Layout.fillHeight: true }
            }
        }
    }
}
