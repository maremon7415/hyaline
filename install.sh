#!/usr/bin/env bash
# Builds and installs Hyaline for the current user. No root, nothing outside your home directory.
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"

ENGINE_REPO=https://github.com/4v3ngR/kwin-effects-glass.git
ENGINE_COMMIT=a589608d036b3742b3cbae1632428419ededadb3
DATA=${XDG_DATA_HOME:-$HOME/.local/share}
CONFIG=${XDG_CONFIG_HOME:-$HOME/.config}
HYALINE=$DATA/hyaline
BACKUP=$HYALINE/backup
BUILD=${XDG_CACHE_HOME:-$HOME/.cache}/hyaline
# shellcheck source=files.sh
source ./files.sh

say() { printf '\033[1;34m::\033[0m %s\n' "$*"; }
die() { printf '\033[1;31merror:\033[0m %s\n' "$*" >&2; exit 1; }

# ---- checks, before anything is touched ----
[ "$(id -u)" -ne 0 ] || die "run this as your normal user, not root"
for tool in git cmake make g++ kwin_wayland plasmashell plasma-apply-lookandfeel kwriteconfig6 kreadconfig6 gdbus; do
    command -v "$tool" >/dev/null || die "'$tool' is missing. The packages to install are listed in README.md"
done
version=$(plasmashell --version | grep -oE '[0-9]+\.[0-9]+' | head -1)
[ "$(printf '6.8\n%s\n' "$version" | sort -V | head -1)" = 6.8 ] || die "Plasma 6.8 or newer is required, found $version"
[ "${XDG_SESSION_TYPE:-wayland}" = wayland ] || die "Hyaline needs the Wayland session"
shell_running() {
    [[ $(gdbus call --session --dest org.freedesktop.DBus --object-path / --method org.freedesktop.DBus.NameHasOwner org.kde.plasmashell 2>/dev/null) == *true* ]]
}
shell_running || die "plasmashell is not running. Run this from a terminal inside your Plasma session"

# ---- build ----
[ -e "$BUILD" ] || [ ! -d "${BUILD%/*}/kaach" ] || mv "${BUILD%/*}/kaach" "$BUILD" # the old name of Hyaline
mkdir -p "$BUILD"
# The build takes a minute, so it is kept until KWin, the engine or the titlebar changes. HYALINE_REBUILD=1 builds anyway.
# KWin's own files are part of the mark: distributions rebuild it without a new version number.
kwin=$(command -v kwin_wayland)
mark=$({ echo "$ENGINE_COMMIT ${VULKAN_INCLUDE_DIR:-}"; cat "$kwin" "$(ldd "$kwin" | awk '/libkwin\.so/ { print $3 }')" engine/*.patch decoration/*; } | sha256sum)
if [ -z "${HYALINE_REBUILD:-}" ] && [ "$(cat "$BUILD/stage/mark" 2>/dev/null)" = "$mark" ]; then
    say "The glass engine and titlebar are already built for this KWin"
else
    say "Building the glass engine and titlebar"
    git init --quiet "$BUILD/engine"
    # By commit, so it still works if the branch upstream is rewritten.
    git -C "$BUILD/engine" cat-file -e "$ENGINE_COMMIT^{tree}" 2>/dev/null ||
        git -C "$BUILD/engine" fetch --quiet --depth 1 "${HYALINE_ENGINE_SRC:-$ENGINE_REPO}" "$ENGINE_COMMIT" || die "could not download the glass engine"
    git -C "$BUILD/engine" checkout --quiet --force --detach "$ENGINE_COMMIT"
    git -C "$BUILD/engine" apply "$PWD/engine/bar-colour.patch"
    # A build made against another KWin must not be reused.
    rm -rf "$BUILD/engine-build" "$BUILD/decoration-build" "$BUILD/stage"
    vulkan=()
    [ -z "${VULKAN_INCLUDE_DIR:-}" ] || vulkan=(-DVulkan_INCLUDE_DIR="$VULKAN_INCLUDE_DIR")
    # Chained, because "set -e" does not stop a group that is followed by "||".
    {
        cmake -S "$BUILD/engine" -B "$BUILD/engine-build" -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr -DKDE_INSTALL_PLUGINDIR=/plugins "${vulkan[@]}" &&
            cmake --build "$BUILD/engine-build" -j"$(nproc)" &&
            DESTDIR="$BUILD/stage" cmake --install "$BUILD/engine-build" &&
            cmake -S decoration -B "$BUILD/decoration-build" -DCMAKE_BUILD_TYPE=Release &&
            cmake --build "$BUILD/decoration-build" -j"$(nproc)" &&
            cmake --install "$BUILD/decoration-build" --prefix "$BUILD/stage/plugins"
    } >"$BUILD/build.log" 2>&1 || {
        grep -m 5 -iE 'error[: ]' "$BUILD/build.log" >&2 || tail -n 15 "$BUILD/build.log" >&2
        die "build failed, full log: $BUILD/build.log"
    }
fi
[ -f "$BUILD/stage/plugins/kwin/effects/plugins/glass.so" ] || die "the engine built without its plugin, see $BUILD/build.log"
echo "$mark" >"$BUILD/stage/mark" # last, so a build that broke off is never reused

# ---- 0.1 was called Kaach: take over its backup, layout and choices ----
if [ -f "$DATA/kaach/manifest" ] && [ ! -e "$HYALINE" ]; then
    say "Renaming your Kaach setup to Hyaline"
    trap 'shell_running || (setsid kstart plasmashell >/dev/null 2>&1 &)' EXIT
    kquitapp6 plasmashell >/dev/null 2>&1 || true # it writes its layout on exit
    for _ in $(seq 50); do
        shell_running || break
        sleep 0.2
    done
    ! shell_running || die "plasmashell did not quit, nothing was changed. Try again"
    for f in kaachrc kaach-notesrc; do
        [ ! -f "$CONFIG/$f" ] || mv "$CONFIG/$f" "$CONFIG/${f/kaach/hyaline}"
    done
    # Names only, never a folder of the user that happens to be called the same.
    for f in "${CONFIG_FILES[@]/#/$CONFIG/}" "$CONFIG/hyalinerc" ~/.gtkrc-2.0; do
        [ ! -e "$f" ] || find -L "$f" -type f -exec sed -i --follow-symlinks -E \
            -e 's/org\.kaach\./org.hyaline./g; s/kaach_motion/hyaline_motion/g; s#/gtk-4\.0/kaach\.css#/gtk-4.0/hyaline.css#g' \
            -e 's#/(wallpapers|themes)/Kaach#/\1/Hyaline#g; s#(^|[^/[:alnum:]_])Kaach#\1Hyaline#g' {} +
    done
    rm -rf "$CONFIG/Kvantum/Kaach"
    rm -f "$CONFIG/plasma-workspace/env/kaach.sh"
    [ ! -L ~/.icons/Kaach-cursors ] || rm ~/.icons/Kaach-cursors
    sed -i 's#^\./kaach/#./hyaline/#' "$DATA/kaach/manifest" # so the files it no longer has are removed below
    mv "$DATA/kaach" "$HYALINE" # last: from here on this is an update of Hyaline
fi

# ---- back up each file once; a reinstall must not replace the original ----
[ -s "$BACKUP/.saved" ] || say "Backing up your current desktop settings"
mkdir -p "$BACKUP"
touch "$BACKUP/.saved"
for f in "${CONFIG_FILES[@]}"; do
    ! grep -qxF "$f" "$BACKUP/.saved" || continue
    rm -rf "${BACKUP:?}/$f"
    # -L: a symlink into a dotfiles repo must be saved as content, KDE writes through it.
    mkdir -p "$(dirname "$BACKUP/$f")"
    [ ! -e "$CONFIG/$f" ] || cp -RLp "$CONFIG/$f" "$BACKUP/$f"
    echo "$f" >>"$BACKUP/.saved"
done
trap '[ $? -eq 0 ] || echo "Stopped half way. Run ./install.sh again, or ./uninstall.sh to go back." >&2
    shell_running || (setsid kstart plasmashell >/dev/null 2>&1 &)' EXIT

# ---- install ----
say "Installing files"
mkdir -p "$HYALINE" "$CONFIG/plasma-workspace/env"
rm -rf "$HYALINE/plugins.new"
cp -R "$BUILD/stage/plugins" "$HYALINE/plugins.new"
rm -rf "$HYALINE/plugins"
mv "$HYALINE/plugins.new" "$HYALINE/plugins"
kwin_wayland --version >"$HYALINE/built-for"
(cd data && find -L . -type f | sort) >"$HYALINE/manifest.new"
if [ -f "$HYALINE/manifest" ]; then
    # Files an older version had and this one does not.
    while IFS= read -r f; do
        rm -f "$DATA/$f"
        (cd "$DATA" && rmdir -p "$(dirname "$f")") 2>/dev/null || true # only empty folders go
    done < <(comm -23 <(sort "$HYALINE/manifest") "$HYALINE/manifest.new")
fi
mv "$HYALINE/manifest.new" "$HYALINE/manifest" # before copying, so an interrupted copy can be uninstalled
keep=
[ ! -e "$DATA/konsole/Hyaline.profile" ] || keep=./konsole/Hyaline.profile # Konsole saves the user's font and size in it
# -L: some pointers are links to others. New files instead of overwritten ones, because running apps have the old ones open.
(cd data && grep -vxF "$keep" "$HYALINE/manifest" | tr '\n' '\0' | xargs -0 cp -L --parents --remove-destination --no-preserve=mode -t "$DATA")
# One app icon pack is enough. Apps like Discover list every file of every inherited theme and freeze on several.
for theme in Hyaline:-dark:-Dark:breeze-dark HyalineLight:-light:-Light:breeze; do
    IFS=: read -r theme low high breeze <<<"$theme"
    for pack in "MacTahoe$low" "WhiteSur$low" "Papirus$high"; do
        if [ -d "$DATA/icons/$pack" ] || [ -d "/usr/share/icons/$pack" ]; then
            sed -i "s/^Inherits=.*/Inherits=$pack,$breeze,hicolor/" "$DATA/icons/$theme/index.theme"
            break
        fi
    done
done
command -v kvantummanager >/dev/null || sed -i 's/^widgetStyle=.*/widgetStyle=Breeze/' "$DATA"/plasma/look-and-feel/org.hyaline.*/contents/defaults
touch "$DATA/icons/hicolor" # an old icon-theme.cache left there by another app would hide the new icons
mkdir -p ~/.icons
ln -sfn "$DATA/icons/Hyaline-cursors" ~/.icons/Hyaline-cursors # Plasma lists pointers from here, not from $DATA
rm -rf "$CONFIG/Kvantum/Hyaline" # Kvantum reads user themes only from here
mkdir -p "$CONFIG/Kvantum"
cp -R "$HYALINE/Kvantum/Hyaline" "$CONFIG/Kvantum/Hyaline"
cat >"$CONFIG/plasma-workspace/env/hyaline.sh" <<ENV
# Hyaline: lets KWin find the glass engine and titlebar.
# Skipped when KWin was updated since the build, so an old plugin can never break login.
if [ "\$(kwin_wayland --version 2>/dev/null)" = "\$(cat "$HYALINE/built-for" 2>/dev/null)" ]; then
    export QT_PLUGIN_PATH="$HYALINE/plugins\${QT_PLUGIN_PATH:+:\$QT_PLUGIN_PATH}"
fi
ENV

# ---- apply ----
set_kwin() { kwriteconfig6 --file kwinrc --group "$1" --key "$2" "$3"; }
rerun=
! grep -qs '^plugin=org\.hyaline\.' "$CONFIG/plasma-org.kde.plasma.desktop-appletsrc" || rerun=1
while IFS='=' read -r key value; do
    # On a rerun only what is new: the rest may have been changed in Customize Hyaline.
    [ -n "$rerun" ] && [ -n "$(kreadconfig6 --file kwinrc --group Effect-blurplus --key "$key")" ] || set_kwin Effect-blurplus "$key" "$value"
done < <(grep -vE '^(#|$)' glass.conf)
if [ -n "$rerun" ]; then
    # Rerun after a Plasma update: pinned apps, added widgets and theme choices belong to the user now.
    say "Hyaline panels are already there, keeping your layout and theme choices"
    if [ "$(kreadconfig6 --file kdeglobals --group KDE --key DefaultLightLookAndFeel)" = org.hyaline.dark ]; then
        # From before there was a light Hyaline. The app style called "kvantum" is the light one now.
        kwriteconfig6 --file kdeglobals --group KDE --key DefaultLightLookAndFeel org.hyaline.light
        for f in "$CONFIG/kdeglobals" "$CONFIG/kdedefaults/kdeglobals"; do
            [ "$(kreadconfig6 --file "$f" --group KDE --key widgetStyle)" != kvantum ] ||
                kwriteconfig6 --file "$f" --group KDE --key widgetStyle kvantum-dark
        done
    fi
else
    say "Applying the theme"
    set_kwin Plugins glassEnabled true
    set_kwin Plugins blurEnabled false # the engine replaces it; both at once would blur twice
    set_kwin Plugins contrastEnabled false
    set_kwin Plugins hyaline_motionEnabled true
    set_kwin Plugins scaleEnabled false
    set_kwin Plugins magiclampEnabled true
    set_kwin Plugins squashEnabled false
    plasma-apply-lookandfeel -a org.hyaline.dark >/dev/null
    # The light and dark tiles in System Settings, and its day and night switch, apply these.
    kwriteconfig6 --file kdeglobals --group KDE --key DefaultDarkLookAndFeel org.hyaline.dark
    kwriteconfig6 --file kdeglobals --group KDE --key DefaultLightLookAndFeel org.hyaline.light
    set_kwin org.kde.kdecoration2 library org.hyaline.decoration
    set_kwin org.kde.kdecoration2 theme Hyaline
    # KDE copies the button side to GTK, which Chromium and Electron apps read too, but only when it is told of a change.
    for side in Left: Right:IAX; do
        kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key "ButtonsOn${side%:*}" --delete
        kwriteconfig6 --notify --file kwinrc --group org.kde.kdecoration2 --key "ButtonsOn${side%:*}" "${side#*:}"
    done
    if command -v kvantummanager >/dev/null; then
        kwriteconfig6 --file "$CONFIG/Kvantum/kvantum.kvconfig" --group General --key theme Hyaline
    else
        say "Kvantum is not installed, so app windows stay solid. Install it, then uninstall and install Hyaline for glass inside apps"
    fi
    [ -n "$(kreadconfig6 --file konsolerc --group 'Desktop Entry' --key DefaultProfile)" ] ||
        kwriteconfig6 --file konsolerc --group 'Desktop Entry' --key DefaultProfile Hyaline.profile
    plasma-apply-wallpaperimage "$DATA/wallpapers/Hyaline" >/dev/null || true
    # KDE's GTK module writes the theme name everywhere GTK looks.
    gtk() { gdbus call --session --dest org.kde.kded6 --object-path /modules/gtkconfig --method "org.kde.GtkConfig.$1" "${@:2}" 2>/dev/null; }
    if old=$(gtk gtkTheme); then
        [ -s "$BACKUP/gtk-theme" ] || cut -d"'" -f2 <<<"$old" >"$BACKUP/gtk-theme"
        gtk setGtkTheme Hyaline >/dev/null || true
    else
        say "kde-gtk-config is not installed, so GTK 3 apps keep their look"
    fi
    # libadwaita ignores themes and reads only this file. The import must be its first line.
    mkdir -p "$CONFIG/gtk-4.0"
    css=$(grep -v 'themes/Hyaline/' "$CONFIG/gtk-4.0/gtk.css" 2>/dev/null || true)
    printf '%s\n' "@import url(\"file://$DATA/themes/Hyaline/gtk-4.0/hyaline.css\");" "$css" >"$CONFIG/gtk-4.0/gtk.css.new"
    mv "$CONFIG/gtk-4.0/gtk.css.new" "$CONFIG/gtk-4.0/gtk.css" # replaces a symlink instead of writing into another theme
    layout=$DATA/plasma/look-and-feel/org.hyaline.dark/contents/layouts/org.kde.plasma.desktop-layout.js
    dock=$(gdbus call --session --dest org.kde.plasmashell --object-path /PlasmaShell \
        --method org.kde.PlasmaShell.evaluateScript "$(cat "$layout")") || die "plasmashell did not accept the new layout"
    # plasmashell saves panels up to 10 seconds later; logging out sooner would lose them.
    say "Waiting until the new layout is saved"
    sleep 6
    for _ in $(seq 30); do
        [ -z "$(kreadconfig6 --file plasmashellrc --group PlasmaViews --group "Panel ${dock//[!0-9]/}" --key panelLengthMode)" ] || break
        sleep 1
    done
fi
bash "$HYALINE/look.sh" sync || true # the chosen accent, glass and button side, in the files copied above

say "Done. Log out and back in to switch on the glass and the new titlebars."
say "To go back: ./uninstall.sh"
