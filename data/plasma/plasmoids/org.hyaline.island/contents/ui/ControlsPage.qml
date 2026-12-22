// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import org.kde.bluezqt as BluezQt
import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami
import org.kde.notificationmanager as Notifications
import org.kde.plasma.components as PC
import org.kde.plasma.networkmanagement as Nm
import org.kde.plasma.plasma5support as P5Support
import org.kde.plasma.private.batterymonitor as Power
import org.kde.plasma.private.brightnesscontrolplugin as Brightness
import org.kde.plasma.private.volume as Audio
import org.kde.plasma.workspace.dbus as DBus
import "../../../../../hyaline/kit"

FocusScope {
    id: center

    required property var island
    property bool active: false
    readonly property bool open: island.expanded
    readonly property int gap: 10
    readonly property int column: (width - gap * 2) / 3
    property string page: "" // "", "wifi", "bluetooth", "sound"
    property Item opener

    // ---- state read by the tiles ----
    readonly property var sink: Audio.PreferredDevice.sink
    readonly property var source: Audio.PreferredDevice.source
    readonly property var bt: BluezQt.Manager
    readonly property bool dnd: {
        const until = notifications.notificationsInhibitedUntil;
        return !isNaN(until.getTime()) && until > island.now;
    }
    readonly property bool nightOn: Boolean(night.properties.enabled) && !Boolean(night.properties.inhibited)
    readonly property string profile: profiles.activeProfile
    property string wifiName: ""

    function settings(module) {
        island.expanded = false;
        KCM.KCMLauncher.openSystemSettings(module);
    }
    property var stats: null // from the first opening on
    // Starting or stopping swaps the buttons, so hand keyboard focus to the new ones.
    function focusFor(minutes, reason) {
        minutes ? island.startFocus(minutes) : island.stopFocus();
        presets.itemAt(0).forceActiveFocus(reason);
    }
    // Focus follows the list in and out; the ring only shows for keyboard users.
    function openPage(name) {
        opener = Window.activeFocusItem;
        detail.shown = name;
        page = name;
        listLoader.item.nextItemInFocusChain().forceActiveFocus(opener?.visualFocus ? Qt.TabFocusReason : Qt.OtherFocusReason);
    }
    function closePage() {
        const reason = Window.activeFocusItem?.visualFocus ? Qt.TabFocusReason : Qt.OtherFocusReason;
        page = "";
        opener?.forceActiveFocus(reason);
    }

    // Escape: true when there was a list to close.
    function back() {
        const listed = page !== "";
        if (listed) {
            closePage();
        }
        return listed;
    }

    onOpenChanged: {
        if (!open) {
            page = "";
            wifiName = "";
            calendar.offset = 0;
        }
    }
    onActiveChanged: {
        if (active) {
            stats = Stats;
            [cpuOrb, ramOrb, diskOrb].forEach(orb => orb.stir(1));
        }
    }

    // ---- services ----
    Nm.EnabledConnections { id: radios }
    Nm.Handler { id: nm }
    Audio.SinkModel { id: sinks }
    Power.InhibitionControl { id: inhibition; isSilent: center.open }
    Power.PowerProfilesControl { id: profiles; isSilent: center.open }
    Brightness.ScreenBrightnessControl { id: screens; isSilent: center.open }
    Notifications.Settings { id: notifications }
    P5Support.DataSource { id: looks; engine: "executable"; onNewData: name => disconnectSource(name) }
    DBus.Properties {
        id: night
        busType: DBus.BusType.Session
        service: "org.kde.KWin.NightLight"
        path: "/org/kde/KWin/NightLight"
        iface: "org.kde.KWin.NightLight"
    }

    // The access point list is only alive while the popup is open.
    Loader {
        id: networks
        active: center.open
        sourceComponent: Nm.AppletProxyModel {
            sourceModel: Nm.NetworkModel {}
        }
        onLoaded: if (radios.wirelessEnabled) nm.requestScan()
    }
    Instantiator {
        model: networks.item
        delegate: QtObject {
            required property var model
            readonly property string active: model.Type === Nm.Enums.Wireless && model.ConnectionState === Nm.Enums.Activated ? model.ItemUniqueName : ""
            onActiveChanged: {
                if (active) {
                    center.wifiName = active;
                } else if (center.wifiName === model.ItemUniqueName) {
                    center.wifiName = "";
                }
            }
            Component.onCompleted: if (active) center.wifiName = active
        }
    }

    RowLayout {
        anchors.fill: parent
        spacing: center.gap

        // ======== left: switches, or the list one of them opened ========
        Item {
            Layout.preferredWidth: center.column
            Layout.fillHeight: true
            clip: detail.visible // otherwise a squashed tile would lose its edges

            ColumnLayout {
                id: switches
                width: parent.width
                height: parent.height
                spacing: center.gap
                x: center.page ? -width * 0.35 : 0
                opacity: center.page ? 0 : 1
                visible: opacity > 0
                enabled: !center.page
                Behavior on x { NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic } }
                Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }

                Card {
                    Layout.fillWidth: true
                    implicitHeight: links.implicitHeight + 20
                    ColumnLayout {
                        id: links
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 8
                        ToggleRow {
                            Layout.fillWidth: true
                            glyph: on ? "wifi-3" : "wifi-off"
                            title: i18n("Wi-Fi")
                            subtitle: !on ? i18n("Off") : (center.wifiName || i18n("Not connected"))
                            on: radios.wirelessEnabled
                            hasDetails: true
                            onToggled: { nm.enableWireless(!on); center.wifiName = ""; }
                            onOpened: center.openPage("wifi")
                        }
                        ToggleRow {
                            Layout.fillWidth: true
                            readonly property int links: center.bt.connectedDevices?.length ?? 0
                            glyph: "bluetooth"
                            title: i18n("Bluetooth")
                            subtitle: !on ? i18n("Off") : links === 1 ? center.bt.connectedDevices[0].name : links > 1 ? i18n("%1 devices", links) : i18n("On")
                            on: center.bt.bluetoothOperational
                            hasDetails: true
                            onToggled: {
                                const enable = !on;
                                center.bt.bluetoothBlocked = !enable;
                                center.bt.adapters.forEach(a => a.powered = enable);
                            }
                            onOpened: center.openPage("bluetooth")
                        }
                        ToggleRow {
                            Layout.fillWidth: true
                            glyph: "plane"
                            title: i18n("Airplane mode")
                            tint: Kirigami.Theme.neutralTextColor
                            on: Nm.Configuration.airplaneModeEnabled
                            onToggled: {
                                const enable = !on;
                                nm.enableAirplaneMode(enable);
                                Nm.Configuration.airplaneModeEnabled = enable;
                            }
                        }
                    }
                }

                GridLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    columns: 2
                    columnSpacing: center.gap
                    rowSpacing: center.gap
                    uniformCellWidths: true
                    uniformCellHeights: true

                    Tile {
                        glyph: center.dnd ? "bell-off" : "bell"
                        title: i18n("Do not disturb")
                        on: center.dnd
                        onTint: "#8e7bff"
                        onClicked: {
                            notifications.notificationsInhibitedUntil = center.dnd ? undefined : new Date(Date.now() + 365 * 24 * 3600 * 1000);
                            if (center.dnd) {
                                notifications.revokeApplicationInhibitions();
                            }
                            notifications.save();
                        }
                    }
                    Tile {
                        glyph: "nightlight"
                        title: i18n("Night light")
                        on: center.nightOn
                        onTint: "#ff9d4d"
                        // Without a configured schedule there is nothing to switch, so open its settings.
                        onClicked: night.properties.enabled ? Brightness.NightLightInhibitor.toggleInhibition() : center.settings("kcm_nightlight")
                    }
                    Tile {
                        glyph: "awake"
                        title: i18n("Keep awake")
                        on: inhibition.isManuallyInhibited
                        onTint: Kirigami.Theme.positiveTextColor
                        onClicked: on ? inhibition.uninhibit() : inhibition.inhibit(i18n("Kept awake from the control center"))
                    }
                    Tile {
                        glyph: center.source?.muted ? "mic-off" : "mic"
                        title: center.source?.muted ? i18n("Mic muted") : i18n("Mic on")
                        on: center.source?.muted ?? false
                        enabled: Boolean(center.source)
                        onTint: Kirigami.Theme.negativeTextColor
                        onClicked: center.source.muted = !center.source.muted
                    }
                    Tile {
                        readonly property bool dark: Kirigami.Theme.textColor.hslLightness > 0.5
                        Layout.columnSpan: profiles.profiles.length > 1 ? 1 : 2
                        glyph: "contrast"
                        title: dark ? i18n("Dark look") : i18n("Light look")
                        Accessible.checkable: false
                        onClicked: looks.connectSource("bash '" + decodeURIComponent(Qt.resolvedUrl("../../../../../hyaline/look.sh").toString().replace("file://", "")).replace(/'/g, "'\\''") + "' set mode " + (dark ? "light" : "dark"))
                    }
                    Tile {
                        glyph: center.profile === "power-saver" ? "leaf" : center.profile === "performance" ? "bolt" : "gauge"
                        title: center.profile === "power-saver" ? i18n("Power saver") : center.profile === "performance" ? i18n("Performance") : i18n("Balanced power")
                        on: center.profile !== "" && center.profile !== "balanced"
                        visible: profiles.profiles.length > 1 // some laptops offer no choice
                        onTint: center.profile === "power-saver" ? Kirigami.Theme.positiveTextColor : Kirigami.Theme.negativeTextColor
                        onClicked: {
                            const all = Array.from(profiles.profiles);
                            profiles.setProfile(all[(all.indexOf(center.profile) + 1) % all.length]);
                        }
                    }
                }
            }

            Card {
                id: detail
                // Keeps the last page while sliding out.
                property string shown: ""
                width: parent.width
                height: parent.height
                x: center.page ? 0 : width * 0.5
                opacity: center.page ? 1 : 0
                visible: center.page !== "" || opacity > 0
                Behavior on x { NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic } }
                Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
                Loader {
                    id: listLoader
                    anchors.fill: parent
                    anchors.margins: 8
                    active: detail.visible
                    sourceComponent: detail.shown === "wifi" ? wifiPage : detail.shown === "bluetooth" ? bluetoothPage : soundPage
                }
            }
        }

        // ======== middle: media, levels, focus ========
        ColumnLayout {
            Layout.preferredWidth: center.column
            Layout.maximumWidth: center.column
            Layout.fillHeight: true
            spacing: center.gap

            MediaCard {
                Layout.fillWidth: true
                Layout.fillHeight: true
                island: center.island
                active: center.active
            }
            Card {
                Layout.fillWidth: true
                implicitHeight: levels.implicitHeight + 24
                ColumnLayout {
                    id: levels
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 10
                    Repeater {
                        model: screens.displays
                        LevelSlider {
                            id: light
                            required property string displayName
                            required property int brightness
                            required property int maxBrightness
                            Layout.fillWidth: true
                            glyph: "sun"
                            name: i18n("Brightness")
                            from: 0.01
                            onMoved: screens.setBrightness(displayName, Math.round(value * maxBrightness))
                            Binding {
                                light.value: light.brightness / Math.max(1, light.maxBrightness)
                                when: !light.pressed
                                restoreMode: Binding.RestoreNone
                            }
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        LevelSlider {
                            id: loud
                            Layout.fillWidth: true
                            readonly property real level: (center.sink?.volume ?? 0) / 65536
                            glyph: !center.sink || center.sink.muted ? "volume-muted" : level < 0.01 ? "volume-0" : level < 0.5 ? "volume-1" : "volume-2"
                            name: i18n("Volume")
                            enabled: Boolean(center.sink)
                            onMoved: {
                                center.sink.muted = false;
                                center.sink.volume = Math.round(value * 65536);
                            }
                            onGlyphClicked: center.sink.muted = !center.sink.muted
                            Binding {
                                loud.value: Math.min(1, loud.level)
                                when: !loud.pressed
                                restoreMode: Binding.RestoreNone
                            }
                        }
                        GlyphButton {
                            size: 30
                            glyph: "chevron-right"
                            glyphSize: 13
                            text: i18n("Choose sound output")
                            onClicked: center.page === "sound" ? center.closePage() : center.openPage("sound")
                        }
                    }
                }
            }
            Card {
                Layout.fillWidth: true
                implicitHeight: 82
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 6
                    RowLayout {
                        Layout.fillWidth: true
                        PC.Label {
                            Layout.fillWidth: true
                            text: i18n("Focus timer")
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                        }
                        PC.Label {
                            text: center.island.focusing ? center.island.focusText : i18n("minutes")
                            color: center.island.focusing ? Kirigami.Theme.neutralTextColor : Kirigami.Theme.textColor
                            opacity: center.island.focusing ? 1 : 0.5
                            font.pixelSize: center.island.focusing ? 15 : 11
                            font.weight: center.island.focusing ? Font.DemiBold : Font.Normal
                            font.features: { "tnum": 1 }
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Repeater {
                            id: presets
                            model: center.island.focusing ? [0] : [5, 15, 25, 45]
                            DropButton {
                                id: preset
                                required property int modelData
                                Layout.fillWidth: true
                                Layout.preferredWidth: 1
                                implicitHeight: 30
                                text: modelData ? modelData : i18n("Stop")
                                Accessible.name: modelData ? i18n("Focus for %1 minutes", modelData) : i18n("Stop focus timer")
                                onClicked: center.focusFor(modelData, focusReason)
                                contentItem: PC.Label {
                                    text: preset.text
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                }
                            }
                        }
                    }
                }
            }
        }

        // ======== right: calendar and system ========
        ColumnLayout {
            Layout.preferredWidth: center.column
            Layout.maximumWidth: center.column
            Layout.fillHeight: true
            spacing: center.gap
            Card {
                Layout.fillWidth: true
                Layout.fillHeight: true
                MonthGrid {
                    id: calendar
                    anchors.fill: parent
                    anchors.margins: 10
                    today: center.island.now
                }
            }
            Card {
                Layout.fillWidth: true
                implicitHeight: 98
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    Orb { id: cpuOrb; Layout.fillWidth: true; label: i18n("CPU"); value: center.stats?.cpu.percent ?? 0; caption: center.stats?.cpu.figure ?? "–" }
                    Orb { id: ramOrb; Layout.fillWidth: true; label: i18n("Memory"); value: center.stats?.ram.percent ?? 0; caption: center.stats?.ram.figure ?? "–"; tint: "#8e7bff" }
                    Orb { id: diskOrb; Layout.fillWidth: true; label: i18n("Disk"); value: center.stats?.disk.percent ?? 0; caption: center.stats?.disk.figure ?? "–"; tint: value > 85 ? Kirigami.Theme.neutralTextColor : Kirigami.Theme.positiveTextColor }
                }
            }
        }
    }

    // ---- lists ----
    Component {
        id: wifiPage
        DetailList {
            title: i18n("Networks")
            emptyText: radios.wirelessEnabled ? i18n("Looking for networks…") : i18n("Wi-Fi is off")
            delegateModel: networks.item
            describe: m => ({
                glyph: m.Type === Nm.Enums.Wireless ? "wifi-" + Math.min(3, Math.floor(m.Signal / 26)) : "ethernet",
                title: m.ItemUniqueName,
                on: m.ConnectionState === Nm.Enums.Activated,
                subtitle: m.ConnectionState === Nm.Enums.Activating ? i18n("Connecting…") : m.ConnectionState === Nm.Enums.Activated ? i18n("Connected") : m.Uuid ? i18n("Saved") : m.SecurityType > 0 ? i18n("Needs a password") : ""
            })
            onBack: center.closePage()
            onSettingsRequested: center.settings("kcm_networkmanagement")
            onPicked: m => {
                if (m.ConnectionState !== Nm.Enums.Deactivated) {
                    nm.deactivateConnection(m.ConnectionPath, m.DevicePath);
                } else if (m.Uuid) {
                    nm.activateConnection(m.ConnectionPath, m.DevicePath, m.SpecificPath);
                } else if (m.SecurityType > 0) {
                    center.settings("kcm_networkmanagement"); // asks for the password safely
                } else {
                    nm.addAndActivateConnection(m.DevicePath, m.SpecificPath);
                }
            }
        }
    }
    Component {
        id: bluetoothPage
        DetailList {
            title: i18n("Bluetooth")
            emptyText: center.bt.bluetoothOperational ? i18n("No paired devices yet") : i18n("Bluetooth is off")
            delegateModel: center.bt.bluetoothOperational ? center.bt.devices.filter(d => d.paired) : []
            describe: m => ({
                glyph: "bluetooth",
                title: m.modelData.name,
                on: m.modelData.connected,
                subtitle: m.modelData.battery ? i18n("Battery %1%", m.modelData.battery.percentage) : m.modelData.connected ? i18n("Connected") : i18n("Paired")
            })
            onBack: center.closePage()
            onSettingsRequested: center.settings("kcm_bluetooth")
            onPicked: m => m.modelData.connected ? m.modelData.disconnectFromDevice() : m.modelData.connectToDevice()
        }
    }
    Component {
        id: soundPage
        DetailList {
            title: i18n("Sound output")
            emptyText: i18n("No sound output found")
            delegateModel: sinks
            describe: m => ({ glyph: "volume-2", title: m.Description, on: m.Default, subtitle: "" })
            onBack: center.closePage()
            onSettingsRequested: center.settings("kcm_pulseaudio")
            onPicked: m => m.PulseObject.default = true
        }
    }
}
