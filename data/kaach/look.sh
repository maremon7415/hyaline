#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# The part of "Customize Kaach" that lives in KDE's own settings, so System Settings shows the same values.
# look.sh read                 one "key<TAB>value" line per setting
# look.sh set KEY VALUE...     write and apply at once
# look.sh apps                 rebuild the app window theme from the current glass look and accent
here=$(dirname "$(readlink -f "$0")")
config=${XDG_CONFIG_HOME:-$HOME/.config}

get() { printf '%s\t%s\n' "$1" "$(kreadconfig6 --file "$2" --group "$3" --key "$4" --default "$5")"; }
put() { kwriteconfig6 --file "$1" --group "$2" --key "$3" "$4"; }
kwin() { gdbus call --session --dest org.kde.KWin --object-path "$1" --method "$2" "${@:3}" >/dev/null; }

read_all() {
    get accent kdeglobals General AccentColor 79,157,255
    get look plasmarc Theme name Kaach
    get blur kwinrc Effect-blurplus BlurStrength 6
    get refraction kwinrc Effect-blurplus RefractionStrength 14
    get saturation kwinrc Effect-blurplus Saturation 1.12
    get left kwinrc org.kde.kdecoration2 ButtonsOnLeft ""
    get right kwinrc org.kde.kdecoration2 ButtonsOnRight IAX
    get radius kwinrc org.kaach.decoration Radius 18
    get opening kwinrc Effect-kaach_motion Style spring
    get pointer kcminputrc Mouse cursorSize 24
    get speed kdeglobals KDE AnimationDurationFactor 1
}

# Kvantum has no accent or opacity setting, so the installed theme is copied with other numbers.
# Running apps keep their look: Kvantum reads its theme when an app starts.
apps() {
    local from=$here/Kvantum/Kaach to=$config/Kvantum/Kaach accent opacity fill hover
    [ -d "$from" ] && [ -d "$to" ] || return 0
    accent=$(kreadconfig6 --file kdeglobals --group General --key AccentColor --default 79,157,255)
    opacity=$(kreadconfig6 --file kwinrc --group org.kaach.decoration --key Opacity --default 0.64)
    [[ $accent =~ ^[0-9]+,[0-9]+,[0-9]+$ && $opacity =~ ^0?\.[0-9]+$ ]] || return 1
    fill=41,113,212 hover=60,135,236
    if [ "$accent" != 79,157,255 ]; then
        # White text sits on the fill: darken the accent until it reads at 4.5:1.
        read -r fill hover < <(awk -F, '
            function lin(v) { v /= 255; return v <= .03928 ? v / 12.92 : ((v + .055) / 1.055) ^ 2.4 }
            { k = 1; while (1.05 / (.2126 * lin($1 * k) + .7152 * lin($2 * k) + .0722 * lin($3 * k) + .05) < 4.5) k -= .02
              h = k + .08; if (h > 1) h = 1
              printf "%d,%d,%d %d,%d,%d\n", $1 * k, $2 * k, $3 * k, $1 * h, $2 * h, $3 * h }' <<<"$accent")
    fi
    sed -e "s/rgb(79,157,255)/rgb($accent)/g; s/rgb(60,135,236)/rgb($hover)/g; s/rgb(41,113,212)/rgb($fill)/g" \
        -e "s/fill=\"rgb(22,24,31)\" fill-opacity=\"0.64\"/fill=\"rgb(22,24,31)\" fill-opacity=\"$opacity\"/g" "$from/Kaach.svg" >"$to/Kaach.svg"
    # shellcheck disable=SC2086
    sed -e "s/^highlight.color=.*/highlight.color=$(printf '#%02x%02x%02x' ${fill//,/ })/" \
        -e "s/^\(window.color=#......\).*/\1$(awk -v a="$opacity" 'BEGIN { printf "%02x", a * 255 + .5 }')/" "$from/Kaach.kvconfig" >"$to/Kaach.kvconfig"
}

set_all() {
    local windows='' glass='' motion='' theme='' scheme
    while [ $# -gt 1 ]; do
        case $1 in
        accent)
            [[ $2 =~ ^#[0-9a-fA-F]{6}$ ]] || { echo "look.sh: not a colour: $2" >&2; shift 2; continue; }
            if [ "${2,,}" = "#4f9dff" ]; then
                # The scheme already has this blue, better matched than KDE would tint it.
                # The tool skips a scheme that is in use, so name another one first.
                scheme=$(kreadconfig6 --file kdeglobals --group General --key ColorScheme --default KaachDark)
                kwriteconfig6 --file kdeglobals --group General --key AccentColor --delete
                put kdeglobals General ColorScheme BreezeDark
                plasma-apply-colorscheme "$scheme" >/dev/null || put kdeglobals General ColorScheme "$scheme"
            else
                # the tool colours the scheme but does not note the accent down
                put kdeglobals General AccentColor "$((16#${2:1:2})),$((16#${2:3:2})),$((16#${2:5:2}))"
                plasma-apply-colorscheme --accent-color "$2" >/dev/null
                # and it does not tell running apps when only the accent is new
                gdbus emit --session --object-path /KGlobalSettings --signal org.kde.KGlobalSettings.notifyChange 0 0
                # GTK apps are recoloured only when the name of the scheme changes
                scheme=$(kreadconfig6 --file kdeglobals --group General --key ColorScheme --default KaachDark)
                put kdeglobals General ColorScheme BreezeDark
                kwriteconfig6 --notify --file kdeglobals --group General --key ColorScheme "$scheme"
            fi
            theme=1
            ;;
        look)
            plasma-apply-desktoptheme "$2" >/dev/null
            case $2 in KaachClear) set -- "$@" opacity 0.50 ;; KaachTinted) set -- "$@" opacity 0.84 ;; *) set -- "$@" opacity 0.64 ;; esac
            ;;
        opacity) put kwinrc org.kaach.decoration Opacity "$2"; windows=1 theme=1 ;;
        blur)
            put kwinrc Effect-blurplus BlurStrength "$2"
            put kwinrc Effect-blurplus DockBlurStrength $((($2 + 1) / 2))
            put kwinrc Effect-blurplus DecorationBlurStrength $(($2 > 1 ? $2 - 1 : 1))
            glass=1
            ;;
        refraction) put kwinrc Effect-blurplus RefractionStrength "$2"; glass=1 ;;
        saturation) put kwinrc Effect-blurplus Saturation "$2"; glass=1 ;;
        radius)
            put kwinrc org.kaach.decoration Radius "$2"
            put kwinrc Effect-blurplus TopCornerRadius "$2" # the glass must end where the window ends
            put kwinrc Effect-blurplus BottomCornerRadius "$2"
            windows=1 glass=1
            ;;
        left) kwriteconfig6 --notify --file kwinrc --group org.kde.kdecoration2 --key ButtonsOnLeft "$2"; windows=1 ;; # KDE passes it on to GTK
        right) kwriteconfig6 --notify --file kwinrc --group org.kde.kdecoration2 --key ButtonsOnRight "$2"; windows=1 ;; # KDE passes it on to GTK
        opening) put kwinrc Effect-kaach_motion Style "$2"; motion=1 ;;
        speed) kwriteconfig6 --notify --file kdeglobals --group KDE --key AnimationDurationFactor "$2" ;;
        pointer) # plasma-apply-cursortheme ignores a new size for the theme in use
            put kcminputrc Mouse cursorSize "$2"
            gdbus emit --session --object-path /KGlobalSettings --signal org.kde.KGlobalSettings.notifyChange 5 0
            ;;
        *) echo "look.sh: unknown setting $1" >&2 ;;
        esac
        shift 2
    done
    [ -z "$windows" ] || kwin /KWin org.kde.KWin.reconfigure
    [ -z "$glass" ] || kwin /Effects org.kde.kwin.Effects.reconfigureEffect glass
    [ -z "$motion" ] || kwin /Effects org.kde.kwin.Effects.reconfigureEffect kaach_motion
    [ -z "$theme" ] || apps
}

case $1 in
read) read_all ;;
set) shift; set_all "$@" ;;
apps) apps ;;
esac
