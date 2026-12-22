#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Local facts for the developer widgets, one tab-separated line each. Nothing leaves this machine.
# dev.sh now [FOLDER...]      repo, port and container lines
# dev.sh commits [FOLDER...]  "day<TAB>YYYY-MM-DD<TAB>COUNT" for your own commits of the last 26 weeks
mode=$1
shift
export GIT_OPTIONAL_LOCKS=0
quick_git() { timeout 4 git -c core.fsmonitor=false -c core.quotePath=false "$@" 2>/dev/null; }

folders=("$@")
if [ $# -eq 0 ]; then
    folders=(~/projects ~/Projects ~/code ~/Code ~/dev ~/src ~/repos ~/git ~/work)
fi
repos() { # newest activity first
    find -H "${folders[@]}" -maxdepth 4 \( -name node_modules -o -name .cache \) -prune -o -name .git -prune -printf '%h\n' 2>/dev/null | sort -u |
        while IFS= read -r dir; do
            at=$(stat -c %Y "$dir/.git/logs/HEAD" "$dir/.git/index" 2>/dev/null | sort -rn | head -n 1)
            [ -z "$at" ] || printf '%s\t%s\n' "$at" "$dir"
        done | sort -rn
}

case $mode in
now)
    while IFS=$'\t' read -r at dir; do
        state=$(quick_git -C "$dir" status --porcelain=v2 --branch) || continue
        branch=$(sed -n 's/^# branch.head //p' <<<"$state")
        ahead=$(sed -n 's/^# branch.ab +\([0-9]*\) .*/\1/p' <<<"$state")
        changed=$(grep -c '^[^#]' <<<"$state")
        printf 'repo\t%s\t%s\t%s\t%s\t%s\n' "$dir" "$branch" "$changed" "${ahead:-0}" "$at"
    done < <(repos | head -n 5)
    # Only servers this user started on a port they chose: apps like browsers and editors listen on random high ones.
    ss -ltnpH 2>/dev/null | sed -nE 's/^[^ ]+ +[0-9]+ +[0-9]+ +[^ ]*:([0-9]+) .*\(\("([^"]+)",pid=([0-9]+).*/\1\t\2\t\3/p' | sort -un -k1,1 |
        while IFS=$'\t' read -r port name pid; do
            [ "$port" -lt 32768 ] && [ "$name" != kdeconnectd ] || continue
            cwd=$(readlink "/proc/$pid/cwd")
            case $cwd in / | "$HOME" | "") cwd= ;; esac
            printf 'port\t%s\t%s\t%s\n' "$port" "$name" "${cwd##*/}"
        done
    # Asking a stopped Docker would start it.
    if pgrep -x dockerd >/dev/null; then
        timeout 3 docker ps --format 'box\t{{.Names}}\t{{.Status}}' 2>/dev/null
    fi
    ;;
commits)
    me=$(quick_git config --global user.email) || exit 0
    while IFS=$'\t' read -r _ dir; do
        quick_git -C "$dir" log --all --no-merges --since=26.weeks --fixed-strings --author="$me" --date=short --format='%H %ad'
    done < <(repos) | sort -u | cut -d' ' -f2 | sort | uniq -c | awk '{ printf "day\t%s\t%s\n", $2, $1 }'
    ;;
esac
exit 0
