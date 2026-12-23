// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.ksysguard.sensors as Sensors
import org.kde.plasma.components as PC
import org.kde.plasma.private.battery as Power
import org.kde.plasma.private.volume as Audio
import "../../../../../hyaline/kit"

Item {
    id: page

    required property var island
    property bool active: false
    readonly property color violet: "#8e7bff"
    property var stats: null // from the first look at this page on
    readonly property int cores: threads.number

    onActiveChanged: {
        if (active) {
            stats = Stats;
        }
        Stats.fast = active;
    }

    function hours(msec) {
        const minutes = Math.round(msec / 60000);
        return minutes < 60 ? i18n("%1 min", minutes) : i18n("%1 h %2 min", Math.floor(minutes / 60), minutes % 60);
    }

    // For constants: they are sent once, so there is no rate to limit and no update to risk losing.
    component Still: Sensors.Sensor {
        readonly property real number: Number(value) || 0
        enabled: page.active
    }
    component Meter: Still {
        updateRateLimit: 1500
    }
    component Heading: PC.Label {
        Layout.fillWidth: true
        font.pixelSize: 14
        font.weight: Font.DemiBold
        elide: Text.ElideRight
    }
    component Fact: RowLayout {
        property alias name: what.text
        property alias figure: much.text
        Layout.fillWidth: true
        PC.Label { id: what; Layout.fillWidth: true; font.pixelSize: 12; opacity: 0.65; elide: Text.ElideRight }
        PC.Label { id: much; font.pixelSize: 12; font.weight: Font.DemiBold; font.features: { "tnum": 1 } }
    }
    component Flow: ColumnLayout {
        id: flow
        property string glyph
        property string name
        property color tint
        property alias graph: graph
        required property Meter meter
        spacing: 2
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Glyph { size: 13; name: flow.glyph; color: flow.tint }
            PC.Label { Layout.fillWidth: true; text: flow.name; font.pixelSize: 12; opacity: 0.65; elide: Text.ElideRight }
            PC.Label { text: flow.meter.formattedValue || "–"; font.pixelSize: 12; font.weight: Font.DemiBold; font.features: { "tnum": 1 } }
        }
        Spark {
            id: graph
            Layout.fillWidth: true
            Layout.fillHeight: true
            tint: flow.tint
            floor: 64 * 1024
        }
    }
    component Gauge: Card {
        id: gauge
        property alias value: ball.value
        property alias caption: ball.caption
        property alias water: ball.tint
        property string title
        property string line
        property string more
        Layout.fillWidth: true
        implicitHeight: 82
        RowLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 12
            Orb {
                id: ball
                diameter: 56
                Accessible.name: i18n("%1 %2%", gauge.title, Math.round(value))
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                PC.Label { Layout.fillWidth: true; text: gauge.title; font.pixelSize: 13; font.weight: Font.DemiBold; elide: Text.ElideRight }
                PC.Label { Layout.fillWidth: true; text: gauge.line; font.pixelSize: 12; opacity: 0.8; elide: Text.ElideRight }
                PC.Label { Layout.fillWidth: true; visible: text.length > 0; text: gauge.more; font.pixelSize: 11; opacity: 0.55; elide: Text.ElideRight }
            }
        }
    }

    Still { id: threads; sensorId: "cpu/all/coreCount" }
    Meter { id: ramUsed; sensorId: "memory/physical/used" }
    Still { id: ramTotal; sensorId: "memory/physical/total" }
    Meter { id: down; sensorId: "network/all/download" }
    Meter { id: up; sensorId: "network/all/upload" }
    Meter { id: diskFree; sensorId: "disk/all/free" }
    Still { id: diskTotal; sensorId: "disk/all/total" }
    Power.BatteryControlModel { id: battery }

    // A sensor is silent while its value stays the same, but time still passes on the graphs.
    Timer {
        interval: 1500
        repeat: true
        running: page.active
        onTriggered: {
            downFlow.graph.push(down.number);
            upFlow.graph.push(up.number);
        }
    }

    RowLayout {
        anchors.fill: parent
        spacing: 10
        uniformCellSizes: true

        // ======== processor and memory ========
        Card {
            Layout.fillWidth: true
            Layout.fillHeight: true
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 10

                Heading { text: i18n("Performance") }
                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: 2
                    Layout.bottomMargin: 2
                    spacing: 0
                    Orb { Layout.fillWidth: true; diameter: 84; label: i18n("CPU"); value: page.stats?.cpu.number ?? 0 }
                    Orb { Layout.fillWidth: true; diameter: 84; label: i18n("Memory"); value: page.stats?.ram.number ?? 0; tint: page.violet }
                }
                Fact { name: i18n("Memory used"); figure: ramUsed.formattedValue || "–" }
                Fact { name: i18n("Memory total"); figure: ramTotal.formattedValue || "–" }
                Fact {
                    visible: page.stats?.heat.number > 0 // not every machine reports it
                    name: i18n("CPU temperature")
                    figure: i18n("%1 °C", Math.round(page.stats?.heat.number ?? 0))
                }
                PC.Label {
                    Layout.topMargin: 2
                    text: i18np("%1 core", "%1 cores", page.cores)
                    font.pixelSize: 12
                    opacity: 0.65
                }
                Row {
                    id: strip
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: page.cores > 24 ? 1 : 4
                    Accessible.role: Accessible.StaticText
                    Accessible.name: i18n("Load of each core")
                    Repeater {
                        model: page.cores
                        Rectangle {
                            id: track
                            required property int index
                            width: (strip.width - strip.spacing * (page.cores - 1)) / page.cores
                            height: strip.height
                            radius: Math.min(4, width / 2)
                            color: Shared.well(Kirigami.Theme.textColor, 0.26)
                            Meter { id: core; sensorId: "cpu/cpu" + track.index + "/usage" }
                            Rectangle {
                                anchors.fill: parent
                                radius: track.radius
                                color: core.number > 85 ? Kirigami.Theme.neutralTextColor : Shared.mark(Kirigami.Theme.highlightColor, Kirigami.Theme.textColor)
                                transform: Scale {
                                    origin.y: track.height
                                    yScale: Math.max(0.04, Math.min(1, core.number / 100))
                                    Behavior on yScale { NumberAnimation { duration: Kirigami.Units.longDuration * 2; easing.type: Easing.OutCubic } }
                                }
                            }
                        }
                    }
                }
            }
        }

        // ======== network, storage, battery ========
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 10
            Card {
                Layout.fillWidth: true
                Layout.fillHeight: true
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 8
                    Heading { text: i18n("Network") }
                    Flow { id: downFlow; Layout.fillWidth: true; Layout.fillHeight: true; glyph: "down"; name: i18n("Download"); tint: Shared.mark(Kirigami.Theme.highlightColor, Kirigami.Theme.textColor); meter: down }
                    Flow { id: upFlow; Layout.fillWidth: true; Layout.fillHeight: true; glyph: "up"; name: i18n("Upload"); tint: page.violet; meter: up }
                }
            }
            Gauge {
                title: i18n("Storage")
                value: page.stats?.disk.number ?? 0
                caption: diskTotal.number > 0 ? Math.round(value) : "–"
                water: value > 85 ? Kirigami.Theme.neutralTextColor : Kirigami.Theme.positiveTextColor
                line: diskTotal.number > 0 ? i18n("%1 free", diskFree.formattedValue) : "–"
                more: diskTotal.number > 0 ? i18n("of %1", diskTotal.formattedValue) : ""
            }
            Gauge {
                visible: battery.hasInternalBatteries
                title: i18n("Battery")
                value: battery.percent
                water: battery.pluggedIn || value > 20 ? Kirigami.Theme.positiveTextColor : Kirigami.Theme.negativeTextColor
                line: battery.state === Power.BatteryControlModel.FullyCharged ? i18n("Fully charged")
                    : battery.state === Power.BatteryControlModel.Charging ? i18n("Charging")
                    : battery.pluggedIn ? i18n("Plugged in") : i18n("On battery")
                more: !(battery.remainingMsec > 0) ? "" : battery.state === Power.BatteryControlModel.Charging
                    ? i18n("%1 to full", page.hours(battery.remainingMsec)) : i18n("%1 left", page.hours(battery.remainingMsec))
            }
        }

        // ======== busiest apps, and the volume of each ========
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 10
            Busiest {
                Layout.fillWidth: true
                active: page.active
                cores: page.cores
            }
            Card {
                Layout.fillWidth: true
                Layout.fillHeight: true
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 10

                    Heading { text: i18n("App volume") }
                    ListView {
                        id: mixer
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 14
                        boundsBehavior: Flickable.StopAtBounds
                        model: Audio.PulseObjectFilterModel {
                            filters: [{ role: "VirtualStream", value: false }]
                            sourceModel: Audio.SinkInputModel {}
                        }
                        add: Transition {
                            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Kirigami.Units.longDuration }
                        }
                        displaced: Transition {
                            NumberAnimation { property: "opacity"; to: 1; duration: Kirigami.Units.longDuration }
                            NumberAnimation { property: "y"; duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic }
                        }

                        TodayEmpty {
                            anchors.centerIn: parent
                            width: parent.width - 16
                            shown: mixer.count === 0
                            glyph: "volume-0"
                            title: i18n("Quiet right now")
                            hint: i18n("Apps appear here while they play sound.")
                        }
                        delegate: ColumnLayout {
                            id: app
                            required property var model
                            readonly property var stream: model.PulseObject
                            readonly property string title: stream?.client?.name || stream?.name || i18n("Unknown app")
                            readonly property real level: (stream?.volume ?? 0) / 65536

                            width: ListView.view.width
                            spacing: 6
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8
                                Kirigami.Icon {
                                    implicitWidth: 20
                                    implicitHeight: 20
                                    source: app.stream?.iconName || "hyaline-note-symbolic"
                                    fallback: "hyaline-note-symbolic"
                                }
                                PC.Label {
                                    Layout.fillWidth: true
                                    text: app.title
                                    textFormat: Text.PlainText
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }
                                PC.Label {
                                    text: app.stream?.muted ? i18n("Muted") : i18n("%1%", Math.round(app.level * 100))
                                    font.pixelSize: 11
                                    font.features: { "tnum": 1 }
                                    opacity: 0.6
                                }
                            }
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6
                                LevelSlider {
                                    id: loud
                                    Layout.fillWidth: true
                                    glyph: app.stream?.muted ? "volume-muted" : app.level < 0.01 ? "volume-0" : app.level < 0.5 ? "volume-1" : "volume-2"
                                    name: i18n("%1 volume", app.title)
                                    enabled: Boolean(app.stream?.hasVolume && app.stream?.volumeWritable)
                                    onMoved: {
                                        app.stream.muted = false;
                                        app.stream.volume = Math.round(value * 65536);
                                    }
                                    Binding {
                                        loud.value: Math.min(1, app.level)
                                        when: !loud.pressed
                                        restoreMode: Binding.RestoreNone
                                    }
                                }
                                GlyphButton {
                                    size: 34
                                    glyph: "volume-muted"
                                    on: app.stream?.muted ?? false
                                    onTint: Kirigami.Theme.negativeTextColor
                                    text: on ? i18n("Unmute %1", app.title) : i18n("Mute %1", app.title)
                                    enabled: Boolean(app.stream)
                                    onClicked: app.stream.muted = !app.stream.muted
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
