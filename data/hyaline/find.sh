#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# find.sh WORDS   up to 8 files and folders in the home folder with these words in their name, "icon<TAB>path" per line.
# shortcut: walks the folders each time (0.1 s for 100,000 files), ask Baloo's index instead if that gets slow for people.
words=$(sed 's/[][*?\\]/\\&/g; s/[[:space:]]\+/*/g' <<<"$1")
# gio looks up all icons in one go. C.UTF-8 keeps its field names in English and the file names as they are.
timeout 3 find "$HOME" -mindepth 1 -maxdepth 6 \( -name '.*' -o -name node_modules -o -name __pycache__ -o -name $'*\n*' \) -prune \
    -o -iname "*$words*" -printf '%d\t%p\0' 2>/dev/null |
    sort -zn | head -zn 8 | cut -zf 2- | LC_ALL=C.UTF-8 xargs -0r gio info -a standard::icon 2>/dev/null | awk '
        function out() { if (path != "") print (icon == "" ? "unknown" : icon) "\t" path; path = icon = "" }
        /^uri: / { out() }
        /^local path: / { path = substr($0, 13) }
        /^ *standard::icon: / { icon = $2; sub(/,.*/, "", icon) }
        END { out() }'
