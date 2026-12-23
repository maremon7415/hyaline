// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC

// Current weather, next hours and next days. Used by the island and the desktop widget.
Item {
    id: face

    property bool active: true
    property bool editing: false
    readonly property var w: Shared.weather
    readonly property var rain: { // chance per hour, only when some is likely
        const list = w?.hourly?.precipitation_probability;
        return Array.isArray(list) && list.some(p => p >= 10) ? list : null;
    }
    onEditingChanged: if (editing) {
        field.text = Shared.city;
        field.forceActiveFocus();
        field.selectAll();
    }
    onActiveChanged: if (active) Shared.refresh()
    Component.onCompleted: if (active) Shared.refresh()

    Timer {
        interval: 30 * 60 * 1000
        repeat: true
        running: face.active
        onTriggered: Shared.refresh()
    }

    // ---- no city yet, or changing it ----
    ColumnLayout {
        anchors.centerIn: parent
        width: parent.width
        visible: !face.w || face.editing
        spacing: 10
        Drop {
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: 56
            implicitHeight: 56
            Glyph { anchors.centerIn: parent; size: 28; name: "cloud-sun"; color: Shared.tint(1, 1, Kirigami.Theme.textColor) }
        }
        PC.Label {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            font.pixelSize: 12
            opacity: 0.75
            textFormat: Text.PlainText
            text: Shared.weatherError || (Shared.loading ? i18n("Fetching the forecast…") : i18n("Which city's weather do you want?"))
        }
        PC.TextField {
            id: field
            Layout.fillWidth: true
            implicitHeight: 34
            leftPadding: 14
            rightPadding: 14
            enabled: !Shared.loading
            opacity: enabled ? 1 : 0.5
            horizontalAlignment: Text.AlignHCenter
            placeholderText: i18n("City name")
            Accessible.name: placeholderText
            maximumLength: 80
            font.pixelSize: 13
            text: Shared.city
            background: Rectangle {
                radius: height / 2
                color: Shared.well(Kirigami.Theme.textColor, 0.28)
                border.width: field.activeFocus ? 2 : 1
                border.color: field.activeFocus ? Kirigami.Theme.focusColor : Shared.ink(Kirigami.Theme.textColor, 0.08)
            }
            onAccepted: {
                Shared.setCity(text);
                face.editing = false;
            }
            Keys.onEscapePressed: event => {
                event.accepted = face.editing; // otherwise let it close the popup
                face.editing = false;
            }
        }
        PC.Label {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            font.pixelSize: 11
            opacity: 0.5
            text: i18n("Forecast by open-meteo.com. Only the city you type is sent.")
        }
    }

    ColumnLayout {
        anchors.fill: parent
        visible: Boolean(face.w) && !face.editing
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            ColumnLayout {
                Layout.fillWidth: true
                spacing: -2
                PC.AbstractButton {
                    id: place
                    Layout.fillWidth: true
                    hoverEnabled: true
                    Accessible.name: i18n("Change city, now %1", Shared.city)
                    onClicked: face.editing = true
                    contentItem: PC.Label {
                        text: Shared.city
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        font.underline: place.hovered || place.visualFocus
                    }
                }
                PC.AbstractButton {
                    id: degrees
                    hoverEnabled: true
                    text: face.w ? Math.round(face.w.current.temperature_2m) + (face.w.imperial ? "°F" : "°C") : ""
                    Accessible.name: Shared.imperial ? i18n("%1, switch to Celsius", text) : i18n("%1, switch to Fahrenheit", text)
                    Tip {
                        text: Shared.imperial ? i18n("Switch to Celsius") : i18n("Switch to Fahrenheit")
                        shown: degrees.hovered
                    }
                    onClicked: Shared.setUnit(Shared.imperial ? "C" : "F")
                    Keys.onReturnPressed: clicked()
                    transform: Jelly { body: degrees; down: degrees.down }
                    background: Rectangle {
                        visible: degrees.visualFocus
                        radius: 10
                        color: "transparent"
                        border.width: 2
                        border.color: Kirigami.Theme.focusColor
                    }
                    contentItem: PC.Label {
                        text: degrees.text
                        font.pixelSize: 42
                        font.weight: Font.Light
                    }
                }
            }
            Glyph {
                size: 52
                name: face.w ? Shared.glyph(face.w.current.weather_code, face.w.current.is_day) : "cloud"
                color: face.w ? Shared.tint(face.w.current.weather_code, face.w.current.is_day, Kirigami.Theme.textColor) : Kirigami.Theme.textColor
            }
        }
        PC.Label {
            Layout.fillWidth: true
            text: face.w ? i18n("%1, feels like %2°", Shared.words(face.w.current.weather_code), Math.round(face.w.current.apparent_temperature)) : ""
            font.pixelSize: 12
            opacity: 0.8
            elide: Text.ElideRight
        }
        PC.Label {
            Layout.fillWidth: true
            Layout.topMargin: -5
            text: face.w ? i18n("Humidity %1%  ·  Wind %2 %3", Math.round(face.w.current.relative_humidity_2m), Math.round(face.w.current.wind_speed_10m), face.w.imperial ? i18n("mph") : i18n("km/h"))
                + (Shared.sun(face.w) ? "  ·  " + Shared.sun(face.w) : "") : ""
            font.pixelSize: 11
            opacity: 0.6
            elide: Text.ElideRight
        }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: hours.height + 16
            radius: 12
            color: Shared.well(Kirigami.Theme.textColor, 0.18)
            Row {
                id: hours
                anchors.centerIn: parent
                width: parent.width - 8
                Repeater {
                    model: face.w ? face.w.hourly.time.length : 0
                    Column {
                        id: hour
                        required property int index
                        width: hours.width / 6
                        spacing: 3
                        PC.Label {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: hour.index === 0 ? i18n("Now") : Shared.time(new Date(2000, 0, 1, face.w.hourly.time[hour.index].slice(11, 13)), false).replace(/\D\d\d/, "")
                            font.pixelSize: 10
                            opacity: 0.6
                        }
                        Glyph {
                            anchors.horizontalCenter: parent.horizontalCenter
                            size: 17
                            name: Shared.glyph(face.w.hourly.weather_code[hour.index], face.w.hourly.is_day[hour.index], Kirigami.Theme.textColor)
                            color: Shared.tint(face.w.hourly.weather_code[hour.index], face.w.hourly.is_day[hour.index], Kirigami.Theme.textColor)
                        }
                        PC.Label {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: Math.round(face.w.hourly.temperature_2m[hour.index]) + "°"
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                        }
                        PC.Label {
                            anchors.horizontalCenter: parent.horizontalCenter
                            visible: face.rain !== null
                            text: face.rain?.[hour.index] >= 10 ? i18nc("chance of rain", "%1%", Math.round(face.rain[hour.index])) : " "
                            color: Shared.tint(61, true, Kirigami.Theme.textColor)
                            font.pixelSize: 10
                        }
                    }
                }
            }
        }
        Item { visible: days.count === 0; Layout.fillHeight: true }
        Repeater {
            id: days
            readonly property real low: face.w ? Math.min(...face.w.daily.temperature_2m_min) : 0
            readonly property real high: face.w ? Math.max(...face.w.daily.temperature_2m_max) : 1
            // as many days as fit
            model: face.w && face.height > 250 ? Math.min(face.w.daily.time.length, Math.floor((face.height - (face.rain ? 219 : 202)) / 24)) : 0
            RowLayout {
                id: day
                required property int index
                readonly property real min: face.w.daily.temperature_2m_min[index]
                readonly property real max: face.w.daily.temperature_2m_max[index]
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.maximumHeight: 36
                spacing: 6
                PC.Label {
                    Layout.preferredWidth: 34
                    // noon, so no time zone can move it to another day
                    text: day.index === 0 ? i18n("Today") : new Date(face.w.daily.time[day.index] + "T12:00").toLocaleDateString(Qt.locale(), "ddd")
                    font.pixelSize: 11
                }
                Glyph {
                    size: 16
                    name: Shared.glyph(face.w.daily.weather_code[day.index], true, Kirigami.Theme.textColor)
                    color: Shared.tint(face.w.daily.weather_code[day.index], true, Kirigami.Theme.textColor)
                }
                PC.Label { Layout.preferredWidth: 22; horizontalAlignment: Text.AlignRight; text: Math.round(day.min) + "°"; font.pixelSize: 11; opacity: 0.6 }
                Rectangle {
                    id: track
                    Layout.fillWidth: true
                    implicitHeight: 4
                    radius: 2
                    color: Shared.ink(Kirigami.Theme.textColor, 0.10)
                    readonly property real span: Math.max(1, days.high - days.low)
                    Rectangle {
                        x: track.width * (day.min - days.low) / track.span
                        width: Math.max(4, track.width * (day.max - day.min) / track.span)
                        height: 4
                        radius: 2
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0; color: "#7cc4ff" }
                            GradientStop { position: 1; color: "#ffc95c" }
                        }
                    }
                }
                PC.Label { Layout.preferredWidth: 22; horizontalAlignment: Text.AlignRight; text: Math.round(day.max) + "°"; font.pixelSize: 11; font.weight: Font.DemiBold }
            }
        }
    }
}
