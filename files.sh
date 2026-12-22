# shellcheck shell=bash disable=SC2034
# Config files Hyaline changes, relative to ~/.config. Shared by install.sh and uninstall.sh.
CONFIG_FILES=(
    kdeglobals kwinrc plasmarc plasmashellrc ksplashrc kcminputrc kdedefaults Kvantum/kvantum.kvconfig konsolerc
    plasma-org.kde.plasma.desktop-appletsrc
    # one by one: gtk-3.0 also holds the bookmarks of file dialogs
    gtk-3.0/settings.ini gtk-3.0/gtk.css gtk-3.0/colors.css gtk-3.0/window_decorations.css
    gtk-4.0/settings.ini gtk-4.0/gtk.css gtk-4.0/colors.css gtk-4.0/window_decorations.css
    gtkrc gtkrc-2.0 xsettingsd
)
