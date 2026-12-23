// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC
import org.kde.plasma.plasma5support as P5Support
import org.kde.plasma.plasmoid
import "../../../../../hyaline/kit"

ColumnLayout {
    id: page

    property var look
    property string part: "" // a kind of widget: its settings come into view
    signal found(Item group)
    onPartChanged: seek.restart()
    Timer { // the page has its height only after the first layout
        id: seek
        interval: 60
        onTriggered: {
            const group = page.children.find(c => c.kind === page.part && c.visible);
            if (page.part && group) {
                page.found(group);
            }
        }
    }
    component Settings: Group {
        required property string kind
        visible: page.shown.includes(kind)
    }
    property var screens: []
    property var shown: [] // kinds of Hyaline widgets on the desktop
    property int home: 0 // the screen they are on
    // A new widget needs one line here: org.hyaline.<kind>, its name, glyph and height in grid units.
    readonly property var kinds: [
        { kind: "clock", name: i18n("Clock"), glyph: "clock", tall: 7.2 },
        { kind: "world", name: i18n("World clock"), glyph: "clock", tall: 9 },
        { kind: "weather", name: i18n("Weather"), glyph: "cloud-sun", tall: 17 },
        { kind: "monitor", name: i18n("System monitor"), glyph: "gauge", tall: 9 },
        { kind: "calendar", name: i18n("Calendar"), glyph: "calendar", tall: 18 },
        { kind: "media", name: i18n("Media player"), glyph: "note", tall: 10 },
        { kind: "battery", name: i18n("Batteries"), glyph: "battery", tall: 10 },
        { kind: "notes", name: i18n("Notes"), glyph: "pencil", tall: 18 },
        { kind: "phone", name: i18n("Phone"), glyph: "phone", tall: 10 },
        { kind: "photos", name: i18n("Photos"), glyph: "photo", tall: 18 },
        { kind: "dev", name: i18n("Git, ports and containers"), glyph: "branch", tall: 17 },
        { kind: "commits", name: i18n("Commit history"), glyph: "heatmap", tall: 10 }
    ]

    // Plasma's script runner is the only way to add a widget from here. No backslash and no single quote
    // may appear in the script: it travels through a shell and gdbus.
    readonly property string helpers: 'const desks = desktops().filter(d => d.screen >= 0); const mine = d => d.widgets().filter(w => w.type.startsWith("org.hyaline."));'
        + 'let kept = {};'
    readonly property string report: 'print(JSON.stringify({ screens: Array.from({ length: screenCount }, (_, i) => { const g = screenGeometry(i); return { x: g.x, y: g.y, w: g.width, h: g.height }; }),'
        + ' widgets: desks.reduce((all, d) => all.concat(mine(d).map(w => [w.type.split(".").pop(), d.screen])), []),'
        + ' kept: encodeURIComponent(JSON.stringify(kept)).split(String.fromCharCode(39)).join("%27") }));'
    function arrange(wanted, screen) {
        shown = wanted;
        home = screen;
        const sizes = kinds.filter(k => wanted.includes(k.kind)).map(k => [k.kind, k.tall]);
        plasma('const wanted = ' + JSON.stringify(sizes) + '; const target = ' + screen + '; const bar = ' + (screen === Plasmoid.containment.screen ? Plasmoid.containment.availableScreenRect.y : 0) + ';'
            + 'kept = JSON.parse(decodeURIComponent("' + encodeURIComponent(Shared.widgetMemory).replace(/'/g, "%27") + '"));'
            // Plasma deletes the settings with the widget, so they are carried over to the next one of its kind.
            + 'const leaves = (d, w) => d.screen !== target || !wanted.some(k => w.type === "org.hyaline." + k[0]);'
            + 'desks.forEach(d => mine(d).filter(w => leaves(d, w)).forEach(w => {'
            + '  w.currentConfigGroup = ["General"]; const all = {}; w.configKeys.forEach(k => { all[k] = w.readConfig(k); });'
            + '  if (w.type === "org.hyaline.notes" && !all.noteId) all.noteId = String(w.id);'
            + '  kept[w.type] = all;'
            + '}));'
            + 'desks.forEach(d => {'
            // twice: the first removal only offers an undo and keeps the widget for a minute
            + '  for (let n = 0; n < 2; ++n) mine(d).filter(w => leaves(d, w)).forEach(w => w.remove());'
            + '  if (d.screen !== target) return;'
            // first free place in columns from the right, around everything that is already there
            + '  const snap = v => Math.floor(v / 16) * 16; const s = screenGeometry(target); const w = snap(gridUnit * 18);'
            + '  const low = s.height - 130 - bar;'
            // Plasma places from below the bar but measures from the top of the screen
            + '  const taken = d.widgets().map(o => ({ x: o.geometry.x, y: o.geometry.y - bar, width: o.geometry.width, height: o.geometry.height }));'
            + '  wanted.filter(k => !mine(d).some(o => o.type === "org.hyaline." + k[0])).forEach(k => {'
            + '    const h = snap(gridUnit * k[1]); let spot = [16, 16];'
            + '    search: for (let x = snap(s.width - w - 16); x >= 0; x -= w + 16) for (let y = 16; y + h <= low; y += 16)'
            + '      if (!taken.some(g => x < g.x + g.width + 16 && g.x < x + w + 16 && y < g.y + g.height + 16 && g.y < y + h + 16)) { spot = [x, y]; break search; }'
            + '    const n = d.addWidget("org.hyaline." + k[0], spot[0], spot[1], w, h); const old = kept["org.hyaline." + k[0]];'
            + '    if (n && old) { n.currentConfigGroup = ["General"]; Object.keys(old).forEach(key => n.writeConfig(key, old[key])); n.reloadConfig(); }'
            + '    taken.push({ x: spot[0], y: spot[1], width: w, height: h });'
            + '  });'
            + '});');
    }
    function plasma(script) {
        shell.connectSource("gdbus call --session --dest org.kde.plasmashell --object-path /PlasmaShell --method org.kde.PlasmaShell.evaluateScript '" + helpers + script + report + "'");
    }

    spacing: 16
    Component.onCompleted: plasma("")

    P5Support.DataSource {
        id: shell
        engine: "executable"
        onNewData: (source, data) => {
            disconnectSource(source);
            const text = data.stdout.slice(data.stdout.indexOf("{"), data.stdout.lastIndexOf("}") + 1);
            const state = text ? JSON.parse(text) : null;
            if (state && source.includes("const wanted")) { // right after a change Plasma still lists what it is about to delete
                Shared.widgetMemory = decodeURIComponent(state.kept);
            } else if (state) {
                page.screens = state.screens;
                page.shown = page.kinds.map(k => k.kind).filter(k => state.widgets.some(w => w[0] === k));
                page.home = state.widgets[0]?.[1] ?? page.home;
                seek.restart();
            }
        }
    }

    Group {
        title: page.screens.length > 1 ? i18n("Click the screen that should hold the widgets") : i18n("Screen")
        Item {
            id: map
            readonly property real across: Math.max(1, ...page.screens.map(s => s.x + s.w))
            readonly property real down: Math.max(1, ...page.screens.map(s => s.y + s.h))
            readonly property real zoom: Math.min((width - 40) / across, 112 / down)
            Layout.fillWidth: true
            Layout.preferredHeight: 134

            Repeater {
                model: page.screens
                PC.AbstractButton {
                    id: monitor
                    required property int index
                    required property var modelData
                    readonly property bool current: index === page.home

                    x: (map.width - map.across * map.zoom) / 2 + modelData.x * map.zoom + 3
                    y: (map.height - map.down * map.zoom) / 2 + modelData.y * map.zoom + 3
                    width: modelData.w * map.zoom - 6
                    height: modelData.h * map.zoom - 6
                    hoverEnabled: true
                    text: index === 0 ? i18n("Main screen") : i18n("Screen %1", index + 1)
                    Accessible.name: text
                    Accessible.checkable: true
                    Accessible.checked: current
                    onClicked: if (!current) page.arrange(page.shown, index)
                    Keys.onReturnPressed: click()

                    background: Kirigami.ShadowedImage {
                        radius: 9
                        source: Qt.resolvedUrl("../../../../../wallpapers/Hyaline/contents/images/2560x1440.jpg")
                        sourceSize.width: 420
                        fillMode: Image.PreserveAspectCrop
                        opacity: monitor.current || monitor.hovered ? 1 : 0.55
                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: -2
                            radius: 11
                            color: "transparent"
                            border.width: monitor.current || monitor.visualFocus ? 2 : 0
                            border.color: monitor.visualFocus ? Kirigami.Theme.focusColor : Kirigami.Theme.highlightColor
                        }
                    }
                    contentItem: Item {
                        PC.Label {
                            anchors { left: parent.left; bottom: parent.bottom; margins: 6 }
                            text: monitor.text
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                            color: "white"
                            style: Text.Raised
                            styleColor: Qt.rgba(0, 0, 0, 0.5)
                        }
                        Grid {
                            anchors { right: parent.right; top: parent.top; margins: 5 }
                            visible: monitor.current
                            layoutDirection: Qt.RightToLeft
                            flow: Grid.TopToBottom
                            rows: 4
                            spacing: 3
                            Repeater {
                                model: page.shown.length
                                Rectangle { width: 24; height: 11; radius: 3; color: "white"; opacity: 0.55 }
                            }
                        }
                    }
                }
            }
        }
    }
    Group {
        title: i18n("Show")
        GridLayout {
            Layout.margins: 8
            columns: 3
            columnSpacing: 8
            rowSpacing: 8
            uniformCellWidths: true
            Repeater {
                model: page.kinds
                Tile {
                    required property var modelData
                    Layout.preferredHeight: 46
                    title: modelData.name
                    glyph: modelData.glyph
                    on: page.shown.includes(modelData.kind)
                    onClicked: page.arrange(page.kinds.map(k => k.kind).filter(k => k === modelData.kind ? !on : page.shown.includes(k)), page.home)
                }
            }
        }
    }
    Group {
        title: i18n("Style")
        SwitchLine {
            title: i18n("Glass card behind widgets")
            hint: i18n("Easier to read on a busy wallpaper")
            on: Shared.widgetCards
            onFlipped: on => Shared.widgetCards = on
        }
    }
    Settings {
        kind: "weather"
        visible: true // the island shows it too
        title: i18n("Weather")
        TextLine {
            title: i18n("City")
            hint: Shared.weatherError
            placeholder: i18n("City name")
            value: Shared.city
            onWritten: v => Shared.setCity(v)
        }
        Line {
            title: i18n("Temperature")
            Choice {
                Layout.preferredWidth: 300
                labels: [i18n("Automatic"), "°C", "°F"]
                values: ["", "C", "F"]
                value: Shared.unit
                onPicked: v => Shared.setUnit(v)
            }
        }
    }
    Settings {
        kind: "clock"
        title: i18n("Clock")
        SwitchLine { title: i18n("Seconds"); on: Shared.clockSeconds; onFlipped: on => Shared.clockSeconds = on }
        Line {
            title: i18n("Time format")
            hint: i18n("Also in the bar")
            Choice {
                Layout.preferredWidth: 300
                labels: [i18n("Automatic"), i18n("12-hour"), i18n("24-hour")]
                values: ["", "12", "24"]
                value: Shared.clockFormat
                onPicked: v => Shared.clockFormat = v
            }
        }
    }
    Settings {
        kind: "calendar"
        title: i18n("Calendar")
        Line {
            title: i18n("Week starts on")
            Choice {
                Layout.preferredWidth: 380
                labels: [i18n("Automatic"), ...[6, 0, 1].map(d => Qt.locale().standaloneDayName(d, Locale.LongFormat))]
                values: [-1, 6, 0, 1]
                value: Shared.weekStart
                onPicked: v => Shared.weekStart = v
            }
        }
        SwitchLine { title: i18n("Public holidays"); on: Shared.holidays; onFlipped: on => Shared.holidays = on }
    }
    Settings {
        kind: "monitor"
        title: i18n("System monitor")
        SwitchLine { title: i18n("Temperatures"); on: Shared.monitorHeat; onFlipped: on => Shared.monitorHeat = on }
    }
    Settings {
        kind: "commits"
        title: i18n("Commit history")
        Line {
            title: i18n("Count")
            hint: Shared.commitSource === "github" ? i18n("The days of your GitHub profile") : i18n("Your commits in the project folders")
            Choice {
                Layout.preferredWidth: 300
                labels: [i18n("This computer"), "GitHub"]
                values: ["local", "github"]
                value: Shared.commitSource
                onPicked: v => Shared.commitSource = v
            }
        }
        TextLine {
            visible: Shared.commitSource === "github"
            title: i18n("GitHub name")
            hint: i18n("Empty: the account of the gh command, private work included")
            placeholder: i18n("From gh")
            value: Shared.githubName
            onWritten: v => Shared.githubName = v
        }
    }
    Settings {
        kind: "dev"
        visible: page.shown.includes("dev") || page.shown.includes("commits")
        title: i18n("Projects")
        TextLine {
            title: i18n("Folders")
            hint: i18n("Where your git projects are, separated by commas")
            placeholder: "~/projects, ~/code…"
            value: Shared.projectFolders
            onWritten: v => Shared.projectFolders = v
        }
    }
    Settings {
        kind: "photos"
        title: i18n("Photos")
        SliderLine {
            title: i18n("Next picture after")
            hint: i18n("Point at the picture to choose its folder")
            glyph: "photo"
            from: 1; to: 60; step: 1
            amount: Shared.photoMinutes
            reading: i18np("1 minute", "%1 minutes", Math.round(amount))
            onChosen: v => Shared.photoMinutes = Math.round(v)
        }
    }
}
