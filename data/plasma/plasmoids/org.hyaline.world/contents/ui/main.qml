// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kitemmodels as KItemModels
import org.kde.plasma.clock as PlasmaClock
import org.kde.plasma.components as PC
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.plasma.private.digitalclock as Zones
import "../../../../../hyaline/kit"

// The time in other cities, each with a drop that shows day or night there.
PlasmoidItem {
    id: root

    readonly property var zones: Plasmoid.configuration.zones.split(",").filter(z => /^[\w+-]+(\/[\w+-]+)*$/.test(z))
    readonly property int most: 6
    property bool adding: false

    function add(zone) {
        if (!zones.includes(zone)) {
            Plasmoid.configuration.zones = zones.concat(zone).join(",");
        }
        adding = false;
    }
    function remove(zone) {
        Plasmoid.configuration.zones = zones.filter(z => z !== zone).join(",");
    }

    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: (Shared.widgetCards ? PlasmaCore.Types.DefaultBackground : PlasmaCore.Types.ShadowBackground) | PlasmaCore.Types.ConfigurableBackground
    Plasmoid.contextualActions: [CustomizeAction { part: "world" }]

    PlasmaClock.Clock { id: here }

    fullRepresentation: Item {
        id: card

        readonly property int rowHeight: Math.max(34, Math.min(64, (height - (more.visible ? 34 : 0)) / Math.max(1, root.zones.length)))

        Layout.minimumWidth: 190
        Layout.minimumHeight: 90
        Layout.preferredWidth: 320
        Layout.preferredHeight: 200
        clip: true

        Shade { applet: root }
        HoverHandler { id: over }

        Empty {
            anchors.fill: parent
            visible: root.zones.length === 0 && !root.adding
            glyph: "clock"
            title: i18n("World clock")
            hint: i18n("Friends abroad, or a meeting far away?")
            action: i18n("Add a city")
            onActed: root.adding = true
        }

        Column {
            id: list
            width: parent.width
            visible: !root.adding
            Repeater {
                model: root.zones
                Item {
                    id: city

                    required property string modelData
                    readonly property date now: clock.dateTime // as a clock on the wall there shows it
                    readonly property bool day: now.getHours() >= 6 && now.getHours() < 18
                    readonly property int ahead: Math.round((now - here.dateTime) / 60000)
                    readonly property string gap: {
                        const minutes = Math.abs(ahead) % 60, hours = Math.floor(Math.abs(ahead) / 60);
                        const size = minutes ? i18nc("hours:minutes of difference", "%1:%2 h", hours, String(minutes).padStart(2, "0")) : i18nc("hours of difference", "%1 h", hours);
                        return ahead === 0 ? i18n("Same time") : (ahead > 0 ? "+" : "−") + size;
                    }
                    readonly property string when: {
                        const days = Math.round((new Date(now).setHours(12, 0, 0, 0) - new Date(here.dateTime).setHours(12, 0, 0, 0)) / 86400000);
                        return days > 0 ? i18n("Tomorrow") : days < 0 ? i18n("Yesterday") : i18n("Today");
                    }

                    width: list.width
                    height: card.rowHeight
                    Accessible.role: Accessible.StaticText
                    Accessible.name: i18nc("city, time, day, difference", "%1, %2, %3, %4", name.text, time.text, when, gap)

                    PlasmaClock.Clock {
                        id: clock
                        timeZone: city.modelData
                    }
                    HoverHandler { id: near }
                    Drop {
                        id: sky
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(40, parent.height - 8)
                        height: width
                        tint: city.day ? "#4aa8ff" : "#2a2c5e"
                        Glyph {
                            anchors.centerIn: parent
                            size: parent.width * 0.5
                            name: city.day ? "sun" : "nightlight"
                            color: city.day ? "#fff3c4" : "#d8d9ff"
                        }
                    }
                    Column {
                        anchors { left: sky.right; leftMargin: 12; right: time.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                        PC.Label {
                            id: name
                            width: parent.width
                            text: city.modelData.slice(city.modelData.lastIndexOf("/") + 1).replace(/_/g, " ")
                            textFormat: Text.PlainText
                            font.pixelSize: 14
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                        }
                        PC.Label {
                            width: parent.width
                            visible: city.height >= 40
                            text: i18nc("day, difference in hours", "%1, %2", city.when, city.gap)
                            font.pixelSize: 11
                            opacity: 0.75
                            elide: Text.ElideRight
                        }
                    }
                    PC.Label {
                        id: time
                        anchors { right: parent.right; rightMargin: near.hovered || away.visualFocus ? 32 : 0; verticalCenter: parent.verticalCenter }
                        text: Shared.time(city.now, false)
                        font.pixelSize: Math.min(28, city.height * 0.5)
                        font.weight: Font.Light
                        font.features: { "tnum": 1 }
                        Behavior on anchors.rightMargin { NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
                    }
                    GlyphButton {
                        id: away
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        size: 26
                        plain: true
                        glyph: "close"
                        text: i18n("Remove %1", name.text)
                        opacity: near.hovered || visualFocus ? 1 : 0
                        onClicked: root.remove(city.modelData)
                    }
                }
            }
        }
        WordButton {
            id: more
            anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
            visible: !root.adding && root.zones.length > 0 && root.zones.length < root.most
            opacity: over.hovered || visualFocus ? 1 : 0
            text: i18n("Add a city")
            onClicked: root.adding = true
            Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
        }

        // ---- choosing a city. The long list of zones only exists meanwhile. ----
        Loader {
            anchors.fill: parent
            active: root.adding
            sourceComponent: ColumnLayout {
                spacing: 6
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    PC.TextField {
                        id: field
                        Layout.fillWidth: true
                        implicitHeight: 34
                        leftPadding: 14
                        placeholderText: i18n("City or country")
                        Accessible.name: placeholderText
                        maximumLength: 60
                        font.pixelSize: 13
                        background: Rectangle {
                            radius: height / 2
                            color: Shared.well(Kirigami.Theme.textColor, 0.28)
                            border.width: field.activeFocus ? 2 : 1
                            border.color: field.activeFocus ? Kirigami.Theme.focusColor : Shared.ink(Kirigami.Theme.textColor, 0.08)
                        }
                        Component.onCompleted: forceActiveFocus()
                        onTextChanged: found.currentIndex = 0
                        onAccepted: if (found.currentItem) root.add(found.currentItem.timeZoneId)
                        Keys.onDownPressed: found.incrementCurrentIndex()
                        Keys.onUpPressed: found.decrementCurrentIndex()
                        Keys.onEscapePressed: root.adding = false
                    }
                    GlyphButton {
                        size: 34
                        glyph: "close"
                        text: i18n("Cancel")
                        onClicked: root.adding = false
                    }
                }
                ListView {
                    id: found
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: KItemModels.KSortFilterProxyModel { // comes sorted by city
                        id: matches
                        readonly property string words: field.text.trim().toLowerCase()
                        onWordsChanged: invalidateFilter()
                        sourceModel: Zones.TimeZoneModel { id: all }
                        filterRowCallback: (row, parent) => {
                            const get = role => all.data(all.index(row, 0, parent), matches.KItemModels.KRoleNames.role(role));
                            const region = get("region"); // "Europe/Germany", empty for old names and plain offsets
                            return region.includes("/") && (words === "" || get("city").toLowerCase().includes(words) || region.toLowerCase().includes(words));
                        }
                    }
                    delegate: PC.AbstractButton {
                        id: option
                        required property int index
                        required property string timeZoneId
                        required property string city
                        required property string region
                        width: found.width
                        height: 30
                        hoverEnabled: true
                        text: i18nc("city, country", "%1, %2", city, region.slice(region.indexOf("/") + 1))
                        onClicked: root.add(timeZoneId)
                        background: Rectangle {
                            radius: 10
                            color: Shared.ink(Kirigami.Theme.textColor, option.hovered || option.ListView.isCurrentItem ? 0.16 : 0)
                        }
                        contentItem: PC.Label {
                            leftPadding: 8
                            verticalAlignment: Text.AlignVCenter
                            text: option.text
                            textFormat: Text.PlainText
                            font.pixelSize: 13
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }
    }
}
