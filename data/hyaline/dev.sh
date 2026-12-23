#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Facts for the developer widgets, one tab-separated line each. Nothing leaves this machine, except that "github" asks GitHub.
# dev.sh now [FOLDER...]      repo, port and container lines
# dev.sh commits [FOLDER...]  "day<TAB>YYYY-MM-DD<TAB>COUNT" for your own commits of the last year
# dev.sh github [NAME]        the same lines from a GitHub profile; without a name, of the account "gh" is signed in to
#                             exit code 3: no such account, 4: no answer
mode=$1
shift
export GIT_OPTIONAL_LOCKS=0
quick_git() { timeout 4 git -c core.fsmonitor=false -c core.quotePath=false "$@" 2>/dev/null; }

folders=("${@/#\~/$HOME}")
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
        quick_git -C "$dir" log --all --no-merges --since=1.year --fixed-strings --author="$me" --date=short --format='%H %ad'
    done < <(repos) | sort -u | cut -d' ' -f2 | sort | uniq -c | awk '{ printf "day\t%s\t%s\n", $2, $1 }'
    ;;
github)
    name=${1:-}
    [[ $name =~ ^[A-Za-z0-9-]{0,39}$ ]] || exit 3
    who=viewer
    [ -z "$name" ] || who="user(login: \"$name\")"
    # Signed in, GitHub also counts private work. Without that the public page has the same calendar.
    if command -v gh >/dev/null && timeout 15 gh api graphql -f query="{ $who { contributionsCollection { contributionCalendar { weeks { contributionDays { date contributionCount } } } } } }" \
        --jq '.data[].contributionsCollection.contributionCalendar.weeks[].contributionDays[] | "day\t\(.date)\t\(.contributionCount)"' 2>/dev/null; then
        exit 0
    fi
    if [ -z "$name" ]; then
        gh auth token >/dev/null 2>&1 && exit 4
        exit 3
    fi
    page=$(curl -sS -m 15 -w '\n%{http_code}' "https://github.com/users/$name/contributions" 2>/dev/null) || exit 4
    case ${page##*$'\n'} in 200) ;; 404) exit 3 ;; *) exit 4 ;; esac
    awk 'match($0, /data-date="[^"]+" id="[^"]+"/) { split(substr($0, RSTART, RLENGTH), p, "\""); date[p[4]] = p[2] }
        match($0, /<tool-tip[^>]* for="[^"]+"[^>]*>[0-9,]+ contribution/) { split(substr($0, RSTART, RLENGTH), p, / for="/); split(p[2], q, "\"")
            text = substr($0, RSTART, RLENGTH); sub(/.*>/, "", text); gsub(/,/, "", text); count[q[1]] = text + 0 }
        END { for (id in date) printf "day\t%s\t%d\n", date[id], count[id] }' <<<"$page" | sort | grep . || exit 4
    ;;
esac
exit 0
