#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# The part of "Customize Hyaline" that lives in KDE's own settings, so System Settings shows the same values.
# look.sh read                 one "key<TAB>value" line per setting
# look.sh set KEY VALUE...     write and apply at once
# look.sh sync                 rebuild what is made from the current look and accent
# look.sh levels BOOL          true hides Plasma's volume popup, the island shows it then
# look.sh follow               the same for app windows, if the accent comes from the wallpaper
here=$(dirname "$(readlink -f "$0")")
config=${XDG_CONFIG_HOME:-$HOME/.config}

get() { printf '%s\t%s\n' "$1" "$(kreadconfig6 --file "$2" --group "$3" --key "$4" --default "$5")"; }
put() { kwriteconfig6 --file "$1" --group "$2" --key "$3" "$4"; }
kwin() { gdbus call --session --dest org.kde.KWin --object-path "$1" --method "$2" "${@:3}" >/dev/null; }

# dark, light or auto
mode() {
    [ "$(kreadconfig6 --file kdeglobals --group KDE --key AutomaticLookAndFeel)" != true ] || { echo auto; return; }
    case $(kreadconfig6 --file kdeglobals --group General --key ColorScheme) in HyalineLight) echo light ;; *) echo dark ;; esac
}
# Hyaline, HyalineClear or HyalineTinted: the light twins are HyalineLight, HyalineLightClear and HyalineLightTinted
glass() {
    local name
    name=$(kreadconfig6 --file plasmarc --group Theme --key name --default Hyaline)
    echo "${name/HyalineLight/Hyaline}"
}
# KDE applies a whole package when day turns to night, so both packages have to carry what was chosen here.
remember() {
    local light file side
    for light in '' Light; do
        file=$here/../plasma/look-and-feel/org.hyaline.$([ -n "$light" ] && echo light || echo dark)/contents/defaults
        [ -w "$file" ] || continue
        kwriteconfig6 --file "$file" --group plasmarc --group Theme --key name "Hyaline$light${1#Hyaline}"
        for side in Left Right; do
            kwriteconfig6 --file "$file" --group kwinrc --group org.kde.kdecoration2 --key "ButtonsOn$side" \
                "$(kreadconfig6 --file kwinrc --group org.kde.kdecoration2 --key "ButtonsOn$side")"
        done
    done
}

read_all() {
    get accent kdeglobals General AccentColor 79,157,255
    get wallpaper kdeglobals General accentColorFromWallpaper false
    printf 'mode\t%s\n' "$(mode)"
    printf 'look\t%s\n' "$(glass)"
    get blur kwinrc Effect-blurplus BlurStrength 6
    get refraction kwinrc Effect-blurplus RefractionStrength 14
    get saturation kwinrc Effect-blurplus Saturation 1.12
    get left kwinrc org.kde.kdecoration2 ButtonsOnLeft ""
    get right kwinrc org.kde.kdecoration2 ButtonsOnRight IAX
    get radius kwinrc org.hyaline.decoration Radius 18
    get opening kwinrc Effect-hyaline_motion Style spring
    get pointer kcminputrc Mouse cursorSize 24
    get speed kdeglobals KDE AnimationDurationFactor 1
    read_corners
}

# The corners of the screen, spread over KWin itself and two of its effects: overview, windows, desktop, lock or none.
corners="topleft:TopLeft:7 topright:TopRight:1 bottomleft:BottomLeft:5 bottomright:BottomRight:3" # name, KWin's name and number
corner_list() { # by effect. KWin's own default is the overview in the top left corner
    case $1 in
    overview) kreadconfig6 --file kwinrc --group Effect-overview --key BorderActivate --default 7 ;;
    windows) kreadconfig6 --file kwinrc --group Effect-windowview --key BorderActivateAll --default '' ;;
    esac
}
corner_rest() { # the lists that only System Settings fills: "group key numbers"
    [ ! -f "$config/kwinrc" ] || awk -F= '/^\[/ { group = substr($0, 2, length($0) - 2) }
        group " " $1 ~ /^(Effect-overview GridBorderActivate|Effect-windowview BorderActivate(Class)?|TabBox Border(Alternative)?Activate)$/ { print group, $1, $2 }' "$config/kwinrc"
}
read_corners() {
    local overview windows entry name key number rest
    overview=,$(corner_list overview), windows=,$(corner_list windows), rest=$(corner_rest | sed 's/.* \(.*\)/,\1,/')
    for entry in $corners; do
        IFS=: read -r name key number <<<"$entry"
        case $overview in *,"$number",*) printf '%s\toverview\n' "$name"; continue ;; esac
        case $windows in *,"$number",*) printf '%s\twindows\n' "$name"; continue ;; esac
        case $rest in *,"$number",*) printf '%s\tother\n' "$name"; continue ;; esac
        case $(kreadconfig6 --file kwinrc --group ElectricBorders --key "$key" --default None) in
        ShowDesktop) printf '%s\tdesktop\n' "$name" ;;
        LockScreen) printf '%s\tlock\n' "$name" ;;
        None | '') printf '%s\tnone\n' "$name" ;;
        *) printf '%s\tother\n' "$name" ;;
        esac
    done
}
set_corner() {
    local entry name key number effect list group option
    for entry in $corners; do
        IFS=: read -r name key number <<<"$entry"
        [ "$name" = "$1" ] || continue
        for effect in overview windows; do
            list=$(corner_list "$effect" | tr , '\n' | { grep -vx "$number" || true; } | paste -sd,)
            [ "$2" != "$effect" ] || list=${list:+$list,}$number
            case $effect in
            overview) put kwinrc Effect-overview BorderActivate "$list" ;;
            windows) put kwinrc Effect-windowview BorderActivateAll "$list" ;;
            esac
        done
        while read -r group option list; do # one push does one thing
            case ,$list, in *,"$number",*) put kwinrc "$group" "$option" "$(tr , '\n' <<<"$list" | { grep -vx "$number" || true; } | paste -sd,)" ;; esac
        done < <(corner_rest)
        case $2 in desktop) list=ShowDesktop ;; lock) list=LockScreen ;; *) list=None ;; esac
        put kwinrc ElectricBorders "$key" "$list"
    done
}

# Kvantum has no accent or opacity setting, so the installed themes are copied with other numbers:
# Hyaline is the light one, HyalineDark the dark one. Running apps keep their look: Kvantum reads its theme when an app starts.
apps() {
    local from=$here/Kvantum/Hyaline to=$config/Kvantum/Hyaline accent opacity fill=41,113,212 hover=60,135,236 ink=20,104,224 v base tint own alpha
    [ -d "$from" ] && [ -d "$to" ] || return 0
    accent=$(kreadconfig6 --file kdeglobals --group General --key AccentColor --default 79,157,255)
    opacity=$(kreadconfig6 --file kwinrc --group org.hyaline.decoration --key Opacity --default 0.64)
    [[ $accent =~ ^[0-9]+,[0-9]+,[0-9]+$ && $opacity =~ ^0?\.[0-9]+$ ]] || return 1
    if [ "$accent" != 79,157,255 ]; then
        # White text sits on the fill, and the light theme writes with the accent on milk: darken until both read at 4.5:1.
        read -r fill hover ink < <(awk -F, '
            function lin(v) { v /= 255; return v <= .03928 ? v / 12.92 : ((v + .055) / 1.055) ^ 2.4 }
            function dim(ground,    k) { k = 1; while (ground / (.2126 * lin($1 * k) + .7152 * lin($2 * k) + .0722 * lin($3 * k) + .05) < 4.5) k -= .02; return k }
            function rgb(k) { return sprintf("%d,%d,%d", $1 * k, $2 * k, $3 * k) }
            { k = dim(1.05); h = k + .08; if (h > 1) h = 1
              print rgb(k), rgb(h), rgb(dim(.97)) }' <<<"$accent")
    fi
    for v in Hyaline HyalineDark; do
        # base = the window tint, own = the accent as this theme draws it, alpha = its glass (milk needs .10 more than dark glass)
        if [ "$v" = Hyaline ]; then base=244,246,250 own=20,104,224 tint=$ink alpha=$(awk -v a="$opacity" 'BEGIN { a += .10; print (a > .96 ? .96 : a) }')
        else base=22,24,31 own=79,157,255 tint=$accent alpha=$opacity; fi
        sed -e "s/rgb($own)/rgb($tint)/g; s/rgb(60,135,236)/rgb($hover)/g; s/rgb(41,113,212)/rgb($fill)/g" \
            -e "s/fill=\"rgb($base)\" fill-opacity=\"$([ "$v" = Hyaline ] && echo 0.74 || echo 0.64)\"/fill=\"rgb($base)\" fill-opacity=\"$alpha\"/g" "$from/$v.svg" >"$to/$v.svg"
        # shellcheck disable=SC2086
        sed -e "s/^highlight.color=.*/highlight.color=$(printf '#%02x%02x%02x' ${fill//,/ })/" \
            -e "s/^\(window.color=#......\).*/\1$(awk -v a="$alpha" 'BEGIN { printf "%02x", a * 255 + .5 }')/" "$from/$v.kvconfig" >"$to/$v.kvconfig"
    done
}

set_all() {
    local windows='' glass='' motion='' theme='' edges='' scheme
    while [ $# -gt 1 ]; do
        case $1 in
        accent)
            [[ $2 =~ ^#[0-9a-fA-F]{6}$ ]] || { echo "look.sh: not a colour: $2" >&2; shift 2; continue; }
            if [ "${2,,}" = "#4f9dff" ]; then
                # The scheme already has this blue, better matched than KDE would tint it.
                # The tool skips a scheme that is in use, so name another one first.
                scheme=$(kreadconfig6 --file kdeglobals --group General --key ColorScheme --default HyalineDark)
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
                scheme=$(kreadconfig6 --file kdeglobals --group General --key ColorScheme --default HyalineDark)
                put kdeglobals General ColorScheme BreezeDark
                kwriteconfig6 --notify --file kdeglobals --group General --key ColorScheme "$scheme"
            fi
            theme=1
            ;;
        wallpaper) kwriteconfig6 --notify --file kdeglobals --group General --key accentColorFromWallpaper "$2" ;; # Plasma picks the colour
        mode)
            if [ "$2" = auto ]; then
                kwriteconfig6 --notify --file kdeglobals --group KDE --key AutomaticLookAndFeel true
            else
                kwriteconfig6 --notify --file kdeglobals --group KDE --key AutomaticLookAndFeel false
                plasma-apply-lookandfeel -a "org.hyaline.$2" >/dev/null 2>&1
            fi
            theme=1
            ;;
        look)
            remember "$2"
            case $(kreadconfig6 --file kdeglobals --group General --key ColorScheme) in HyalineLight) scheme=HyalineLight${2#Hyaline} ;; *) scheme=$2 ;; esac
            plasma-apply-desktoptheme "$scheme" >/dev/null
            case $2 in HyalineClear) set -- "$@" opacity 0.50 ;; HyalineTinted) set -- "$@" opacity 0.84 ;; *) set -- "$@" opacity 0.64 ;; esac
            ;;
        opacity) put kwinrc org.hyaline.decoration Opacity "$2"; windows=1 theme=1 ;;
        blur)
            put kwinrc Effect-blurplus BlurStrength "$2"
            put kwinrc Effect-blurplus DockBlurStrength $((($2 + 1) / 2))
            put kwinrc Effect-blurplus DecorationBlurStrength $(($2 > 1 ? $2 - 1 : 1))
            glass=1
            ;;
        refraction) put kwinrc Effect-blurplus RefractionStrength "$2"; glass=1 ;;
        saturation) put kwinrc Effect-blurplus Saturation "$2"; glass=1 ;;
        radius)
            put kwinrc org.hyaline.decoration Radius "$2"
            put kwinrc Effect-blurplus TopCornerRadius "$2" # the glass must end where the window ends
            put kwinrc Effect-blurplus BottomCornerRadius "$2"
            windows=1 glass=1
            ;;
        left) kwriteconfig6 --notify --file kwinrc --group org.kde.kdecoration2 --key ButtonsOnLeft "$2"; windows=1 ;; # KDE passes it on to GTK
        right) kwriteconfig6 --notify --file kwinrc --group org.kde.kdecoration2 --key ButtonsOnRight "$2"; windows=1 ;; # KDE passes it on to GTK
        opening) put kwinrc Effect-hyaline_motion Style "$2"; motion=1 ;;
        speed) kwriteconfig6 --notify --file kdeglobals --group KDE --key AnimationDurationFactor "$2" ;;
        topleft | topright | bottomleft | bottomright) set_corner "$1" "$2"; edges=1 ;;
        pointer) # plasma-apply-cursortheme ignores a new size for the theme in use
            put kcminputrc Mouse cursorSize "$2"
            gdbus emit --session --object-path /KGlobalSettings --signal org.kde.KGlobalSettings.notifyChange 5 0
            ;;
        *) echo "look.sh: unknown setting $1" >&2 ;;
        esac
        shift 2
    done
    [ -z "$windows" ] || { remember "$(glass)"; kwin /KWin org.kde.KWin.reconfigure; }
    [ -z "$edges" ] || {
        kwin /KWin org.kde.KWin.reconfigure
        kwin /Effects org.kde.kwin.Effects.reconfigureEffect overview
        kwin /Effects org.kde.kwin.Effects.reconfigureEffect windowview
    }
    [ -z "$glass" ] || kwin /Effects org.kde.kwin.Effects.reconfigureEffect glass
    [ -z "$motion" ] || kwin /Effects org.kde.kwin.Effects.reconfigureEffect hyaline_motion
    [ -z "$theme" ] || apps
}

case $1 in
read) read_all ;;
set) shift; set_all "$@" ;;
sync) remember "$(glass)"; apps ;;
levels)
    [ "$(kreadconfig6 --file kwinrc --group Effect-hyaline_motion --key HideLevels --default false)" = "$2" ] || {
        put kwinrc Effect-hyaline_motion HideLevels "$2"
        kwin /Effects org.kde.kwin.Effects.reconfigureEffect hyaline_motion
    }
    ;;
follow) [ "$(kreadconfig6 --file kdeglobals --group General --key accentColorFromWallpaper)" != true ] || apps ;;
esac
