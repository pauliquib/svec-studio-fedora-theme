import QtQuick
import org.kde.plasma.plasma5support as P5Support

// Lists the installed KRunner plugins (shared libraries and D-Bus runners).
// `runners` is an array of { id, name } sorted by name, filled asynchronously;
// `loaded` turns true once the list has been read (even when it is empty).
Item {
    id: root

    visible: false

    property var runners: []
    property bool loaded: false

    readonly property var knownNames: ({
        "calculator": i18n("Kalkulačka"),
        "helprunner": i18n("Nápověda"),
        "krunner_appstream": i18n("Software Center (AppStream)"),
        "krunner_bookmarksrunner": i18n("Záložky"),
        "krunner_charrunner": i18n("Speciální znaky"),
        "krunner_colors": i18n("Barvy"),
        "krunner_dictionary": i18n("Slovník"),
        "krunner_katesessions": i18n("Sezení Kate"),
        "krunner_keys": i18n("Klávesové zkratky"),
        "krunner_kill": i18n("Ukončení aplikací"),
        "krunner_konsoleprofiles": i18n("Profily Konsole"),
        "krunner_kwin": "KWin",
        "krunner_pimcontacts": i18n("Kontakty"),
        "krunner_placesrunner": i18n("Místa"),
        "krunner_plasma-desktop": i18n("Plasma"),
        "krunner_powerdevil": i18n("Správa napájení"),
        "krunner_recentdocuments": i18n("Nedávné dokumenty"),
        "krunner_services": i18n("Aplikace"),
        "krunner_sessions": i18n("Sezení a uživatelé"),
        "krunner_shell": i18n("Příkazový řádek"),
        "krunner_spellcheck": i18n("Kontrola pravopisu"),
        "krunner_systemsettings": i18n("Nastavení systému"),
        "krunner_webshortcuts": i18n("Webové zkratky"),
        "locations": i18n("Umístění (cesty a URL)"),
        "org.kde.datetime": i18n("Datum a čas"),
        "unitconverter": i18n("Převod jednotek"),
        "windows": i18n("Okna"),
        "baloosearch": i18n("Hledání souborů (Baloo)"),
        "browserhistory": i18n("Historie prohlížeče"),
        "browsertabs": i18n("Karty prohlížeče"),
        "org.kde.activities2": i18n("Aktivity")
    })

    function nameFor(id, fallback) {
        return knownNames[id] || fallback || id
    }

    // Plugin ids of the shared-library runners ("<id>|") from every Qt plugin
    // directory, then D-Bus runners ("<id>|<name>") from all XDG data dirs
    // (user dir first, so it wins). The id of a D-Bus runner is
    // X-KDE-PluginInfo-Name, or the file name like KPluginMetaData does.
    readonly property string command: [
        'pds=$(qtpaths6 --plugin-dir 2>/dev/null || qtpaths-qt6 --plugin-dir 2>/dev/null)',
        'lang=${LANGUAGE:-${LC_ALL:-${LC_MESSAGES:-${LANG:-}}}}; lang=${lang%%[:_.@]*}',
        'IFS=:',
        'for pd in $pds ${QT_PLUGIN_PATH:-} /usr/lib64/qt6/plugins /usr/lib/qt6/plugins /usr/lib/x86_64-linux-gnu/qt6/plugins; do',
        '  for f in "$pd"/kf6/krunner/*.so; do [ -e "$f" ] && b=${f##*/} && echo "${b%.so}|"; done',
        'done',
        'for d in "${XDG_DATA_HOME:-$HOME/.local/share}" ${XDG_DATA_DIRS:-/usr/local/share:/usr/share}; do',
        '  for f in "$d"/krunner/dbusplugins/*.desktop; do',
        '    [ -e "$f" ] || continue',
        '    id=$(sed -n "s/^X-KDE-PluginInfo-Name=//p" "$f" | head -n 1)',
        '    n=""; [ -n "$lang" ] && n=$(sed -n "s/^Name\\[$lang\\]=//p" "$f" | head -n 1)',
        '    [ -n "$n" ] || n=$(sed -n "s/^Name=//p" "$f" | head -n 1)',
        '    b=${f##*/}; echo "${id:-${b%.desktop}}|$n"',
        '  done',
        'done'
    ].join("\n")

    P5Support.DataSource {
        engine: "executable"
        onNewData: (sourceName, data) => {
            const seen = {}
            const list = []
            for (const line of String(data.stdout || "").split("\n")) {
                const sep = line.indexOf("|")
                const id = sep < 0 ? line.trim() : line.slice(0, sep).trim()
                if (!id || seen[id]) continue
                seen[id] = true
                list.push({ id: id, name: root.nameFor(id, sep < 0 ? "" : line.slice(sep + 1).trim()) })
            }
            list.sort((a, b) => a.name.localeCompare(b.name))
            root.runners = list
            root.loaded = true
            disconnectSource(sourceName)
        }
        Component.onCompleted: connectSource(root.command)
    }
}
