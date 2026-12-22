// Top bar and dock. Replaces every existing panel; install.sh backs the old ones up first.
// Keep the pinned apps of the dock or task manager that goes. Empty when they were never changed.
const oldDock = panels().reduce((all, p) => all.concat(p.widgets()), []).find(w => ["org.hyaline.dock", "org.kde.plasma.icontasks", "org.kde.plasma.taskmanager"].includes(w.type));
let pinned = [];
if (oldDock) {
    oldDock.currentConfigGroup = ["General"];
    pinned = oldDock.readConfig("launchers", []);
}
panels().forEach(p => p.remove());

const bar = new Panel;
bar.location = "top";
bar.height = 34;
bar.floating = true; // a capsule on the empty desktop, see kit/BarShape.qml
bar.lengthMode = "fill";
bar.hiding = "none";
bar.opacity = "translucent";
bar.floatingApplets = true; // popups hang free of the bar
["org.hyaline.menu", "org.kde.plasma.appmenu", "org.kde.plasma.panelspacer", "org.hyaline.island", "org.kde.plasma.panelspacer"].forEach(w => bar.addWidget(w));

// Network, sound and battery live in the status widget, notifications come out of the island.
bar.addWidget("org.hyaline.tray");
bar.addWidget("org.hyaline.status");

const dock = new Panel;
dock.location = "bottom";
dock.height = 74;
dock.floating = true;
dock.lengthMode = "fit";
dock.alignment = "center";
dock.hiding = "dodgewindows";
dock.opacity = "translucent";
const apps = dock.addWidget("org.hyaline.dock");
if (pinned.length > 0) {
    apps.currentConfigGroup = ["General"];
    apps.writeConfig("launchers", pinned);
    apps.reloadConfig();
}
print(dock.id); // install.sh waits until this panel is saved

// Two tidy columns of glass widgets at the right of the primary screen. The user's own widgets stay.
desktops().filter(d => d.screen === 0 && !d.widgets().some(w => w.type.startsWith("org.hyaline."))).forEach(d => {
    const screen = screenGeometry(d.screen);
    // Plasma puts desktop widgets on a 16 px grid at the next login; off-grid gaps would close up.
    const snap = v => Math.floor(v / 16) * 16;
    const gap = 16;
    const width = snap(gridUnit * 18);
    const clock = snap(gridUnit * 7.2);
    const monitor = snap(gridUnit * 9);
    const room = screen.height - bar.height - dock.height - gap * 5; // short screens get a shorter forecast
    const weather = snap(Math.min(gridUnit * 17, room - clock - monitor));
    const columns = [
        [["clock", clock], ["weather", weather], ["monitor", monitor]],
        [["calendar", snap(gridUnit * 18)], ["media", snap(gridUnit * 10)], ["battery", snap(gridUnit * 10)]]
    ];
    columns.slice(0, screen.width < 1200 ? 1 : 2).forEach((column, n) => {
        const x = snap(screen.width - (width + gap) * (n + 1));
        let y = gap; // counted from below the bar
        column.forEach(([name, height]) => {
            if (y + height <= room + gap * 3) {
                d.addWidget("org.hyaline." + name, x, y, width, height);
                y += height + gap;
            }
        });
    });
});
