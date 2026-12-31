# Architecture

The widget is a single text field shown directly in the panel
(`preferredRepresentation: fullRepresentation`). Results are shown in a
non-focusable `PlasmaCore.Dialog` (type `Tooltip`) positioned under the field,
so keyboard input always stays in the panel field.

The results window has two states: `popup.wanted` follows the results
immediately, `popup.shown` opens at once but closes only after a 200 ms timer.
Between two key presses KRunner restarts its query and briefly has no matches;
without the delay the window was destroyed and re-created on every key press
(stutter, and "trying to show an empty dialog"). `ResultsPane` is never 0 px high,
and its status line ("Hledám…" with a busy indicator / "Nic nenalezeno") waits until
the query has *settled* (250 ms without a new KRunner query or busy provider).
The window is positioned manually under (or, for a bottom panel, above) the field,
clamped horizontally to the screen, at least 20 grid units wide.

```
package/contents/
  config/main.xml            all configuration keys (single source of truth)
  config/config.qml          configuration pages
  code/terminals.js          terminal emulator table + command builder
  code/util.js               shared helpers (shell quoting, fuzzy match, highlighting, file URLs, detached launch)
  code/instances.js          widgets of this plasmashell; hands the global shortcut to the browser screen
  icons/                     search engine icons for the web mode
  ui/main.qml                core: field, popup, mode dispatch, key handling, history API
  ui/ResultsPane.qml         content of the results window: provider list + KRunner views, selection, footer hints
  ui/ResultsList.qml         shared list view for provider items (headers, highlight, actions)
  ui/InstalledRunners.qml    lists installed KRunner plugins (used by the config pages)
  ui/providers/*.qml         one provider per feature (see below)
  ui/config*.qml             one configuration page per feature (KCM.SimpleKCM, scrollable)
tests/js/                    node:test unit tests for code/*.js
tools/check.sh               unit tests + qmllint (+ --smoke)
tools/smoke-test.sh          loads the widget headless and fails on QML errors/warnings
```

## Modes

The core looks at the query and picks a *mode*:

| Mode            | Default prefix | Source                               |
|-----------------|----------------|--------------------------------------|
| terminal        | `>`            | `providers/TerminalProvider.qml`     |
| files           | `/`            | `providers/FilesProvider.qml`        |
| system          | `:`            | `providers/SystemProvider.qml`       |
| web             | `!`            | `providers/WebProvider.qml`          |
| help            | `?`            | `providers/HelpProvider.qml`         |
| runner modes    | `@`, `=`, …    | Milou `ResultsView` with `singleRunner` |
| default         | –              | `AliasesProvider` items on top + KRunner (Milou) results |
| empty field     | –              | `providers/HistoryProvider.qml` (recent items) |

Every mode can be disabled and its prefix changed in the settings. A disabled
mode's prefix is treated as ordinary text.

## Provider contract

A provider is a non-visual `QtObject`/`Item` instantiated once by `main.qml`.
It is duck-typed; it must provide:

```qml
Item {
    // --- set by the core ---
    property var core                 // the PlasmoidItem (API below)
    property string query: ""         // the query with the mode prefix stripped and trimmed
                                      // (AliasesProvider/HistoryProvider get the full query)
    property bool active: false       // true while this provider's mode is selected

    // --- read by the core ---
    property var items: []            // array of result objects, see below
    property bool busy: false         // optional: show a busy indicator
    property string emptyText: ""     // optional: text shown when items is empty and the mode is active

    // Run item `index`. `modifiers` are Qt.KeyboardModifiers of the Enter press
    // (0 for a mouse click). Call core.reset() when the popup should close.
    function activate(index, modifiers) { }

    // Run action `actionIndex` of item `index` (index into item.actions).
    function runAction(index, actionIndex) { }
}
```

Providers should only compute `items` while `active` is true (or, for
AliasesProvider, while the default mode is active) and debounce anything
expensive (≈150 ms `Timer`).

### Result item

```js
{
    text: "Display text",           // plain text; the core highlights the query in it
    subtext: "Secondary line",      // optional, plain text
    icon: "icon-name",              // icon name or file path/URL
    category: "Group header",       // optional, items with equal category are grouped
    actions: [                      // optional; shown as buttons, Shift+Enter = actions[0], Alt+Enter = actions[1]
        { icon: "folder-open", text: "Otevřít složku" }
    ],
    highlight: "text to highlight", // optional; defaults to the provider's query
    completion: "> git status",     // optional; Tab replaces the field text with it
    preselect: true,                // AliasesProvider only: select this item instead of the first KRunner result
    data: {}                        // anything the provider needs in activate()
}
```

### Core API (`core.*`)

| Member | Description |
|---|---|
| `core.cfg` | `Plasmoid.configuration` (read keys, assign to persist) |
| `core.query` | full raw query text |
| `core.setQuery(text)` | replace the field text (keeps focus, cursor at end) |
| `core.reset()` | clear the field and close the popup |
| `core.exec(cmd, callback)` | run a **short-lived** `/bin/sh -c` command line asynchronously; `callback(stdout, stderr, exitCode)` is optional and guarded by `try/catch`. **Returns a handle** for `core.cancel()` |
| `core.cancel(handle)` | forget a pending `exec()`: its callback will not be called. The process is *not* killed (see Gotchas); bound it with `timeout` yourself |
| `core.launch(cmd)` | start a `/bin/sh` command line **detached** from plasmashell (`Util.detachedCommand`: `setsid` + own transient systemd scope in `app.slice` when possible). Use for everything that keeps running: applications, terminals, file openers. Output is discarded, no callback |
| `core.runInTerminal(command, options)` | open the configured terminal (via `launch`); `options = { workdir, keepOpen, sudo, background }`; `command` may be `""`. With `background` the command runs via `exec` and its output is shown as a notification |
| `core.openUrl(urlOrPath)` | open with the default application. Absolute paths become percent-encoded `file://` URLs (`Util.fileUrl`, so `#`, `?`, `%` work), `~` paths go through `launch("xdg-open …")`, everything else through `Qt.openUrlExternally` |
| `core.copyToClipboard(text)` | copy text to the clipboard |
| `core.notify(title, text, icon)` | show a desktop notification |
| `core.addHistory(entry)` | record a recent item, see *History* |
| `core.modes` | array of enabled modes `{ prefix, name, description, icon }` (for HelpProvider) |
| `core.runQuery(text)` | set the query and run the first KRunner result once it is available |
| `core.shortcutText` | the configured global shortcut as native text (e.g. `Ctrl+K`), `""` when none |
| `core.ghostSuggestion` | current inline suggestion (rest of the text), `""` when none |
| `core.runQueryInTerminal()` | run the whole query in the terminal and record it in both histories (Ctrl+Enter) |

`code/util.js` (`import "../../code/util.js" as Util` from `ui/providers/`):

- `Util.shellQuote(s)` – single-quote for `/bin/sh`
- `Util.fuzzyScore(pattern, text)` – `-1` when not matching, higher is better
  (prefix > word start > inner substring > scattered subsequence)
- `Util.expandHome(path)` – `~` → `$HOME` (for shell strings: returns `"$HOME"/'...'`)
- `Util.prefixSuggestion(list, text)` – rest of the first entry starting with `text` (ghost text)
- `Util.fileUrl(path)` – percent-encoded `file://` URL for an absolute path
- `Util.detachedCommand(line)` – wraps a command line for `core.launch`
- `Util.highlight(text, pattern)` / `Util.escapeHtml(s)` – rich text with the match in bold

`code/terminals.js`: `buildCommand(app, custom, command, options)` returns the
terminal command line (no `setsid`; the caller detaches it with `launch`),
`buildBackground(command, options)` a line that prints the last 40 lines of
output and exits with the command's exit code, `cdPrefix(workdir)` the `cd` part
(falls back to `$HOME` when the directory does not exist).

## History

`core.addHistory(entry)` stores a JSON object in `cfg.history` (newest first,
deduplicated by `kind` + `key`, trimmed to `cfg.historyMax`), only when
`cfg.historyEnabled` is true:

```js
{ kind: "query",    key: "firefox",       text: "Firefox", subtext: "firefox", icon: "firefox" }   // KRunner result; re-run via core.runQuery(key)
{ kind: "terminal", key: "git status",    text: "git status", icon: "utilities-terminal" }
{ kind: "file",     key: "/home/u/a.txt", text: "a.txt", subtext: "/home/u", icon: "text-plain" }
{ kind: "alias",    key: "gs",            text: "gs → git status", icon: "..." }
{ kind: "web",      key: "<url>",         text: "Hledat „x“ na DuckDuckGo", icon: "internet-web-browser" }
{ kind: "system",   key: "lock",          text: "Zamknout obrazovku", icon: "system-lock-screen" }
```

The core records `query` entries itself; providers record their own kinds.
HistoryProvider re-runs entries: `query` → `core.runQuery`, `terminal` →
`core.runInTerminal`, `file`/`web` → `core.openUrl`, `alias`/`system` → by
setting the query to the alias/`:` action (`core.setQuery`) – or directly if it
can.

Terminal command history is kept separately in `cfg.terminalHistory` by
TerminalProvider.

## Keys (handled by the core)

| Key | Action |
|---|---|
| Enter | `activate(index, 0)` / run KRunner result |
| Shift+Enter | first action of the item (`runAction(index, 0)`) |
| Alt+Enter | second action (`runAction(index, 1)`) |
| Ctrl+Enter | `core.runQueryInTerminal()` |
| ↑ / ↓, Ctrl+P / Ctrl+N | move selection across provider items and KRunner results (wraps) |
| PageUp / PageDown | move by 5 rows, stopping at the first/last row |
| Tab | replace the field text with `item.completion` of the selected item; otherwise accept the ghost text |
| End / → (at end of text) | accept the inline "ghost text" suggestion (`core.ghostSuggestion`) |
| Esc | clear and close; with `cfg.escClearsFirst` the first Esc only clears |
| global shortcut (`Plasmoid.onActivated`) | focus the field; pressed again while typing: select all |

The default global shortcut `Ctrl+K` is assigned only when `cfg.shortcutInitialized`
is false (first start of the instance), then the flag is set – a shortcut the user
changed or removed is never overwritten. The hint chip shows `core.shortcutText`,
derived from a disabled `Shortcut { sequence: Plasmoid.globalShortcut }`.

A global shortcut can work for one instance only. On start every instance reads the
Search Bar applets from `plasma-org.kde.plasma.desktop-appletsrc` and the
`activate widget <id>` keys from `kglobalshortcutsrc` and follows
`Util.shortcutPlan`: the default is assigned only when no other instance has it (of
several new instances, the lowest applet id), and a key that an older instance (lower
id) also has is removed from the newer one. Entries of deleted applets are ignored.

`requestInput()` raises the applet status so the panel window becomes focusable; if
the compositor does not activate the window, a watchdog asks again twice (300 ms
apart) and then calls `reset()`, so the field never stays focused without receiving
keys. The focus look uses `field.typing` (`activeFocus` and `Window.active`).

## Gotchas

- **`PlasmaCore.Dialog`'s default property is `mainItem`.** Any child declared
  inside the Dialog (a `Timer`, a helper `Item`, …) *replaces* the content. Keep
  helpers outside the Dialog (the hide timer lives in the bar item for this reason).
- **Never kill processes started with `core.exec`** (`disconnectSource` of a running
  source, destroying the DataSource, …): plasma5support's executable engine then
  destroys the `QProcess`, whose destructor blocks in `waitForFinished()` – on slow
  I/O this freezes plasmashell. `core.cancel()` only forgets the callback; bound
  long commands with `timeout N …` and keep at most one expensive command in flight
  per provider (single-flight: start the next one when the previous finished).
- **Anything that keeps running goes through `core.launch`.** `exec` children live in
  plasmashell's cgroup, and `plasma-plasmashell.service` uses the default
  `KillMode=control-group`, so they are killed when plasmashell restarts or crashes.
  An `exec` source also stays open until the process exits: programs that fork a
  long-living helper or keep their output open (`wl-copy`, `xclip`, `notify-send`) must have their
  output redirected (`>/dev/null 2>&1`), otherwise the source never finishes.
- **Logs:** under plasmashell (no terminal) Qt sends messages to the journal
  (`journalctl --user -b -g searchbar`). For `plasmawindowed` or tests set
  `QT_FORCE_STDERR_LOGGING=1` to get them on stderr; `tools/smoke-test.sh` does that.

- Never derive logic from `visible` of items inside the results window: an item's
  effective visibility also depends on the (hidden) window, which creates a
  deadlock (no results → window hidden → results "invisible"). Views expose an
  own `shown` flag instead.
- `console.log` is filtered out in plasmashell on Fedora; use `console.warn` when
  debugging, and `plasmawindowed org.psvec.searchbar` to load the widget standalone.
- The panel draws a "Panel Focus Indicator" (tab highlight) under the focused
  applet; the field hides it while it has focus.

## Testing

- `tools/check.sh` – unit tests (`node tests/js/run.mjs`) and `qmllint-qt6` over
  `package/contents`. qmllint fails the check only for syntax errors (message id
  `syntax`) or `critical` messages; unqualified access and properties of KDE types
  that cannot be resolved offline are just counted (`-v` lists them).
- `tools/check.sh --smoke` / `tools/smoke-test.sh [seconds]` – installs the package
  into temporary XDG directories, runs `plasmawindowed org.psvec.searchbar` with
  `QT_QPA_PLATFORM=offscreen` in a private `dbus-run-session` and fails on any QML
  error or warning mentioning the package (also "trying to show an empty dialog").
  Needs a real (unsandboxed) environment for the private D-Bus session; it never
  touches the running desktop.
- The `.pragma library` JS files are tested unmodified: `tests/js/helpers.mjs`
  blanks the pragma line and evaluates the file in a `node:vm` context. Command
  lines produced by `util.js`/`terminals.js` are executed for real with `/bin/sh`
  in a temporary `$HOME` (fake `sudo`/`pkexec`, a systemd user manager that is not reachable, so
  `detachedCommand` takes the `setsid` path). Tests marked `todo` document known
  issues.
