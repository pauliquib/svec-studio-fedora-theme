# Search Bar for KDE Plasma 6

Part of [Svec Studio Fedora theme](../README.md).

[![Plasma 6](https://img.shields.io/badge/KDE%20Plasma-6.x-1d99f3?logo=kde&logoColor=white)](https://kde.org/plasma-desktop/)
[![QML](https://img.shields.io/badge/QML-Qt%206-41cd52?logo=qt&logoColor=white)](https://doc.qt.io/qt-6/qtqml-index.html)
[![License: GPL v2+](https://img.shields.io/badge/license-GPL--2.0--or--later-blue)](LICENSE)

A command palette for the Plasma panel, in the spirit of the VS Code quick open / command palette.
The search field lives **directly in the panel** — click it (or press **Ctrl+K**), type, and results
appear in a dropdown right below. It is powered by **KRunner**, so applications, settings, the calculator,
unit conversion, open windows and every other installed runner work out of the box, and it adds
prefix modes for the terminal, files, system actions and the web on top.

| Dark theme | Light theme |
|---|---|
| ![Dark theme](docs/screenshots/dark-theme.png) | ![Light theme](docs/screenshots/light-theme.png) |

## Features

### Prefix modes

Every mode can be turned off and its prefix changed in the settings.

| Prefix | Mode | Example |
|---|---|---|
| *(none)* | KRunner results – applications, settings, calculator, windows, … | `konsole`, `2+3*4` |
| `>` | Run a command in your terminal, with **suggestions** from `$PATH`, file path completion and command history | `> git status`, `> ls ~/Do` → `~/Downloads/` |
| `/` | Fuzzy file search (fd, find, locate or Baloo; low CPU/IO priority, only one search at a time) | `/ readme` |
| `:` | System actions – lock, log out, suspend, hibernate, restart, shut down, switch user, empty trash, … | `: lock` |
| `!` | Web search with configurable engines | `! rust`, `! g rust` (Google only) |
| `?` | Help – all active prefixes and keyboard shortcuts | `?` |
| `@`, `=`, … | Restrict results to a single KRunner runner (any installed runner can be mapped) | `@ firefox`, `= 2^10` |

### Browser mode and the LibreWolf plugin

While a LibreWolf window is active, the field on the same screen works as its address bar: it shows the icon of
the search engine and **Enter** searches the web or opens the typed address. Applications and other results stay
below, and all prefixes keep working. The optional [LibreWolf plugin](plugins/librewolf/README.md) then removes
the second search bar from the browser and puts the tabs in its place.

### More

- **Detached launching** – terminals, applications and files are started in their own session and, when the
  systemd user manager is available, in their own transient scope in `app.slice` (like KRunner does). They are
  no longer children of plasmashell, so restarting or a crash of plasmashell does not take them down.
- **Terminal integration** – Konsole, kitty, Alacritty, WezTerm, foot, Ghostty, GNOME Terminal, Ptyxis,
  Xfce Terminal, XTerm or any custom command; configurable working directory; keep the terminal open
  after the command finishes; **run in the background** with the output shown as a desktop notification;
  **run as root**.
- **Recent items** – clicking into the empty field shows what you ran recently (apps, commands, files, searches).
- **Result actions** – open the containing folder, copy the path, open a terminal here, run in the background,
  run as root – via buttons or **Shift+Enter** / **Alt+Enter**.
- **Aliases** – your own shortcuts such as `gs` → `git status` or `yt cats` → a YouTube search
  (`%s` is replaced by the arguments); run in a terminal, in the background, silently, or open a URL/file.
- **Runner filter** – use only selected KRunner runners, grouped in your preferred order.
- **Inline suggestion ("ghost text")** – fish-style completion of commands and searches from your history,
  accepted with **Tab**, **End** or **→** (can be turned off).
- **Polished field** – clear button, animated focus/hover, configurable width, and a hint chip that shows the
  *actually configured* global shortcut (can be hidden).
- **Smooth results window** – opens immediately, closes with a short delay so it is not re-created between key
  presses, stays on screen near screen edges; "Searching…" / "Nothing found" appear only once the query
  has settled, so they do not flicker while you type.
- Grouped results with headers, highlighted matches and a footer with context-sensitive key hints;
  hovering a KRunner result moves the (single) selection to it.
- Follows the Plasma theme (light/dark, accent colour).

### Keyboard

| Key | Action |
|---|---|
| **Ctrl+K** | focus the search field from anywhere (global shortcut, configurable) |
| **Ctrl+K** again while typing | select the whole text |
| **Enter** | run the selected result |
| **Shift+Enter** / **Alt+Enter** | first / second action of the selected result |
| **Ctrl+Enter** | run the typed text in the terminal (also stored in the command history) |
| **Tab** | accept the selected suggestion (command, path, alias, history entry, prefix); otherwise the ghost text |
| **End** / **→** at the end of the text | accept the ghost text |
| **↑ / ↓**, **Ctrl+P / Ctrl+N** | move the selection (wraps around) |
| **PageUp / PageDown** | move the selection by 5 rows |
| **Esc** | clear and close (optionally: first Esc clears, second closes) |

Type `?` in the field to see all active prefixes and shortcuts.

## Configuration

Right-click the widget → **Configure Search Bar…**. Every feature has its own page
(*General, Modes, Terminal, Files, History, Aliases, KRunner*) and can be enabled or disabled individually.
*General* covers the field width, the shortcut hint, ghost text, the Esc behaviour, the size of the results
window and what it shows.

The default global shortcut **Ctrl+K** is assigned only the first time the widget starts. If you change or
remove it (*Keyboard Shortcuts* page), your choice is kept across plasmashell restarts.

![Settings – modes page](docs/screenshots/settings-modes.png)

> The user interface is currently in Czech; all strings go through `i18n()` and can be translated.

## Requirements

- KDE Plasma **6.0 or newer** (developed and tested on Fedora 44: Plasma 6.8.3, KDE Frameworks 6.32, Qt 6.11, Wayland)
- `plasma-workspace`, `plasma5support` and `milou` – part of every standard Plasma installation
- `setsid` (util-linux) and, recommended, `systemd-run` (systemd) for detached launching
- Optional:
  - `fd` – much faster file search: `sudo dnf install fd-find` (Debian/Ubuntu: `fd-find`, Arch: `fd`)
  - `plocate`, Baloo – alternative file search back-ends
  - `notify-send` (libnotify) – output of background commands
  - `wl-copy` (wl-clipboard) / `xclip` – reliable clipboard copies

## Installation

```bash
git clone https://github.com/pauliquib/svec-studio-fedora-theme.git
cd svec-studio-fedora-theme/search-bar
./install.sh        # installs, or upgrades an existing installation
```

`install.sh` installs into `~/.local/share/plasma/plasmoids/` (respects `XDG_DATA_HOME`); it never restarts
plasmashell by itself. Manual alternative: `kpackagetool6 --type Plasma/Applet --install package`.

Then add it to a panel:

1. Right-click the panel → **Enter Edit Mode** → **Add Widgets…**
2. Search for **Search Bar** and drag it onto the panel
3. To center it, put a **Panel Spacer** on each side

If the widget does not show up in the list, restart the shell:

```bash
systemctl --user restart plasma-plasmashell.service
```

### Upgrade / uninstall

```bash
git pull && ./install.sh                         # detects the installed version and upgrades it
systemctl --user restart plasma-plasmashell.service
./install.sh --clear-cache                       # only if the old version still shows up: drops plasmashell's QML cache
./install.sh --uninstall                         # remove (or: kpackagetool6 -t Plasma/Applet -r org.psvec.searchbar)
```

Your settings are stored per widget instance in `~/.config/plasma-org.kde.plasma.desktop-appletsrc` and survive
upgrades.

## How it works

The widget is a plain QML plasmoid. The field is shown directly in the panel; to let you type into a panel
(which normally never takes keyboard focus) the widget temporarily raises its status to
`AcceptingInputStatus`. Results are rendered in a separate non-focusable window, so the keyboard always stays
in the field. Each prefix mode is a small, independent *provider*; see [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)
if you want to add your own.

For debugging, load the widget in a standalone window. Without a terminal Qt logs to the journal, so force
stderr to see the messages:

```bash
QT_FORCE_STDERR_LOGGING=1 plasmawindowed org.psvec.searchbar
journalctl --user -b -g searchbar      # messages of the widget running in the panel
```

## Testing

```bash
tools/check.sh            # JS unit tests + qmllint (fails only on syntax errors)
tools/check.sh --smoke    # ... plus the headless smoke test
tools/smoke-test.sh [s]   # load the widget headless for s seconds (default 12)
node tests/js/run.mjs     # only the unit tests (or: node --test tests/js/*.test.mjs)
```

- **Unit tests** (`tests/js/`, Node.js 20 or newer, no dependencies) cover `code/util.js` and `code/terminals.js`:
  shell quoting is round-tripped through a real `/bin/sh`, generated terminal and background command lines are
  executed in a temporary `$HOME` with fake `sudo`/`pkexec`, and detached launching is verified with a marker
  file. The QML `.pragma library` files are loaded unmodified in a `node:vm` context. Tests marked *todo*
  document known issues; they are reported but do not fail the run.
- **qmllint** runs over all of `package/contents`; warnings that need a running Plasma to resolve
  (unqualified access, unknown properties of KDE types) are only summarised (`-v` lists them).
- **Smoke test** installs the package into temporary XDG directories and runs `plasmawindowed` offscreen in a
  private D-Bus session; it fails on any QML error or warning that mentions the widget (including
  "trying to show an empty dialog"). Your desktop and configuration are not touched.

## Notes

- **Ctrl+K** is a global shortcut and takes precedence over the same shortcut inside applications.
  Change or remove it in the widget settings (*Keyboard Shortcuts*); the hint in the empty field follows it.
- Terminals, applications and files opened from the widget are fully detached from plasmashell. Commands run
  *in the background* (output shown as a notification) are the exception: the widget has to collect their
  output, so they stay children of plasmashell and end if it restarts – use them for short commands.
- Some system actions (e.g. *Empty trash*) run immediately; log out, restart and shut down use Plasma's
  confirmation dialog unless you disable it.

## License

[GPL-2.0-or-later](LICENSE)
