# Hyaline

[![Plasma 6.8+](https://img.shields.io/badge/KDE%20Plasma-6.8%2B-1d99f3)](#will-it-work-on-my-computer)
[![Wayland](https://img.shields.io/badge/session-Wayland-ffbc00)](#will-it-work-on-my-computer)
[![License: GPL-3.0](https://img.shields.io/badge/license-GPL--3.0-3ccf6d)](LICENSE)

A liquid-glass desktop for KDE Plasma 6.8 and newer on Wayland, with a macOS-like layout: a top bar, a control island in its centre, a floating dock, traffic-light titlebars and glass widgets. "Hyaline" (HI-uh-lin) means "like glass", from the Greek word for glass.

![Hyaline in motion: dock, notifications, control island, window previews, app launcher, light look](docs/demo.webp)

![Desktop with widgets](docs/desktop.webp)
![The light look](docs/desktop-light.webp)
![App windows](docs/windows.webp)

| Controls | Today |
| --- | --- |
| ![Controls tab](docs/island.webp) | ![Today tab](docs/today.webp) |
| **Notifications** | **System** |
| ![Notifications tab](docs/notifications.webp) | ![System tab](docs/system.webp) |

Everything installs into your home folder. No root access is needed, and one script puts your old desktop back.

**Quick start** (the [packages it needs](#requirements) first):

```sh
git clone https://github.com/maremon7415/hyaline.git
cd hyaline
./install.sh
```

Then log out and back in. To go back: `./uninstall.sh`.

> Hyaline 0.3 is an early release, tested on one Arch laptop with AMD graphics. Please [report](https://github.com/maremon7415/hyaline/issues) what breaks on yours.

## What you get

- **Glass**: blur and edge refraction on panels, popups, menus and titlebars, drawn by the [kwin-effects-glass](https://github.com/4v3ngR/kwin-effects-glass) engine by 4v3ngR.
- **Top bar**: a short floating capsule on the empty desktop. Smaller windows leave it alone; under a maximized window it joins the screen edge and takes the colour of that app. It holds a system menu, the global menu of the active app, the control island, the tray, and network, sound and battery status.
- **Control island**: the clock in the middle of the bar opens a panel with four tabs.
  - *Controls*: Wi-Fi, Bluetooth, sound, brightness, media, power, the dark or light look, and shortcuts.
  - *Today*: weather, a to-do list and a focus timer. The timer turns on Do Not Disturb while it runs and offers a break when it ends.
  - *Notifications*: everything you received, grouped by app, and Do Not Disturb.
  - *System*: processor, memory, storage, network and battery, the busiest apps, and the volume of each app.
- **Notifications**: they fall out of the clock as a drop of water, become a glass card, and flow back when their time is up. Buttons, quick replies, pictures and file copy progress work inside the card. The clock also shows a running copy, the focus timer or the song that plays, and the volume, brightness or keyboard layout when you change it.
- **Volume and brightness on the bar**: turn the wheel right of the clock for the volume, left of it for the brightness of that screen. Rest the pointer there to see the level.
- **Tray**: one-colour app icons that show their real colour under the pointer, a drawer for the ones you hide, clipboard history with search and pins, USB drives with an eject button, and a dot while an app uses the camera or microphone.
- **Dock**: clear glass, frosted, solid, or icons without any glass. Icons swell under the pointer and bounce when an app starts. A number shows unread notifications, and resting on an open app shows live pictures of its windows. A bar on the icon shows how far a copy or download is. Meta+1 to Meta+9 open or switch to the first nine apps. *Downloads* opens your newest files in one click, to open, drag out or throw away. Drag to reorder, right-click for windows and app actions, drop files on Downloads or the trash. It moves out of the way of windows.
- **App launcher**: the Apps icon in the dock, or the Meta key, opens a glass sheet with search, categories, recent apps and a grid of every app. The search also finds files in your home folder, settings, sums and unit conversions, and actions such as *Restart* or *Lock Screen*. The last row searches the web. Right-click an app to keep it in the dock.
- **Titlebars**: translucent, with rounded corners and close, minimize and maximize dots.
- **App windows and menus**: Dolphin and other Qt apps become glass inside too, through a Kvantum theme, and so do right-click menus. GTK 3, GTK 4 and libadwaita apps get matching colours, buttons and titlebar dots. Konsole gets a matching profile unless you already chose one.
- **Window switcher**: Alt+Tab shows a strip of glass with large app icons.
- **Screen corners**: push the pointer into a corner to see all windows, show the desktop or lock the screen. You choose what each of the four does.
- **Splash screen**: a drop of glass that fills while Plasma starts.
- **Desktop widgets**: they lie straight on the wallpaper, or on glass cards if you prefer.
  - Clock with seconds, world clock, weather with the chance of rain, calendar with holidays, system monitor, and batteries of the laptop, mouse, headphones and phone
  - Media player, to-do list and notes, photos, and your phone through KDE Connect: battery, ring, clipboard and files
  - For developers: git state of your projects, open ports and containers, and a heatmap of your commits with your streak, from this computer or from GitHub
  - Right-click a widget and choose *Customize Hyaline* for its settings
- **Icons and pointers**: Hyaline's own icons for folders, system parts and common apps, and its own set of mouse pointers. Other apps keep the icon of the pack you have.
- **Window motion**: windows open with a soft overshoot and close quickly.
- **Dark and light**: two complete looks with their own colours, glass and wallpaper. Pick one, or *Auto* to go light by day and dark at night. The light and dark tiles in System Settings switch to them as well.

![Notifications drop out of the clock](docs/drops.webp)
![App launcher](docs/launcher.webp)

### Make it yours

Open the system menu at the left of the bar and choose *Customize Hyaline*. Or right-click the dock, the bar or a widget and choose it there: that opens the page with its settings. Every change shows at once:

| Page | What you can change |
| --- | --- |
| Appearance | dark, light or automatic, clear, balanced or tinted glass, blur, edge bending, accent colour, also taken from your wallpaper |
| Dock | clear, frosted or solid glass, or icons only, icon size and spacing, magnification, when it hides, what a click does, which open apps it lists, what it shows, web search in the launcher |
| Top bar | shape and width, date, seconds, 12 or 24 hours, volume and brightness in the clock, notifications, quiet while focusing |
| Windows | buttons left or right, round or crisp corners, what the four screen corners do, pointer size |
| Motion | speed, how windows open, water effects |
| Desktop widgets | which ones, on which screen, and their own settings: city and °C or °F, clock format, first day of the week, commits from this computer or from GitHub, project folders and more |

![Customize Hyaline, page Dock](docs/customize.webp)

## Will it work on my computer?

| Your desktop | |
| --- | --- |
| KDE Plasma 6.8 or newer, Wayland | Yes |
| KDE Plasma on X11, or older than 6.8 | No. The installer stops before it changes anything |
| GNOME, Hyprland, Sway, Cinnamon, Xfce, COSMIC | No. Hyaline is made of plugins for Plasma and KWin |

| Your system | |
| --- | --- |
| Arch Linux with AMD graphics | Tested, with one and two screens |
| Other distributions with Plasma 6.8 | Should work once the build packages are there, not tested |
| Intel and NVIDIA graphics | Not tested |
| Systems without build tools, such as SteamOS or Kinoite | Not supported |

It cannot be a one-click *Get New* theme in System Settings: those hold only pictures and scripts, and the glass engine and the titlebar have to be compiled for your KWin.

## Requirements

- KDE Plasma 6.8 or newer, in the Wayland session
- An internet connection for the first install, to download the engine source
- The packages below, because the engine and the titlebar are compiled for your exact KWin version

Arch:

```sh
sudo pacman -S --needed base-devel git cmake extra-cmake-modules qt6-tools vulkan-headers \
    kwin plasma-workspace plasma-desktop plasma-nm plasma-pa powerdevil bluedevil ksystemstats kvantum
```

Fedora (based on the engine's own list; Hyaline has not been tested on Fedora yet):

```sh
sudo dnf install git cmake make gcc-c++ extra-cmake-modules vulkan-headers \
    kwin-devel kdecoration-devel plasma-workspace-devel libplasma-devel \
    qt6-qtbase-devel qt6-qtbase-private-devel qt6-qttools-devel \
    kf6-kcoreaddons-devel kf6-kconfig-devel kf6-kcmutils-devel kf6-kconfigwidgets-devel kf6-kcrash-devel \
    kf6-kglobalaccel-devel kf6-kguiaddons-devel kf6-ki18n-devel kf6-kio-devel \
    kf6-knotifications-devel kf6-kwindowsystem-devel libepoxy-devel libdrm-devel wayland-devel kvantum
```

Optional, for single features:

| Package | What it is for |
| --- | --- |
| `kvantum` | glass inside app windows. Install it before Hyaline |
| `kde-gtk-config` | matching GTK 3 apps |
| `kdeconnect` | the phone widget |
| `github-cli`, signed in with `gh auth login` | the commit widget with GitHub as its source, private work included. Without it, type your GitHub name in *Customize Hyaline* and it shows your public profile |

For macOS-style app icons, install the MacTahoe or WhiteSur icon theme. Hyaline uses them if they are there, and otherwise Papirus or Breeze.

## Install

1. Install the [packages](#requirements) for your distribution.
2. Open a terminal inside your Plasma session and get Hyaline:

   ```sh
   git clone https://github.com/maremon7415/hyaline.git
   cd hyaline
   ```

   Without git, download the [latest release](https://github.com/maremon7415/hyaline/releases/latest) and unpack it.
3. Run `./install.sh`, as your own user and not as root. It takes a few minutes, most of it compiling.
4. Log out and back in. The glass and the titlebars only start with a new session.

After that, open *Customize Hyaline* from the system menu at the left of the bar.

Hyaline was called Kaach at first. If you have Kaach, run `./install.sh` the same way: it takes over your layout, notes, settings and backup under the new name.

### What it changes

- Your panels are replaced by the top bar and the dock.
- The colours, Plasma theme, icons, mouse pointers, wallpaper, titlebar style and some window effects are switched to Hyaline.
- KWin's own blur is switched off, because the engine replaces it.
- Your pinned apps move to the new dock, and the Meta+1 to Meta+9 shortcuts for taskbar apps with them. If you gave those shortcuts other keys, they keep them.
- The Qt widget style is switched to Kvantum, the GTK theme to Hyaline, and Konsole gets a Hyaline profile if you had not picked one.
- Glass widgets are added to the desktop. Widgets you already had stay.
- The stock system tray and its notification popups are replaced by the tray and the island.
- A small script, `~/.config/plasma-workspace/env/hyaline.sh`, tells KWin where to find the engine and the titlebar.

Before any of this, the settings files listed in `files.sh` are saved in `~/.local/share/hyaline/backup`.

## Update

```sh
cd hyaline
git pull
./install.sh
```

Then log out and back in. If you downloaded an archive, unpack the new one and run its `./install.sh`. Your panels, widgets, pinned apps and choices stay, so a new default, such as the smaller dock of 0.3, does not change the size of yours: set it in *Customize Hyaline*, page Dock.

What changed is listed with each [release](https://github.com/maremon7415/hyaline/releases).

## Go back

```sh
./uninstall.sh
```

This removes Hyaline and restores the saved settings files. Changes you made to those same settings **after** installing Hyaline are lost, for example new panels, virtual desktops or theme choices. If you deleted the repository, download it again; the backup is in your home folder, not in the repository.

Your to-do list, weather city and the choices you made for the dock, bar and widgets stay in `~/.config/hyalinerc`, and the text of note widgets in `~/.config/hyaline-notesrc`. Delete those files if you do not want them.

## After a Plasma update

Run `./install.sh` again, then log out and back in. The engine is compiled again only when KWin, the engine or the titlebar changed; `HYALINE_REBUILD=1 ./install.sh` forces it.

The engine and titlebar work only with the KWin version they were built for. After an update Hyaline leaves them out, so you can still log in. Until you rerun the script you get the default titlebars and no blur.

Rerunning keeps your panels, pinned apps, wallpaper and theme choices, and never overwrites the original backup. To get the default Hyaline layout again, uninstall and install.

## Troubleshooting

| What you see | What to do |
| --- | --- |
| No blur, and the old titlebars | Log out and back in. After a Plasma update, run `./install.sh` again first |
| The installer says a tool is missing, or the build fails | Install the [packages](#requirements). The full log is `~/.cache/hyaline/build.log` |
| Window buttons on the wrong side in Chrome, Electron or GTK apps | Restart the app. The side is set in *Customize Hyaline*, page Windows |
| A panel or widget is missing or looks broken | `systemctl --user restart plasma-plasmashell` |
| The commit widget shows too few days, or no streak | It counts only the git projects on this computer. Choose GitHub in *Customize Hyaline*, page Desktop widgets, or name your project folders there |
| The weather is in °F or °C and you want the other | *Customize Hyaline*, page Desktop widgets |
| The desktop is slow | Lower *Blur* and *Edge bending*. A video wallpaper costs more than all of Hyaline |
| You want your old desktop back | `./uninstall.sh`. If you cannot log in to Plasma, run it in a text console (Ctrl+Alt+F3) |

## Tuning

Most things are in *Customize Hyaline*. For the rest:

- **Glass**: `glass.conf` holds the values a first install starts with. Later, change the same keys in `~/.config/kwinrc`, group `Effect-blurplus`.
- **Colours and shapes**: edit the design tokens at the top of `tools/build_assets.py`, run it and the other `tools/build_*.py` scripts, then run `./install.sh`. They need Python, `rsvg-convert`, ImageMagick and Qt's `qsb`.
- **Titlebar size and spacing**: the constants at the top of `decoration/decoration.cpp`.

## Contributing

Bug reports and pull requests are welcome. For a bug, say which distribution, Plasma version and graphics chip you have; the [form](https://github.com/maremon7415/hyaline/issues/new/choose) asks for it.

Run `python3 tools/check.py`, `node tools/wave.test.js` and `shellcheck -x *.sh data/hyaline/*.sh` before you send a change. Most of the desktop is QML in `data/plasma/plasmoids`, with the shared parts in `data/hyaline/kit`: copy a changed file to the same place in `~/.local/share` and restart plasmashell to try it.

## Privacy

Hyaline has no telemetry and needs no account.

- **Weather** contacts [open-meteo.com](https://open-meteo.com), and only after you type a city. It sends the city name, then its coordinates.
- **Web search** in the launcher opens [duckduckgo.com](https://duckduckgo.com) in your browser with the words you typed, when you choose that row or press Return and nothing else matches. Nothing is sent while you type. *Customize Hyaline*, page Dock, turns it off.
- **Commit history** counts the git commits on this computer. Only if you choose GitHub in *Customize Hyaline*, page Desktop widgets, it asks [github.com](https://github.com) every half hour for the days of your profile, through the `gh` command if you use it. While GitHub does not answer it tries once a minute.
- **Album art** is loaded from the address your media player gives. For a streaming service that is usually a web address.

`install.sh` downloads the engine source from GitHub, at one fixed commit.

## Performance

These are design choices, not benchmark results:

- Glass is drawn only where a window asks for it: panels, popups and titlebars. Forcing it onto every window is off.
- Window motion only changes size and opacity, so windows are not redrawn while they move.
- All windows share two shadow images, one for the active window and one for the rest.
- Weather is fetched once for all widgets, at most every 20 minutes.
- Everything on the desktop that changes once a second changes in the same frame: the clock, the gauges and the water in them. While nothing happens the screen is drawn a little over once a second, not almost three times.
- The list of busiest apps, the graphs and the lists in popups read nothing while they are closed.

These are measured, in a virtual Plasma 6.8.4 session without a graphics chip, against version 0.2.2. The steps will differ on a real one:

| | 0.2.2 | 0.3 |
| --- | --- | --- |
| Frames drawn on an idle desktop with six widgets, in 12 s | 34 | 16 |
| Processor use of that desktop, shell and KWin together, of one core | 26 % | 13 % |
| Layout of the dock for one pointer move, 12 apps | 0.44 ms | 0.06 ms |
| Running `./install.sh` again when nothing has to be compiled | 23 s | about 1 s |

If your graphics chip struggles, lower *Blur* and *Edge bending* in *Customize Hyaline*. A video wallpaper is the most expensive thing you can add: on the test laptop plasmashell used about 2 % of one core with a picture and about half a core with a 60 fps video.

## Known limits

- GTK apps follow the colours but stay solid, because GTK cannot blur what is behind a window. Flatpak apps may not see the theme.
- Electron apps such as VS Code draw their own window and stay as they are.
- The lock screen and the logout screen keep Plasma's layout. Only their colours, icons and wallpaper change. So does the volume popup, which now only appears when a fullscreen app covers the bar.
- System Settings and Discover stay solid inside, because their pages paint an opaque background.
- Desktop widgets have a glass look but no live blur behind them.
- The numbers on dock icons count unread notifications. A count that an app keeps only for itself is not shown.
- The power profile tile is hidden on computers that offer no profiles.
- X11 sessions are not supported.
- Konsole stays dark in the light look, because a terminal profile cannot follow the colour scheme.
- Apps that are open while you switch between dark and light may need a restart to change fully.

## Licence

GPL-3.0, see [LICENSE](LICENSE). The glass engine is by [4v3ngR](https://github.com/4v3ngR/kwin-effects-glass) and is also GPL-3.0. It is downloaded and built on your computer with the small patch in `engine/`, not included here.

Hyaline is an independent project. It is not affiliated with or endorsed by Apple, and it contains no Apple artwork.
