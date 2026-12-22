// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.kdeconnect as KC

// Paired phones and tablets, through KDE Connect. Load it by URL: on a computer without KDE Connect
// only that Loader fails. Not in the qmldir for the same reason.
Item {
    id: link

    property var phones: [] // paired, here or away
    readonly property bool busy: devices.busy
    signal answered(string what, bool ok)

    function setUp() {
        KC.OpenConfig.openConfiguration();
    }

    KC.DevicesModel {
        id: devices
        displayFilter: KC.DevicesModel.Paired
    }
    Instantiator {
        id: found
        function collect() {
            link.phones = Array.from({ length: count }, (_, i) => objectAt(i)).filter(p => p && !/desktop|laptop|tv/.test(p.kind));
        }
        model: devices
        onObjectAdded: Qt.callLater(collect)
        onObjectRemoved: Qt.callLater(collect)

        delegate: Item {
            id: phone

            required property string deviceId
            required property var device
            readonly property string name: device.name
            readonly property string kind: device.type
            readonly property bool near: device.isReachable
            readonly property int charge: battery?.charge ?? -1
            readonly property bool charging: battery?.isCharging ?? false
            readonly property string network: radio?.cellularNetworkType ?? ""
            readonly property int bars: radio?.cellularNetworkStrength ?? -1 // 0 to 4
            readonly property int notes: near ? unread.count : 0
            readonly property bool canRing: ringer.available
            readonly property bool canPaste: paste.available
            readonly property bool canSend: share.available

            readonly property var battery: power.available ? KC.DeviceBatteryDbusInterfaceFactory.create(deviceId) : null
            readonly property var radio: cell.available ? KC.DeviceConnectivityReportDbusInterfaceFactory.create(deviceId) : null

            function ring() {
                ask("ring", KC.FindMyPhoneDbusInterfaceFactory.create(deviceId).ring());
            }
            function sendClipboard() {
                ask("clipboard", KC.ClipboardDbusInterfaceFactory.create(deviceId).sendClipboard());
            }
            function sendFiles(urls) {
                ask("files", KC.ShareDbusInterfaceFactory.create(deviceId).shareUrls(urls));
            }
            function ask(what, call) {
                reply.what = what;
                reply.setPendingCall(call);
            }

            component Plugin: KC.PluginChecker { device: phone.device }
            Plugin { id: power; pluginName: "battery" }
            Plugin { id: cell; pluginName: "connectivity_report" }
            Plugin { id: ringer; pluginName: "findmyphone" }
            Plugin { id: paste; pluginName: "clipboard" }
            Plugin { id: share; pluginName: "share" }
            KC.NotificationsModel { id: unread; deviceId: phone.deviceId }
            KC.DBusAsyncResponse {
                id: reply
                property string what
                autoDelete: false
                onSuccess: link.answered(what, true)
                onError: link.answered(what, false)
            }
            onKindChanged: Qt.callLater(found.collect)
        }
    }
}
