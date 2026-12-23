// SPDX-License-Identifier: GPL-3.0-or-later
import QtCore
import QtQuick
import QtQuick.Dialogs as Dialogs
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5Support
import org.kde.plasma.plasmoid
import "../../../../../hyaline/kit"

PlasmoidItem {
    id: root

    readonly property url folder: Plasmoid.configuration.folder || StandardPaths.writableLocation(StandardPaths.PicturesLocation)
    readonly property string path: decodeURIComponent(folder.toString().replace("file://", ""))
    property var photos: [] // [seconds, path], shuffled
    property int at: 0
    property bool looked: false

    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.ShadowBackground | PlasmaCore.Types.ConfigurableBackground
    Plasmoid.contextualActions: [CustomizeAction { part: "photos" }]
    onPathChanged: look()
    Component.onCompleted: look()

    function look() {
        // Control characters would break the line format. A few hundred names are enough for days.
        finder.connectSource("timeout 20 find -H '" + path.replace(/'/g, "'\\''") + "' -mindepth 1 -maxdepth 5 -name '.*' -prune -o -type f"
            + " \\( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' -o -iname '*.avif' -o -iname '*.heic' \\)"
            + " -size +20k -size -80M ! -path '*[[:cntrl:]]*' -printf '%T@\\t%p\\n' | shuf -n 400");
    }
    function next() {
        if (at + 1 < photos.length) {
            at++;
        } else {
            look(); // round again, with what was added since
        }
    }
    // A file that will not open is dropped for this round.
    function skip(file) {
        const i = photos.findIndex(p => p[1] === file);
        if (i >= 0) {
            photos = photos.filter((p, n) => n !== i);
            at = photos.length ? at % photos.length : 0;
        }
    }

    P5Support.DataSource {
        id: finder
        engine: "executable"
        onNewData: (source, data) => {
            disconnectSource(source);
            const all = data.stdout.split("\n").filter(Boolean).map(l => l.split("\t"));
            const real = all.filter(p => !/screenshot|screen shot|screencast/i.test(p[1])); // nobody frames a screenshot
            root.photos = real.length ? real : all;
            root.at = 0;
            root.looked = true;
        }
    }
    Timer {
        interval: Shared.photoMinutes * 60000
        repeat: true
        running: root.visible
        onTriggered: root.next()
    }

    fullRepresentation: Item {
        id: card

        readonly property var current: root.photos[root.at] ?? null
        readonly property real round: Math.min(28, Math.min(width, height) * 0.12)
        readonly property bool busy: over.hovered || again.visualFocus || choose.visualFocus
        property int front: 0 // the frame that is seen; the other is empty except during a fade

        Layout.minimumWidth: 112
        Layout.minimumHeight: 96
        Layout.preferredWidth: 320
        Layout.preferredHeight: 320

        function show() {
            const back = frames.itemAt(1 - front);
            if (frames.count < 2 || !back) { // still being built
                return;
            }
            if (!current) {
                frames.itemAt(front).file = "";
                frames.itemAt(front).opacity = 0;
            } else if (current[1] !== frames.itemAt(front).file && back.opacity === 0) { // a running fade calls this again when it ends
                back.file = current[1];
            }
        }
        onCurrentChanged: show()
        Component.onCompleted: show()

        HoverHandler { id: over }
        TapHandler {
            enabled: card.current !== null
            onTapped: Qt.openUrlExternally(frames.itemAt(card.front).address)
        }
        Dialogs.FolderDialog {
            id: picker
            title: i18n("Pictures from")
            currentFolder: root.folder
            onAccepted: Plasmoid.configuration.folder = selectedFolder.toString()
        }

        Repeater {
            id: frames
            model: 2
            Kirigami.ShadowedTexture {
                id: frame

                required property int index
                property string file
                readonly property url address: file ? "file://" + file.split("/").map(encodeURIComponent).join("/") : ""

                anchors.fill: parent
                radius: card.round
                color: "transparent"
                source: texture
                opacity: 0
                z: index === card.front ? 0 : 1

                Image {
                    id: picture
                    anchors.fill: parent
                    source: frame.address
                    asynchronous: true
                    cache: false
                    autoTransform: true
                    fillMode: Image.PreserveAspectCrop
                    // In steps, so dragging the corner does not decode the file at every pixel.
                    sourceSize: Qt.size(Math.ceil(card.width * Screen.devicePixelRatio / 128) * 128, Math.ceil(card.height * Screen.devicePixelRatio / 128) * 128)
                    onStatusChanged: {
                        if (status === Image.Error) {
                            root.skip(frame.file);
                        } else if (status === Image.Ready && frame.index !== card.front) {
                            fade.restart();
                        }
                    }
                }
                ShaderEffectSource {
                    id: texture
                    sourceItem: picture
                    hideSource: true
                }
                SequentialAnimation {
                    id: fade
                    NumberAnimation { target: frame; property: "opacity"; to: 1; duration: Kirigami.Units.longDuration > 1 ? 1400 : 0; easing.type: Easing.InOutSine }
                    ScriptAction {
                        script: {
                            const old = frames.itemAt(card.front);
                            card.front = frame.index;
                            old.opacity = 0;
                            old.file = ""; // one decoded picture between fades
                            card.show();
                        }
                    }
                }
            }
        }
        Drop { // the glass rim
            anchors.fill: parent
            visible: card.current !== null
            z: 2
            radius: card.round
            tint: "transparent"
            strength: 0.8
        }

        // ======== on hover: when it was taken, the next one, another folder ========
        Rectangle {
            z: 3
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: Math.min(parent.height, 84)
            bottomLeftRadius: card.round
            bottomRightRadius: card.round
            visible: opacity > 0
            opacity: card.busy && card.current ? 1 : 0
            Kirigami.Theme.inherit: false // white on the picture, whatever the scheme
            Kirigami.Theme.colorSet: Kirigami.Theme.Complementary
            gradient: Gradient {
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.62) }
            }
            Behavior on opacity { NumberAnimation { duration: Kirigami.Units.longDuration } }

            RowLayout {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 12; leftMargin: 16 }
                spacing: 8
                PC.Label {
                    Layout.fillWidth: true
                    text: card.current ? new Date(card.current[0] * 1000).toLocaleDateString(Qt.locale(), "MMMM yyyy") : ""
                    color: "white"
                    elide: Text.ElideRight
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                }
                GlyphButton {
                    id: choose
                    size: 34
                    tint: Qt.rgba(0, 0, 0, 0.35)
                    glyph: "folder"
                    text: i18n("Choose a folder")
                    onClicked: picker.open()
                }
                GlyphButton {
                    id: again
                    visible: root.photos.length > 1
                    size: 34
                    tint: Qt.rgba(0, 0, 0, 0.35)
                    glyph: "chevron-right"
                    text: i18n("Next picture")
                    onClicked: root.next()
                }
            }
        }
        Empty {
            anchors.fill: parent
            visible: root.looked && root.photos.length === 0
            glyph: "photo"
            title: i18n("No pictures yet")
            hint: i18n("Pictures in %1 will show up here.", root.path.replace(StandardPaths.writableLocation(StandardPaths.HomeLocation).toString().replace("file://", ""), "~"))
            action: i18n("Choose a folder")
            onActed: picker.open()
        }
    }
}
