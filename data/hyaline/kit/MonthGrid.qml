// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC

ColumnLayout {
    id: month

    required property date today
    property int offset: 0
    readonly property date first: new Date(today.getFullYear(), today.getMonth() + offset, 1)
    readonly property int weekStart: Qt.locale().firstDayOfWeek % 7 // 0 = Sunday
    readonly property int lead: (first.getDay() - weekStart + 7) % 7

    spacing: 4

    RowLayout {
        Layout.fillWidth: true
        spacing: 0
        PC.Label {
            Layout.fillWidth: true
            Layout.leftMargin: 6
            text: month.first.toLocaleDateString(Qt.locale(), "MMMM yyyy")
            font.pixelSize: 14
            font.weight: Font.DemiBold
        }
        GlyphButton { plain: true; size: 26; glyph: "chevron-left"; text: i18n("Previous month"); onClicked: month.offset-- }
        GlyphButton { plain: true; size: 26; glyph: "chevron-right"; text: i18n("Next month"); onClicked: month.offset++ }
    }
    GridLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        columns: 7
        rowSpacing: 0
        columnSpacing: 0

        Repeater {
            model: 7
            PC.Label {
                required property int index
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                horizontalAlignment: Text.AlignHCenter
                text: Qt.locale().dayName((month.weekStart + index) % 7, Locale.NarrowFormat)
                font.pixelSize: 11
                opacity: 0.5
            }
        }
        Repeater {
            model: 42
            Item {
                id: cell
                required property int index
                readonly property date day: new Date(month.first.getFullYear(), month.first.getMonth(), index - month.lead + 1)
                readonly property bool isToday: day.toDateString() === month.today.toDateString()

                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                Layout.preferredHeight: 1
                Rectangle {
                    anchors.centerIn: parent
                    width: 24
                    height: 24
                    radius: 12
                    visible: cell.isToday
                    color: Kirigami.Theme.highlightColor
                }
                PC.Label {
                    anchors.centerIn: parent
                    text: cell.day.getDate()
                    font.pixelSize: 12
                    font.weight: cell.isToday ? Font.Bold : Font.Normal
                    font.features: { "tnum": 1 }
                    color: cell.isToday ? Shared.over(Kirigami.Theme.highlightColor) : Kirigami.Theme.textColor
                    opacity: cell.day.getMonth() === month.first.getMonth() ? 1 : 0.28
                }
            }
        }
    }
}
