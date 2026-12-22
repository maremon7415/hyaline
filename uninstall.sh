#!/usr/bin/env bash
# Removes Hyaline and restores the desktop settings saved by install.sh.
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"

DATA=${XDG_DATA_HOME:-$HOME/.local/share}
CONFIG=${XDG_CONFIG_HOME:-$HOME/.config}
HYALINE=$DATA/hyaline
BACKUP=$HYALINE/backup

[ -s "$BACKUP/.saved" ] || { echo "No Hyaline backup in $BACKUP, nothing to restore." >&2; exit 1; }

echo "This restores your panels, theme and window settings from $(date -r "$BACKUP/.saved" '+%d %b %Y %H:%M')."
echo "Desktop settings you changed after installing Hyaline will be lost."
if [ "${1:-}" != "--yes" ]; then
    read -rp "Continue? [y/N] " answer
    [[ $answer == [yY]* ]] || exit 0
fi

shell_running() {
    [[ $(gdbus call --session --dest org.freedesktop.DBus --object-path / --method org.freedesktop.DBus.NameHasOwner org.kde.plasmashell 2>/dev/null) == *true* ]]
}
# plasmashell writes its layout on exit, so it has to be gone before the files are put back.
# Whatever happens after that, the desktop must come back.
[ -z "${WAYLAND_DISPLAY:-}" ] || # not in a text console
    trap 'shell_running || (setsid kstart plasmashell >/dev/null 2>&1 &)' EXIT
kquitapp6 plasmashell >/dev/null 2>&1 || true
for _ in $(seq 50); do
    shell_running || break
    sleep 0.2
done
! shell_running || { echo "plasmashell did not quit, nothing was changed. Try again." >&2; exit 1; }

# Only what install.sh recorded: a file it never saved must not be mistaken for one that did not exist.
while IFS= read -r f; do
    target=$(readlink -m "$CONFIG/$f") # keeps a dotfiles symlink a symlink; the folder may be gone
    rm -rf "$target.hyaline-restore"
    [ ! -e "$BACKUP/$f" ] || { mkdir -p "$(dirname "$target")"; cp -Rp "$BACKUP/$f" "$target.hyaline-restore"; }
    rm -rf "$target"
    [ ! -e "$target.hyaline-restore" ] || mv "$target.hyaline-restore" "$target"
done <"$BACKUP/.saved"
# Also tells running GTK apps, and undoes ~/.gtkrc-2.0, which is outside ~/.config.
[ -z "${WAYLAND_DISPLAY:-}" ] || [ ! -s "$BACKUP/gtk-theme" ] || gdbus call --session --dest org.kde.kded6 --object-path /modules/gtkconfig --method org.kde.GtkConfig.setGtkTheme "$(cat "$BACKUP/gtk-theme")" >/dev/null 2>&1 || true

if [ -f "$HYALINE/manifest" ]; then
    while IFS= read -r f; do
        rm -f "$DATA/$f"
        (cd "$DATA" && rmdir -p "$(dirname "$f")") 2>/dev/null || true # only empty folders go
    done <"$HYALINE/manifest"
fi
rm -f "$CONFIG/plasma-workspace/env/hyaline.sh"
rm -rf "$CONFIG/Kvantum/Hyaline"
[ ! -L ~/.icons/Hyaline-cursors ] || rm ~/.icons/Hyaline-cursors
rmdir "$CONFIG/Kvantum" 2>/dev/null || true # only when Hyaline made it
rm -rf "$HYALINE" "${XDG_CACHE_HOME:-$HOME/.cache}/hyaline"

gdbus call --session --dest org.kde.KWin --object-path /KWin --method org.kde.KWin.reconfigure >/dev/null 2>&1 || true
echo "Hyaline is removed. Log out and back in to finish."
[ ! -e "$CONFIG/hyalinerc" ] || echo "Your tasks, notes, weather city and Hyaline choices are still in $CONFIG/hyalinerc and $CONFIG/hyaline-notesrc. Delete them if you do not want them."
