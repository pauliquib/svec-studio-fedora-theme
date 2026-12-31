#!/bin/sh
# Moves the LibreWolf tabs into the place of the address bar (chrome/userChrome.css).
#
#   ./install.sh                      install into the default LibreWolf profile
#   ./install.sh --profile <folder>   install into another profile
#   ./install.sh --uninstall          remove it (also accepts --profile)
#
# Restart LibreWolf afterwards; the script never does it for you.
set -eu

here=$(cd "$(dirname "$0")" && pwd)
pref=toolkit.legacyUserProfileCustomizations.stylesheets
marker='Search Bar plugin for LibreWolf'
action=install
profile=

while [ $# -gt 0 ]; do
    case $1 in
        --uninstall) action=uninstall ;;
        --profile) shift; profile=${1:?--profile needs a folder} ;;
        -h|--help) sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "Unknown option: $1" >&2; exit 2 ;;
    esac
    shift
done

if [ -z "$profile" ]; then
    for root in "$HOME/.librewolf" "${XDG_CONFIG_HOME:-$HOME/.config}/librewolf/librewolf"; do
        [ -f "$root/profiles.ini" ] || continue
        name=$(sed -n '/^\[Install/,/^$/s/^Default=//p' "$root/profiles.ini" | head -n 1)
        if [ -n "$name" ] && [ -d "$root/$name" ]; then profile=$root/$name; break; fi
    done
fi
if [ -z "$profile" ] || [ ! -d "$profile" ]; then
    echo "LibreWolf profile not found. Open about:profiles and pass its root folder with --profile." >&2
    exit 1
fi

css=$profile/chrome/userChrome.css
if [ "$action" = uninstall ]; then
    if [ -f "$css" ] && grep -q "$marker" "$css"; then rm -- "$css"; echo "Removed $css"; else echo "Not installed in $profile"; fi
    exit 0
fi

if [ -f "$css" ] && ! grep -q "$marker" "$css"; then
    echo "$css already exists. Add the content of $here/chrome/userChrome.css to it by hand." >&2
    exit 1
fi
mkdir -p "$profile/chrome"
cp -- "$here/chrome/userChrome.css" "$css"
grep -qs "$pref" "$profile/user.js" || printf 'user_pref("%s", true);\n' "$pref" >> "$profile/user.js"
echo "Installed into $profile. Restart LibreWolf."
