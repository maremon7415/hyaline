#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# find.sh WORDS   up to 8 files and folders in the home folder with these words in their name, "icon<TAB>path" per line.
# shortcut: walks the folders each time (0.2 s for 100,000 files), ask Baloo's index instead if that gets slow for people.
words=$(sed 's/[][*?\\]/\\&/g; s/[[:space:]]\+/*/g' <<<"$1")
timeout 3 find "$HOME" -mindepth 1 -maxdepth 6 \( -name '.*' -o -name node_modules -o -name __pycache__ -o -name $'*\n*' \) -prune \
    -o -iname "*$words*" -printf '%d\t%p\0' 2>/dev/null |
    sort -zn | head -zn 8 | while IFS=$'\t' read -rd '' _ path; do
    icon=$(gio info -a standard::icon "$path" 2>/dev/null | sed -n 's/^ *standard::icon: \([^,]*\).*/\1/p')
    printf '%s\t%s\n' "${icon:-unknown}" "$path"
done
