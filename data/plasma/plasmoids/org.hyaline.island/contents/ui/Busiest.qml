// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import org.kde.ksysguard.process as Process
import org.kde.plasma.components as PC
import "../../../../../hyaline/kit"

// The apps that keep the processor busy, all processes of one name counted together. Reads nothing while `active` is false.
Card {
    id: busiest

    property bool active: false
    property int cores: 1 // a process counts 100% for each core it fills, the gauges for all of them together
    readonly property int most: 4
    property var apps: [] // { name, load, bytes }

    function collect() {
        const value = Process.ProcessDataModel.Value;
        const sums = {};
        for (let row = 0; row < all.rowCount(); ++row) {
            const get = column => all.data(all.index(row, column), value);
            const memory = Number(get(2)) || 0;
            if (memory > 0) { // the kernel's own threads have none
                const name = get(0);
                const sum = sums[name] ?? (sums[name] = { name: name, load: 0, bytes: 0 });
                sum.load += (Number(get(1)) || 0) / Math.max(1, cores);
                sum.bytes += memory * 1024;
            }
        }
        apps = Object.values(sums).sort((a, b) => Math.round(b.load) - Math.round(a.load) || b.bytes - a.bytes).slice(0, most);
    }

    implicitHeight: rows.implicitHeight + 24

    Process.ProcessDataModel {
        id: all
        enabled: busiest.active
        flatList: true
        enabledAttributes: ["name", "usage", "vmURSS"] // memory that is not shared, or an app with many processes would count some twice
    }
    Timer {
        interval: 2000
        repeat: true
        triggeredOnStart: true
        running: busiest.active
        onTriggered: busiest.collect()
    }

    ColumnLayout {
        id: rows
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
        spacing: 7

        PC.Label {
            Layout.fillWidth: true
            Layout.bottomMargin: 2
            text: i18n("Busiest apps")
            font.pixelSize: 14
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }
        Repeater {
            model: busiest.most // always as many rows, so the page keeps its shape
            RowLayout {
                id: app
                required property int index
                readonly property var info: busiest.apps[index] ?? null
                Layout.fillWidth: true
                spacing: 8
                Accessible.role: Accessible.StaticText
                Accessible.name: info ? i18nc("app, processor load, memory", "%1, %2% processor, %3", info.name, Math.round(info.load), memory.text) : ""
                PC.Label {
                    Layout.fillWidth: true
                    text: app.info?.name ?? " "
                    textFormat: Text.PlainText
                    font.pixelSize: 12
                    elide: Text.ElideRight
                }
                PC.Label {
                    id: memory
                    text: app.info ? Qt.locale().formattedDataSize(app.info.bytes, app.info.bytes < 1e9 ? 0 : 1, Locale.DataSizeIecFormat) : ""
                    font.pixelSize: 11
                    opacity: 0.6
                }
                PC.Label {
                    Layout.preferredWidth: 34
                    horizontalAlignment: Text.AlignRight
                    text: app.info ? i18n("%1%", Math.round(app.info.load)) : ""
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    font.features: { "tnum": 1 }
                }
            }
        }
    }
}
