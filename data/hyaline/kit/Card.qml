// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.kirigami as Kirigami

// A pane of darker glass with a lit rim, floating on the popup.
Drop {
    radius: 18
    tint: Shared.pane(Kirigami.Theme.textColor, 0.30)
    strength: 0.75
}
