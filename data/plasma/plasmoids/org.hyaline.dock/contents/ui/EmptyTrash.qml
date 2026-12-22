// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC
import org.kde.plasma.core as PlasmaCore

PlasmaCore.AppletPopup {
    id: dialog

    signal accepted

    popupDirection: Qt.TopEdge
    margin: Kirigami.Units.largeSpacing
    animated: true
    onVisibleChanged: {
        if (visible) {
            requestActivate();
            cancel.forceActiveFocus();
        } else {
            destroy();
        }
    }

    Timer { // hideOnWindowDeactivate would close it at once: the menu it was opened from still has the focus
        interval: 300
        running: dialog.visible && !dialog.active
        onTriggered: dialog.visible = false
    }

    mainItem: ColumnLayout {
        width: 300
        height: implicitHeight
        spacing: 6
        Keys.onEscapePressed: dialog.visible = false

        Kirigami.Icon {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: 8
            implicitWidth: 56
            implicitHeight: 56
            source: "user-trash-full"
        }
        PC.Label {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: i18n("Empty the Trash?")
            font.pixelSize: 15
            font.weight: Font.DemiBold
        }
        PC.Label {
            Layout.fillWidth: true
            Layout.leftMargin: 12
            Layout.rightMargin: 12
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: i18n("Everything in it is deleted for good. You cannot undo this.")
            opacity: 0.75
        }
        RowLayout {
            Layout.margins: 8
            spacing: 8
            PC.Button {
                id: cancel
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                text: i18n("Cancel")
                Keys.onReturnPressed: clicked()
                onClicked: dialog.visible = false
            }
            PC.Button {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                text: i18n("Empty Trash")
                Keys.onReturnPressed: clicked()
                onClicked: {
                    dialog.accepted();
                    dialog.visible = false;
                }
            }
        }
    }
}
