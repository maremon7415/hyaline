// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Dialogs as Dialogs
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import "../../../../../hyaline/kit"

PlasmoidItem {
    id: root

    readonly property var phones: link.item?.phones ?? []
    property int turn: 0 // which phone, when there are several
    readonly property var phone: phones.length === 0 ? null : phones.filter(p => p.near).concat(phones.filter(p => !p.near))[turn % phones.length]

    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: (Shared.widgetCards ? PlasmaCore.Types.DefaultBackground : PlasmaCore.Types.ShadowBackground) | PlasmaCore.Types.ConfigurableBackground
    Plasmoid.contextualActions: [CustomizeAction { part: "phone" }]

    Loader {
        id: link
        source: Qt.resolvedUrl("../../../../../hyaline/kit/PhoneLink.qml")
    }

    fullRepresentation: DropArea {
        id: card

        property string news // what just happened, for a few seconds
        property bool failed: false
        readonly property bool missing: link.status === Loader.Error
        readonly property bool near: root.phone?.near ?? false
        readonly property bool roomy: width >= 250

        function tell(text, bad) {
            news = text;
            failed = Boolean(bad);
            quiet.restart();
        }
        function send(urls) {
            sent = urls.length;
            root.phone.sendFiles(urls.map(String));
        }
        property int sent: 0

        Layout.minimumWidth: 176
        Layout.minimumHeight: 112
        Layout.preferredWidth: 320
        Layout.preferredHeight: 160

        Shade { applet: root }

        onEntered: drag => drag.accepted = drag.hasUrls && Boolean(root.phone?.canSend)
        onDropped: drop => {
            if (drop.hasUrls && root.phone?.canSend) {
                drop.accept(Qt.CopyAction);
                send(drop.urls);
            }
        }

        Timer {
            id: quiet
            interval: 3500
            onTriggered: card.news = ""
        }
        Connections {
            target: link.item
            function onAnswered(what, ok) {
                card.tell(!ok ? i18n("Your phone did not answer") : what === "ring" ? i18n("Ringing…") : what === "clipboard" ? i18n("Clipboard sent")
                    : i18np("Sending 1 file…", "Sending %1 files…", card.sent), !ok);
            }
        }
        Dialogs.FileDialog {
            id: picker
            title: i18n("Send to your phone")
            fileMode: Dialogs.FileDialog.OpenFiles
            onAccepted: card.send(Array.from(selectedFiles))
        }

        Empty {
            anchors.fill: parent
            visible: !root.phone
            glyph: "phone"
            title: card.missing ? i18n("KDE Connect is missing") : link.item?.busy ? i18n("Looking for your phone…") : i18n("No phone paired")
            hint: card.missing ? i18n("Install it here and on your phone to see the battery, ring it and send files.")
                : link.item?.busy ? "" : i18n("Open KDE Connect on your phone, on the same network.")
            action: card.missing ? i18n("Get KDE Connect") : link.item?.busy ? "" : i18n("Pair a phone")
            onActed: card.missing ? Qt.openUrlExternally("appstream://org.kde.kdeconnect") : link.item.setUp()
        }

        RowLayout {
            anchors.fill: parent
            visible: Boolean(root.phone)
            spacing: 18

            // The phone itself, filled to its charge.
            Item {
                id: body
                readonly property int charge: root.phone?.charge ?? -1
                readonly property bool charging: root.phone?.charging ?? false
                readonly property color hue: charging ? "#34d187" : charge <= 10 ? "#ff4d4a" : charge <= 20 ? "#ff9f43" : "#34c97e"
                readonly property real round: width * 0.24

                Layout.preferredHeight: Math.min(card.height, 190)
                Layout.preferredWidth: Math.round(Layout.preferredHeight * 0.5)
                Accessible.role: Accessible.StaticText
                Accessible.name: charge < 0 ? "" : charging ? i18n("Battery %1%, charging", charge) : i18n("Battery %1%", charge)
                opacity: card.near ? 1 : 0.6
                scale: card.containsDrag ? 1.05 : 1
                Behavior on scale { NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutBack } }

                Rectangle {
                    anchors.fill: parent
                    radius: body.round
                    color: Qt.rgba(0.03, 0.036, 0.055, 0.50)
                }
                Item {
                    id: liquid
                    readonly property real room: parent.height - 8
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 4 }
                    height: Math.max(12, room * body.charge / 100)
                    visible: body.charge >= 0
                    Behavior on height { NumberAnimation { duration: Kirigami.Units.longDuration * 3; easing.type: Easing.OutCubic } }

                    Rectangle {
                        anchors.fill: parent
                        bottomLeftRadius: body.round - 4
                        bottomRightRadius: bottomLeftRadius
                        topLeftRadius: Math.max(0, body.round - 4 - (liquid.room - liquid.height))
                        topRightRadius: topLeftRadius
                        gradient: Gradient {
                            GradientStop { position: 0; color: body.hue }
                            GradientStop { position: 1; color: Qt.darker(body.hue, 1.75) }
                        }
                    }
                    Rectangle { // the lit surface of the liquid
                        width: parent.width
                        height: 7
                        radius: 3.5
                        visible: body.charge < 97
                        color: Qt.lighter(body.hue, 1.35)
                    }
                }
                Drop {
                    anchors.fill: parent
                    radius: body.round
                    tint: "transparent"
                }
                Rectangle { // the camera pill
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: parent.height * 0.055
                    width: parent.width * 0.30
                    height: Math.max(4, parent.height * 0.04)
                    radius: height / 2
                    color: Qt.rgba(0, 0, 0, 0.75)
                }
                Column {
                    anchors.centerIn: parent
                    PC.Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: body.charge < 0 ? "–" : body.charge
                        color: "white"
                        style: Text.Raised
                        styleColor: Qt.rgba(0, 0, 0, 0.5)
                        font.pixelSize: Math.round(body.width * 0.36)
                        font.weight: Font.Bold
                        font.features: { "tnum": 1 }
                    }
                    Glyph {
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: body.charging
                        size: body.width * 0.24
                        name: "bolt"
                        color: "white"
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 2

                Item { Layout.fillHeight: true }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    PC.Label {
                        Layout.fillWidth: true
                        text: root.phone?.name ?? ""
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        font.pixelSize: 18
                        font.weight: Font.DemiBold
                    }
                    GlyphButton {
                        visible: root.phones.length > 1
                        plain: true
                        size: 26
                        glyph: "chevron-right"
                        text: i18n("Next phone")
                        onClicked: root.turn = (root.turn + 1) % root.phones.length
                    }
                }
                Item {
                    Layout.fillWidth: true
                    implicitHeight: 20

                    PC.Label {
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        text: card.containsDrag ? i18n("Drop to send") : card.news || (card.near ? "" : i18n("Out of reach"))
                        color: card.failed && card.news ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
                        elide: Text.ElideRight
                        font.pixelSize: 13
                        opacity: 0.9
                        Accessible.role: Accessible.AlertMessage
                    }
                    RowLayout {
                        id: facts
                        anchors.fill: parent
                        visible: card.near && !card.news && !card.containsDrag
                        spacing: 6

                        Row {
                            visible: (root.phone?.bars ?? -1) >= 0
                            spacing: 2
                            Accessible.role: Accessible.StaticText
                            Accessible.name: i18n("Signal %1 of 4", root.phone?.bars ?? 0)
                            Repeater {
                                model: 4
                                Rectangle {
                                    required property int index
                                    anchors.bottom: parent.bottom
                                    width: 3.5
                                    height: 5 + index * 2.5
                                    radius: 1.2
                                    color: Kirigami.Theme.textColor
                                    opacity: index < (root.phone?.bars ?? 0) ? 1 : 0.35
                                }
                            }
                        }
                        PC.Label {
                            visible: text.length > 0 && text !== "Unknown"
                            text: root.phone?.network ?? ""
                            textFormat: Text.PlainText
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                        }
                        Glyph { Layout.leftMargin: 6; visible: unread.visible; size: 14; name: "bell" }
                        PC.Label {
                            id: unread
                            readonly property int count: root.phone?.notes ?? 0
                            visible: count > 0
                            text: count > 99 ? "99+" : count
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                            Accessible.name: i18np("1 notification on the phone", "%1 notifications on the phone", count)
                        }
                        Item { Layout.fillWidth: true }
                    }
                }
                Item { Layout.fillHeight: true; Layout.maximumHeight: 14 }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 7
                    uniformCellSizes: true

                    component Action: DropButton {
                        id: action
                        property string glyph
                        property string name
                        Layout.fillWidth: true
                        implicitWidth: 40
                        implicitHeight: card.roomy ? 54 : 42
                        radius: 17
                        tint: Shared.ink(Kirigami.Theme.textColor, 0.13)
                        hoverTint: Shared.ink(Kirigami.Theme.textColor, 0.24)
                        Accessible.name: text
                        Tip {
                            text: action.text
                            shown: (action.hovered || action.visualFocus) && !action.down
                        }
                        contentItem: Item {
                            Column {
                                anchors.centerIn: parent
                                width: parent.width - 6
                                spacing: 3
                                Glyph { anchors.horizontalCenter: parent.horizontalCenter; size: 20; name: action.glyph }
                                PC.Label {
                                    visible: card.roomy
                                    width: parent.width
                                    horizontalAlignment: Text.AlignHCenter
                                    text: action.name
                                    elide: Text.ElideRight
                                    font.pixelSize: 11
                                }
                            }
                        }
                    }
                    Action {
                        glyph: "phone-ring"
                        name: i18n("Ring")
                        text: i18n("Ring to find it")
                        enabled: root.phone?.canRing ?? false
                        onClicked: root.phone.ring()
                    }
                    Action {
                        glyph: "clipboard"
                        name: i18n("Clipboard")
                        text: i18n("Send the clipboard")
                        enabled: root.phone?.canPaste ?? false
                        onClicked: root.phone.sendClipboard()
                    }
                    Action {
                        glyph: "file-send"
                        name: i18n("File")
                        text: i18n("Send files, or drop them here")
                        enabled: root.phone?.canSend ?? false
                        onClicked: picker.open()
                    }
                }
                Item { Layout.fillHeight: true }
            }
        }
    }
}
