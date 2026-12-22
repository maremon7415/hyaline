// SPDX-License-Identifier: GPL-3.0-or-later
pragma Singleton
import QtQuick
import org.kde.ksysguard.sensors as Sensors

// The numbers that more than one place shows. KSysGuard keeps one subscription per sensor for the whole of Plasma:
// switching off one Sensor silences all others with that name. So each exists once, from its first use on, and stays on.
QtObject {
    id: stats

    property bool fast: false // the System page is in view

    component Stat: Sensors.Sensor {
        readonly property real number: Number(value) || 0
        readonly property int percent: Math.round(number) // whole steps, so nothing repaints in between
        readonly property string figure: number > 0 ? percent : "–" // not read yet, or this computer has no such sensor
        // The first reply is an empty value; limiting the rate before a real one would show 0 for seconds.
        updateRateLimit: number > 0 ? (stats.fast ? 1500 : 3000) : 0
    }
    readonly property Stat cpu: Stat { sensorId: "cpu/all/usage" }
    readonly property Stat heat: Stat { sensorId: "cpu/all/averageTemperature" }
    readonly property Stat ram: Stat { sensorId: "memory/physical/usedPercent" }
    readonly property Stat disk: Stat { sensorId: "disk/all/usedPercent" }
}
