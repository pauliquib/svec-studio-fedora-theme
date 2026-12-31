import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami
import org.kde.taskmanager as TaskManager

import "../code/terminals.js" as Terminals
import "../code/util.js" as Util
import "../code/instances.js" as Instances
import "providers"

PlasmoidItem {
    id: root

    readonly property var cfg: Plasmoid.configuration

    property string query: ""
    property Item field
    property Item pane
    // True while the user works with the field; the results window follows it
    property bool active: false

    // ---- active browser window ---------------------------------------------

    // True while a browser window is active on the screen of this panel: the field then
    // acts as its address bar. Search Bars on other screens stay unchanged.
    property bool browserWindowActive: false
    readonly property bool browserContext: browserWindowActive && cfg.browserModeEnabled && cfg.webEnabled

    TaskManager.TasksModel {
        id: tasksModel
        groupMode: TaskManager.TasksModel.GroupDisabled
        onActiveTaskChanged: root.updateActiveWindow()
        onDataChanged: root.updateActiveWindow()
        Component.onCompleted: root.updateActiveWindow()
    }

    function updateActiveWindow() {
        const index = tasksModel.activeTask
        if (!index || !index.valid) {
            // Focusing this field deactivates the browser; keep the context meanwhile
            noWindowTimer.start()
            return
        }
        noWindowTimer.stop()
        const id = String(tasksModel.data(index, TaskManager.AbstractTasksModel.AppId) || "")
            .replace(/\.desktop$/, "").toLowerCase()
        const isBrowser = Array.prototype.some.call(cfg.browserAppIds || [], a => String(a).toLowerCase() === id)
        browserWindowActive = isBrowser
            && sameScreen(tasksModel.data(index, TaskManager.AbstractTasksModel.ScreenGeometry), panelScreen)
    }

    // Logged once per start, to diagnose a wrong screen
    property bool contextLogged: false
    onBrowserContextChanged: {
        if (browserContext && !contextLogged) {
            contextLogged = true
            console.info("searchbar: widget", Plasmoid.id, "follows the browser on screen", panelScreen)
        }
    }

    readonly property rect panelScreen: Plasmoid.containment ? Plasmoid.containment.screenGeometry : Qt.rect(0, 0, 0, 0)
    onPanelScreenChanged: updateActiveWindow()

    // An unknown screen counts as a match, so that the feature still works there
    function sameScreen(a, b) {
        if (!a || !b || a.width <= 0 || b.width <= 0) return true
        return a.x === b.x && a.y === b.y
    }

    Timer {
        id: noWindowTimer
        interval: 600
        onTriggered: if (!root.active) root.browserWindowActive = false
    }
    onActiveChanged: if (!active) updateActiveWindow()

    // ---- modes -------------------------------------------------------------

    readonly property var runnerModes: {
        if (!cfg.runnerModesEnabled) return []
        const list = []
        for (const line of cfg.runnerModes) {
            const parts = String(line).split("|")
            if (parts.length >= 2 && parts[0].length > 0 && parts[1].length > 0) {
                list.push({ prefix: parts[0], runner: parts[1], name: parts[2] || parts[1] })
            }
        }
        return list
    }

    // Enabled prefix modes, also exposed to HelpProvider as `core.modes`
    readonly property var modes: {
        const list = []
        const add = (enabled, prefix, kind, name, description, icon) => {
            if (enabled && prefix.length > 0) {
                list.push({ prefix: prefix, kind: kind, name: name, description: description, icon: icon })
            }
        }
        add(cfg.terminalEnabled, cfg.terminalPrefix, "terminal", i18n("Terminál"),
            i18n("Spustí příkaz v terminálu"), "utilities-terminal")
        add(cfg.filesEnabled, cfg.filesPrefix, "files", i18n("Soubory"),
            i18n("Hledá soubory podle názvu"), "folder-open")
        add(cfg.systemEnabled, cfg.systemPrefix, "system", i18n("Systém"),
            i18n("Zamknutí, uspání, restart, vypnutí…"), "system-shutdown")
        add(cfg.webEnabled, cfg.webPrefix, "web", i18n("Web"),
            i18n("Hledá na internetu"), "internet-web-browser")
        add(cfg.helpEnabled, cfg.helpPrefix, "help", i18n("Nápověda"),
            i18n("Přehled prefixů a zkratek"), "help-contents")
        for (const m of runnerModes) {
            list.push({ prefix: m.prefix, kind: "runner", runner: m.runner, name: m.name,
                        description: i18n("Hledá jen pomocí runneru „%1“", m.runner), icon: "search" })
        }
        return list
    }

    // The mode matching the query; the longest matching prefix wins
    readonly property var mode: {
        let best = null
        for (const m of modes) {
            if (query.startsWith(m.prefix) && (!best || m.prefix.length > best.prefix.length)) {
                best = m
            }
        }
        if (best) return best
        if (browserContext) return { kind: "web", prefix: "", browser: true }
        if (query.length === 0) return { kind: "history", prefix: "" }
        return { kind: "default", prefix: "" }
    }
    readonly property string modeQuery: query.slice(mode.prefix.length).trim()

    // KRunner queries from the recent items (newest first); parsed once per history change,
    // not on every key press.
    readonly property var recentQueries: {
        const list = []
        for (const raw of cfg.history || []) {
            try {
                const e = JSON.parse(raw)
                if (e && e.kind === "query" && typeof e.key === "string") {
                    list.push(e.key)
                }
            } catch (err) {
                // skip invalid entries
            }
        }
        return list
    }

    // Inline "ghost text" suggestion (kitty/fish-style command prediction),
    // shown after the typed text and accepted with End/Right at the end of the field.
    readonly property string ghostSuggestion: {
        if (!active || query.length === 0 || !cfg.ghostTextEnabled) {
            return ""
        }
        if (mode.kind === "terminal") {
            if (!cfg.terminalHistoryEnabled) {
                return ""
            }
            const cmd = query.slice(mode.prefix.length).replace(/^\s+/, "")
            return cmd.length > 0 ? Util.prefixSuggestion(cfg.terminalHistory || [], cmd) : ""
        }
        if (mode.kind === "default" && cfg.historyEnabled) {
            return Util.prefixSuggestion(recentQueries, query)
        }
        return ""
    }

    // Accepts `ghostSuggestion` into the query; only when the cursor is at the end.
    function acceptGhostSuggestion() {
        if (ghostSuggestion.length === 0 || !field
                || field.cursorPosition !== field.text.length || field.selectedText.length > 0) {
            return false
        }
        setQuery(query + ghostSuggestion)
        return true
    }

    readonly property var currentProvider: {
        switch (mode.kind) {
        case "terminal": return terminalProvider
        case "files": return filesProvider
        case "system": return systemProvider
        case "web": return webProvider
        case "help": return helpProvider
        case "history": return historyProvider
        case "default": return aliasesProvider
        }
        return null
    }
    readonly property var providerItems: currentProvider && currentProvider.active ? currentProvider.items : []
    readonly property bool historyMode: mode.kind === "history" && cfg.historyEnabled && cfg.historyShowOnFocus

    // ---- providers ---------------------------------------------------------

    TerminalProvider {
        id: terminalProvider
        core: root
        active: root.active && root.mode.kind === "terminal"
        // Not trimmed at the end: a trailing space starts the next word for suggestions
        query: active ? root.query.slice(root.mode.prefix.length).replace(/^\s+/, "") : ""
    }
    FilesProvider {
        id: filesProvider
        core: root
        active: root.active && root.mode.kind === "files"
        query: active ? root.modeQuery : ""
    }
    SystemProvider {
        id: systemProvider
        core: root
        active: root.active && root.mode.kind === "system"
        query: active ? root.modeQuery : ""
    }
    WebProvider {
        id: webProvider
        core: root
        active: root.active && root.mode.kind === "web"
        query: active ? root.modeQuery : ""
    }
    HelpProvider {
        id: helpProvider
        core: root
        active: root.active && root.mode.kind === "help"
        query: active ? root.modeQuery : ""
    }
    HistoryProvider {
        id: historyProvider
        core: root
        active: root.active && root.historyMode
        query: ""
    }
    AliasesProvider {
        id: aliasesProvider
        core: root
        active: root.active && root.mode.kind === "default" && root.cfg.aliasesEnabled
        query: active ? root.query : ""
    }

    // ---- representation ----------------------------------------------------

    // The field is shown directly in the panel. The standard applet popup is not
    // used because it grabs keyboard focus, which would force a second text field
    // into it; results are shown in a non-focusable window of our own instead.
    preferredRepresentation: fullRepresentation
    fullRepresentation: barComp
    activationTogglesExpanded: false

    Component.onCompleted: {
        console.info("searchbar: widget", Plasmoid.id, "instances:", Instances.add(root), "screen:", panelScreen)
        syncGlobalShortcut()
    }
    Component.onDestruction: Instances.remove(root)

    // The default shortcut is assigned only once (first start of this widget instance),
    // so a shortcut changed or removed by the user in the settings is kept. With a Search
    // Bar on several panels only one instance may have a given key (see Util.shortcutPlan):
    // a duplicate makes two panels fight for keyboard focus and one of them gets stuck.
    function syncGlobalShortcut() {
        const dir = '"${XDG_CONFIG_HOME:-$HOME/.config}"'
        const sep = "#--searchbar-shortcuts--"
        exec("grep -E '^\\[|^plugin=|^shortcutInitialized=' " + dir + "/plasma-org.kde.plasma.desktop-appletsrc 2>/dev/null; "
             + "echo '" + sep + "'; "
             + "grep -E '^\\[|^activate widget ' " + dir + "/kglobalshortcutsrc 2>/dev/null", stdout => {
            const at = stdout.indexOf(sep)
            const appletsrc = at >= 0 ? stdout.slice(0, at) : ""
            const shortcuts = Util.widgetShortcuts(at >= 0 ? stdout.slice(at + sep.length) : "")
            if (shortcutInfo.nativeText.length === 0) {
                delete shortcuts[Plasmoid.id]
            }
            const plan = Util.shortcutPlan(Util.searchBarInstances(appletsrc, "org.psvec.searchbar"),
                                           shortcuts, Plasmoid.id, cfg.shortcutInitialized, "Ctrl+K")
            if (plan === "assign") {
                Plasmoid.globalShortcut = "Ctrl+K"
            } else if (plan === "clear") {
                console.info("searchbar: global shortcut of widget", Plasmoid.id,
                             "removed, another Search Bar already uses it")
                Plasmoid.globalShortcut = ""
            }
            cfg.shortcutInitialized = true
        })
    }
    Plasmoid.onActivated: Instances.shortcutTarget(root).handleShortcut()

    function handleShortcut() {
        // Pressing the shortcut again while typing selects the text (VS Code-like)
        if (active && field && field.typing) {
            field.selectAll()
        } else {
            requestInput()
        }
    }

    // Only used to turn the configured global shortcut into readable text for the
    // hint in the field; never triggers (enabled: false).
    Shortcut {
        id: shortcutInfo
        enabled: false
        sequence: Plasmoid.globalShortcut
    }
    readonly property string shortcutText: shortcutInfo.nativeText

    // ---- core API (see docs/ARCHITECTURE.md) -------------------------------

    // Panels do not accept keyboard focus by default. Raising the applet status
    // to AcceptingInputStatus makes the panel window focusable until it is lowered again.
    function requestInput() {
        Plasmoid.status = PlasmaCore.Types.AcceptingInputStatus
        active = true
        if (field) {
            field.forceActiveFocus()
            if (!field.Window.active) {
                activationWatchdog.attempts = 0
                activationWatchdog.restart()
            }
        }
    }

    // The compositor may refuse or delay activating the panel window (e.g. on another
    // screen, or when a second panel asks for focus at the same moment). The field would
    // then look focused while keys go elsewhere, and nothing would ever close it, because
    // closing follows the window *losing* activation. So ask again, then give up cleanly.
    Timer {
        id: activationWatchdog
        interval: 300
        property int attempts: 0
        onTriggered: {
            if (!root.active || !root.field || root.field.Window.active) {
                return
            }
            if (attempts++ < 2) {
                const win = root.field.Window.window
                if (win) win.requestActivate()
                restart()
            } else {
                console.info("searchbar: panel window was not activated, input released")
                root.reset()
            }
        }
    }

    function releaseInput() {
        if (Plasmoid.status === PlasmaCore.Types.AcceptingInputStatus) {
            Plasmoid.status = PlasmaCore.Types.ActiveStatus
        }
    }

    function reset() {
        activationWatchdog.stop()
        query = ""
        active = false
        if (field) field.focus = false
        releaseInput()
    }

    function setQuery(text) {
        query = text
        active = true
        if (field) field.cursorPosition = text.length
    }

    // Sets the query and runs the first KRunner result as soon as it arrives
    function runQuery(text) {
        setQuery(text)
        if (pane) {
            pane.queueRun()
        }
    }

    property int execSeq: 0
    // source name -> callback (or null); a source missing here was cancelled
    property var execCallbacks: ({})

    // Runs a /bin/sh command line asynchronously and returns a handle for cancel().
    // Use only for short-lived commands whose output is needed; programs that keep
    // running (applications, terminals) must be started with launch().
    function exec(cmd, callback) {
        // A unique trailing comment keeps identical commands from sharing one source
        const source = cmd + "\n# searchbar " + (++execSeq)
        execCallbacks[source] = callback || null
        executable.connectSource(source)
        return source
    }

    // Forgets a pending exec(): its callback will not be called. The process itself is
    // left to finish (bounded by its own `timeout`): killing it would make plasma5support
    // wait for it synchronously, which can freeze plasmashell on slow I/O.
    function cancel(handle) {
        if (handle && Object.prototype.hasOwnProperty.call(execCallbacks, handle)) {
            delete execCallbacks[handle]
        }
    }

    // Starts a command line detached from plasmashell, in its own systemd scope when
    // possible, so it survives a restart of plasmashell and is not killed with it.
    function launch(cmd) {
        exec(Util.detachedCommand(cmd))
    }

    function runInTerminal(command, options) {
        options = options || {}
        if (options.background && command.length > 0) {
            exec(Terminals.buildBackground(command, options), (stdout, stderr, code) => {
                const output = (stdout + stderr).trim()
                notify(code === 0 ? command : i18n("%1 (chyba %2)", command, code),
                       output.length > 0 ? output : i18n("Příkaz skončil bez výstupu."),
                       code === 0 ? "utilities-terminal" : "dialog-error")
            })
            return
        }
        const cmd = Terminals.buildCommand(cfg.terminalApp, cfg.terminalCustom, command, {
            keepOpen: options.keepOpen !== undefined ? options.keepOpen : cfg.terminalKeepOpen,
            workdir: options.workdir !== undefined ? options.workdir : cfg.terminalWorkdir,
            sudo: !!options.sudo
        })
        if (cmd) {
            launch(cmd)
        } else {
            notify(i18n("Terminál není nastaven"),
                   i18n("Vyberte terminál v nastavení widgetu (stránka Terminál)."), "dialog-warning")
        }
    }

    function openUrl(url) {
        url = String(url).trim()
        if (url.length === 0) {
            return
        }
        if (url === "~" || url.startsWith("~/")) {
            launch("exec xdg-open " + Util.expandHome(url))
            return
        }
        if (url.startsWith("/")) {
            url = Util.fileUrl(url)
        }
        Qt.openUrlExternally(url)
    }

    function copyToClipboard(text) {
        clipboardHelper.text = text
        clipboardHelper.selectAll()
        clipboardHelper.copy()
        clipboardHelper.text = ""
        // The panel may lose focus before the copy is served on Wayland, so also use
        // wl-copy/xclip. Their output is discarded: they keep running in the background to
        // serve the clipboard and would otherwise keep the exec source open forever.
        exec("printf '%s' " + Util.shellQuote(text)
             + " | { wl-copy 2>/dev/null || xclip -selection clipboard 2>/dev/null || xsel -bi 2>/dev/null; }"
             + " >/dev/null 2>&1")
    }

    function notify(title, text, icon) {
        exec("notify-send -a " + Util.shellQuote(i18n("Vyhledávací pole"))
             + " -i " + Util.shellQuote(icon || "system-search")
             + " -- " + Util.shellQuote(title) + " " + Util.shellQuote(text || "")
             + " >/dev/null 2>&1")
    }

    function addHistory(entry) {
        if (!cfg.historyEnabled || !entry || !entry.key) {
            return
        }
        const list = [JSON.stringify(entry)]
        for (const line of cfg.history) {
            try {
                const e = JSON.parse(line)
                if (e.kind === entry.kind && e.key === entry.key) continue
            } catch (e) {
                continue
            }
            list.push(line)
        }
        cfg.history = list.slice(0, Math.max(1, cfg.historyMax))
    }

    function runQueryInTerminal() {
        if (!cfg.terminalEnabled) return
        const command = mode.kind === "terminal" ? modeQuery : query.trim()
        if (command.length > 0) {
            if (cfg.terminalHistoryEnabled) {
                const list = Array.prototype.slice.call(cfg.terminalHistory || []).filter(c => c !== command)
                list.unshift(command)
                cfg.terminalHistory = list.slice(0, Math.max(1, cfg.terminalHistoryMax))
            }
            addHistory({ kind: "terminal", key: command, text: command, icon: "utilities-terminal" })
        }
        runInTerminal(command, {})
        reset()
    }

    P5Support.DataSource {
        id: executable
        engine: "executable"
        onNewData: (sourceName, data) => {
            disconnectSource(sourceName)
            if (!Object.prototype.hasOwnProperty.call(root.execCallbacks, sourceName)) {
                return // cancelled
            }
            const callback = root.execCallbacks[sourceName]
            delete root.execCallbacks[sourceName]
            if (callback) {
                try {
                    callback(data.stdout || "", data.stderr || "", data["exit code"])
                } catch (err) {
                    console.warn("searchbar: exec callback failed:", err)
                }
            }
        }
    }

    TextEdit {
        id: clipboardHelper
        visible: false
    }

    // ---- UI ------------------------------------------------------------------

    Component {
        id: barComp

        Item {
            id: bar
            Layout.minimumWidth: Kirigami.Units.gridUnit * Math.min(root.cfg.fieldWidth, 26)
            Layout.preferredWidth: Kirigami.Units.gridUnit * root.cfg.fieldWidth
            Layout.maximumWidth: Kirigami.Units.gridUnit * root.cfg.fieldWidth
            Layout.fillHeight: true
            implicitWidth: Layout.preferredWidth
            implicitHeight: Kirigami.Units.gridUnit * 2

            readonly property color tint: Kirigami.Theme.textColor
            function tintAlpha(a) { return Qt.rgba(tint.r, tint.g, tint.b, a) }

            PlasmaComponents3.TextField {
                id: field
                anchors.fill: parent
                anchors.margins: root.cfg.spacing
                // Focused *and* the panel window really receives the keys
                readonly property bool typing: activeFocus && Window.active !== false
                cursorVisible: typing
                placeholderText: root.browserContext
                    ? i18n("Hledat na %1 nebo zadat adresu", webProvider.currentEngineName)
                    : i18n("Hledat nebo přejít…")
                text: root.query
                leftPadding: searchIcon.x + searchIcon.width + Kirigami.Units.largeSpacing
                rightPadding: trailing.width + Kirigami.Units.largeSpacing * 1.5
                verticalAlignment: TextInput.AlignVCenter
                selectByMouse: true

                HoverHandler { id: fieldHover }

                background: Rectangle {
                    radius: height / 2
                    color: bar.tintAlpha(field.typing ? 0.12 : fieldHover.hovered ? 0.11 : 0.09)
                    border.width: field.typing ? 2 : 1
                    border.color: field.typing ? Kirigami.Theme.focusColor : bar.tintAlpha(0.18)
                    Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }
                    Behavior on border.color { ColorAnimation { duration: Kirigami.Units.shortDuration } }
                }

                Kirigami.Icon {
                    id: searchIcon
                    source: root.mode.kind === "web" ? webProvider.currentIcon
                        : root.mode.icon ? root.mode.icon : "system-search"
                    width: Kirigami.Units.iconSizes.small
                    height: width
                    anchors.left: parent.left
                    anchors.leftMargin: Kirigami.Units.largeSpacing
                    anchors.verticalCenter: parent.verticalCenter
                    opacity: root.mode.kind === "web" ? 1 : field.typing ? 0.9 : 0.65
                    Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
                }

                // Right side: keyboard shortcut hint while empty, clear button while typing
                Item {
                    id: trailing
                    anchors.right: parent.right
                    anchors.rightMargin: Kirigami.Units.smallSpacing * 1.5
                    anchors.verticalCenter: parent.verticalCenter
                    width: clearButton.visible ? clearButton.width : shortcutChip.visible ? shortcutChip.width : 0
                    height: parent.height

                    Rectangle {
                        id: shortcutChip
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: chipLabel.implicitWidth + Kirigami.Units.largeSpacing
                        height: chipLabel.implicitHeight + Kirigami.Units.smallSpacing
                        radius: Kirigami.Units.smallSpacing * 0.75
                        color: bar.tintAlpha(0.1)
                        border.width: 1
                        border.color: bar.tintAlpha(0.15)
                        visible: field.text.length === 0 && root.cfg.showShortcutHint && root.shortcutText.length > 0

                        PlasmaComponents3.Label {
                            id: chipLabel
                            anchors.centerIn: parent
                            text: root.shortcutText
                            font: Kirigami.Theme.smallFont
                            opacity: 0.75
                        }
                    }

                    PlasmaComponents3.ToolButton {
                        id: clearButton
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        visible: field.text.length > 0
                        width: height
                        height: Math.min(field.height - Kirigami.Units.smallSpacing, Kirigami.Units.iconSizes.small + Kirigami.Units.smallSpacing * 2)
                        icon.name: "edit-clear-locationbar-rtl"
                        icon.width: Kirigami.Units.iconSizes.small
                        icon.height: Kirigami.Units.iconSizes.small
                        display: PlasmaComponents3.AbstractButton.IconOnly
                        text: i18n("Vymazat")
                        focusPolicy: Qt.NoFocus
                        onClicked: {
                            root.setQuery("")
                            root.requestInput()
                        }
                    }
                }

                onPressed: root.requestInput()
                onActiveFocusChanged: if (activeFocus) hidePanelFocusIndicator()
                onTextEdited: {
                    root.query = text
                    root.active = true
                }

                Keys.onReturnPressed: event => popup.handleReturn(event)
                Keys.onEnterPressed: event => popup.handleReturn(event)
                Keys.onEscapePressed: event => {
                    // First Esc clears the text, second one closes
                    if (root.query.length > 0 && root.cfg.escClearsFirst) {
                        root.setQuery("")
                    } else {
                        root.reset()
                    }
                    event.accepted = true
                }
                Keys.onDownPressed: event => { popup.moveSelection(1); event.accepted = true }
                Keys.onUpPressed: event => { popup.moveSelection(-1); event.accepted = true }
                Keys.onTabPressed: event => {
                    const item = popup.currentProviderItem()
                    if (item && item.completion) {
                        root.setQuery(item.completion)
                    } else {
                        root.acceptGhostSuggestion()
                    }
                    event.accepted = true
                }
                Keys.onBacktabPressed: event => { event.accepted = true }
                Keys.onRightPressed: event => { event.accepted = root.acceptGhostSuggestion() }
                Keys.onPressed: event => {
                    if (event.key === Qt.Key_End && root.acceptGhostSuggestion()) {
                        event.accepted = true
                    } else if (event.key === Qt.Key_PageDown) {
                        popup.moveSelection(5)
                        event.accepted = true
                    } else if (event.key === Qt.Key_PageUp) {
                        popup.moveSelection(-5)
                        event.accepted = true
                    } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_N) {
                        popup.moveSelection(1)
                        event.accepted = true
                    } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_P) {
                        popup.moveSelection(-1)
                        event.accepted = true
                    }
                }

                // Inline ghost-text suggestion, positioned right after the typed text.
                TextMetrics {
                    id: ghostMetrics
                    font: field.font
                    text: field.text
                }
                PlasmaComponents3.Label {
                    id: ghostLabel
                    text: root.ghostSuggestion
                    visible: field.typing && text.length > 0
                    font: field.font
                    opacity: 0.45
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    verticalAlignment: Text.AlignVCenter
                    x: field.leftPadding + ghostMetrics.advanceWidth
                    width: Math.max(0, field.width - x - field.rightPadding)
                    height: field.height
                    clip: true
                }

                // Clicking into the results window may briefly deactivate the panel,
                // so closing is delayed to let that click finish.
                Timer {
                    id: deactivateTimer
                    interval: 250
                    onTriggered: if (!field.Window.active) root.reset()
                }

                Connections {
                    target: field.Window.window
                    function onActiveChanged() {
                        if (!field.Window.active && root.active) {
                            deactivateTimer.restart()
                        }
                    }
                }

                // The panel draws a "focus indicator" tab under the focused applet;
                // the field's own focus border is enough, so hide it while we have focus.
                property bool focusIndicatorHidden: false
                function hidePanelFocusIndicator() {
                    if (focusIndicatorHidden) return
                    const top = Window.contentItem
                    if (!top) return
                    const stack = [top]
                    let visited = 0
                    while (stack.length && visited++ < 400) {
                        const item = stack.shift()
                        if (item.imagePath === "widgets/tabbar" && item !== field) {
                            item.opacity = Qt.binding(() => field.activeFocus ? 0 : 1)
                            focusIndicatorHidden = true
                            return
                        }
                        for (const child of item.children) stack.push(child)
                    }
                }

                Component.onCompleted: root.field = field
                Component.onDestruction: if (root.field === field) root.field = null
            }

            // Delayed closing of the results window (see popup.shown). Must not be a child
            // of the Dialog: its default property is mainItem.
            Timer {
                id: hideTimer
                interval: 200
                onTriggered: popup.shown = popup.wanted
            }

            PlasmaCore.Dialog {
                id: popup
                type: PlasmaCore.Dialog.Tooltip
                flags: Qt.WindowStaysOnTopHint | Qt.WindowDoesNotAcceptFocus
                location: PlasmaCore.Types.Floating
                hideOnWindowDeactivate: false

                // `wanted` follows the results immediately; `shown` opens at once but closes
                // with a short delay, so the window is not destroyed and re-created between
                // two key presses while KRunner restarts its query (that caused stutter and
                // "trying to show an empty dialog").
                readonly property bool wanted: root.active && content.wantsPopup
                property bool shown: false
                visible: shown && content.height > 0

                onWantedChanged: {
                    if (wanted) {
                        hideTimer.stop()
                        shown = true
                    } else if (!root.active) {
                        hideTimer.stop()
                        shown = false
                    } else {
                        hideTimer.restart()
                    }
                }
                // Positioned manually right under (or above) the field; the automatic
                // placement relative to a visualParent is unreliable for tooltip windows.
                function reposition() {
                    if (!visible) return
                    const p = field.mapToGlobal(0, 0)
                    const gap = Kirigami.Units.smallSpacing
                    const scr = field.Window.window ? field.Window.window.screen : null
                    let nx = Math.round(p.x + (field.width - width) / 2)
                    if (scr) {
                        nx = Math.max(scr.virtualX, Math.min(nx, scr.virtualX + scr.width - width))
                    }
                    x = nx
                    y = Plasmoid.location === PlasmaCore.Types.BottomEdge
                        ? Math.round(p.y - height - gap)
                        : Math.round(p.y + field.height + gap)
                }
                onVisibleChanged: reposition()
                onWidthChanged: reposition()
                onHeightChanged: reposition()

                function moveSelection(delta) { content.moveSelection(delta) }
                function handleReturn(event) { content.handleReturn(event) }
                function currentProviderItem() { return content.currentProviderItem() }

                mainItem: ResultsPane {
                    id: content
                    core: root
                    width: Math.max(field.width, Kirigami.Units.gridUnit * 20)
                }
            }
        }
    }
}
