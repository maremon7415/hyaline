// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick

// GooTabs for a setting: `value` comes from outside, `picked` says what the user chose.
GooTabs {
    id: choice

    property var values: []
    property var value
    signal picked(var value)

    Binding on current {
        value: Math.max(0, choice.values.indexOf(choice.value))
    }
    onCurrentChanged: {
        if (values[current] !== undefined && values[current] !== value) {
            picked(values[current]);
        }
    }
}
