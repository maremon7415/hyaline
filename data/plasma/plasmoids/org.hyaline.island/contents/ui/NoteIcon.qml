// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Effects
import org.kde.kirigami as Kirigami
import org.kde.kquickcontrolsaddons as Addons

// The picture a notification brought, with the app as a badge, or just the app.
Item {
    id: face

    property var image
    property string icon

    Kirigami.Icon {
        anchors.fill: parent
        visible: !face.image
        source: face.icon
        fallback: "hyaline-bell-symbolic"
    }
    Addons.QImageItem {
        anchors.fill: parent
        visible: Boolean(face.image)
        image: face.image
        fillMode: Addons.QImageItem.PreserveAspectCrop
        smooth: true
        layer.enabled: visible
        layer.smooth: true
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: mask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1
        }
    }
    Item {
        id: mask
        anchors.fill: parent
        visible: false
        layer.enabled: Boolean(face.image)
        Rectangle {
            anchors.fill: parent
            radius: width * 0.26
        }
    }
    Kirigami.Icon {
        visible: Boolean(face.image) && face.icon.length > 0
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: -parent.width * 0.12
        width: parent.width * 0.46
        height: width
        source: face.icon
    }
}
