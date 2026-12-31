#!/bin/sh
# Installs, upgrades or removes the "Search Bar" Plasma 6 widget for the current user.
#
#   ./install.sh                 install, or upgrade when already installed
#   ./install.sh --uninstall     remove the widget
#   ./install.sh --clear-cache   also delete plasmashell's compiled QML cache
#   ./install.sh --help
#
# The widget is installed into ${XDG_DATA_HOME:-~/.local/share}/plasma/plasmoids/.
# plasmashell is never restarted automatically; the script prints how to do it.
set -eu

id=org.psvec.searchbar
type=Plasma/Applet
here=$(cd "$(dirname "$0")" && pwd)
package="$here/package"
data_home=${XDG_DATA_HOME:-$HOME/.local/share}
cache_home=${XDG_CACHE_HOME:-$HOME/.cache}
target="$data_home/plasma/plasmoids/$id"
qmlcache="$cache_home/plasmashell/qmlcache"

usage() {
    sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'
}

action=install
clear_cache=0
for arg in "$@"; do
    case $arg in
        -u|--uninstall|--remove) action=uninstall ;;
        --clear-cache) clear_cache=1 ;;
        -h|--help) usage; exit 0 ;;
        *) echo "Unknown option: $arg" >&2; usage >&2; exit 2 ;;
    esac
done

if ! command -v kpackagetool6 >/dev/null 2>&1; then
    echo "Error: kpackagetool6 not found. It is part of KDE Frameworks 6 (Fedora: sudo dnf install kf6-kpackage)." >&2
    exit 1
fi

# Version from a metadata.json file ("" when unknown)
version_of() {
    [ -f "$1" ] || return 0
    sed -n 's/^[[:space:]]*"Version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$1" | head -n 1
}

reload_hint() {
    echo
    echo "To load the new version, restart the Plasma shell:"
    echo "    systemctl --user restart plasma-plasmashell.service"
    if [ "$clear_cache" = 0 ] && [ -d "$qmlcache" ]; then
        echo "If an old version still shows up after the restart, clear the QML cache first:"
        echo "    $0 --clear-cache"
    fi
}

clear_qml_cache() {
    [ "$clear_cache" = 1 ] || return 0
    if [ -d "$qmlcache" ]; then
        # Only plasmashell's compiled QML cache; it is rebuilt on the next start.
        rm -rf -- "$qmlcache"
        echo "Cleared QML cache: $qmlcache"
    fi
}

if [ "$action" = uninstall ]; then
    if [ ! -e "$target" ]; then
        echo "Search Bar is not installed in $data_home/plasma/plasmoids."
        exit 0
    fi
    kpackagetool6 --type "$type" --remove "$id"
    clear_qml_cache
    echo "Removed. Remove the widget from your panels too (Edit Mode), then restart the shell:"
    echo "    systemctl --user restart plasma-plasmashell.service"
    exit 0
fi

if [ ! -f "$package/metadata.json" ]; then
    echo "Error: $package/metadata.json not found." >&2
    exit 1
fi
new=$(version_of "$package/metadata.json")

if [ -f "$target/metadata.json" ]; then
    old=$(version_of "$target/metadata.json")
    echo "Upgrading Search Bar ${old:-?} -> ${new:-?} ..."
    kpackagetool6 --type "$type" --upgrade "$package"
    clear_qml_cache
    echo "Upgraded."
else
    if [ -e "$target" ]; then
        # Left-over directory without metadata (e.g. an interrupted install)
        echo "Error: $target exists but is not a valid package; remove it and run again." >&2
        exit 1
    fi
    echo "Installing Search Bar ${new:-} ..."
    kpackagetool6 --type "$type" --install "$package"
    clear_qml_cache
    echo "Installed. Add it to a panel: right-click the panel -> Enter Edit Mode -> Add Widgets... -> \"Search Bar\"."
fi
reload_hint
