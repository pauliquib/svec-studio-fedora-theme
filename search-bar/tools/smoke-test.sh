#!/bin/sh
# Loads the widget headless (offscreen, private D-Bus session, temporary XDG
# directories) for a few seconds and fails when Plasma/QML report any problem
# with it. The running desktop and the user's configuration are not touched.
#
#   tools/smoke-test.sh [seconds]
#
# Exit code: 0 ok, 1 problems found, 2 setup error, 77 required tool missing.
set -u

cd "$(dirname "$0")/.." || exit 2
secs=${1:-12}
id=org.psvec.searchbar

for tool in kpackagetool6 plasmawindowed dbus-run-session timeout; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        echo "SKIP: $tool is not installed" >&2
        exit 77
    fi
done

tmp=$(mktemp -d "${TMPDIR:-/tmp}/searchbar-smoke.XXXXXX") || exit 2
trap 'rm -rf "$tmp"' EXIT INT TERM
mkdir -p "$tmp/data" "$tmp/config" "$tmp/cache" "$tmp/runtime"
chmod 700 "$tmp/runtime"

export XDG_DATA_HOME="$tmp/data" XDG_CONFIG_HOME="$tmp/config" \
       XDG_CACHE_HOME="$tmp/cache" XDG_RUNTIME_DIR="$tmp/runtime"
unset DBUS_SESSION_BUS_ADDRESS WAYLAND_DISPLAY DISPLAY

if ! kpackagetool6 -t Plasma/Applet -i package >"$tmp/install.log" 2>&1; then
    cat "$tmp/install.log"
    echo "FAIL: kpackagetool6 could not install the package" >&2
    exit 1
fi

# Without a terminal Qt logs to the journal; force stderr so errors are seen here.
QT_FORCE_STDERR_LOGGING=1 QT_QPA_PLATFORM=offscreen \
    timeout -s INT "$secs" nice -n 10 dbus-run-session -- plasmawindowed "$id" >"$tmp/run.log" 2>&1

# Everything that mentions the package, plus generic QML failures.
grep -E "plasmoids/$id|error when loading applet|QQmlComponent|ReferenceError|TypeError|is not defined|Cannot assign|Binding loop|Unable to assign|Could not set initial property|trying to show an empty dialog" \
    "$tmp/run.log" | grep -v -E "propagateSizeHints|overrides a member of the base object" | sort | uniq -c >"$tmp/problems.log"

if [ -s "$tmp/problems.log" ]; then
    cat "$tmp/problems.log"
    echo "FAIL: the widget reported problems while loading" >&2
    exit 1
fi
echo "OK: $id loaded headless for ${secs}s without QML errors or warnings"
