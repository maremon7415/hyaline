#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# app.sh ENTRY   starts the app behind a notification. Helpers such as Discover's notifier name their app in X-KDE-AliasFor.
# Fails for a background service, which has nothing to show.
IFS=: read -ra dirs <<<"${XDG_DATA_HOME:-$HOME/.local/share}:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"
for dir in "${dirs[@]}"; do
    file=$dir/applications/$1.desktop
    [ -f "$file" ] || continue
    app=$(sed -n 's/^X-KDE-AliasFor=//p' "$file" | head -n 1)
    [ -n "$app" ] || ! grep -q '^NoDisplay=true' "$file" || exit 1
    kstart --application "${app:-$1}"
    exit
done
exit 1
