# Changelog

All notable changes to the Search Bar widget (`org.psvec.searchbar`).
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/); versions follow
[Semantic Versioning](https://semver.org/).

## [3.1.1] – 2027-01-01

### Changed

- Browser mode applies only to the Search Bar on the screen with the active browser window. The global
  shortcut is handed over to that Search Bar, even when another instance holds it (`code/instances.js`).

## [3.1.0] – 2027-01-01

### Added

- **Browser mode:** while a LibreWolf window is active, the field works as its address bar. The magnifier turns
  into the icon of the search engine; **Enter** searches or opens the typed address, KRunner results follow below.
  New options `browserModeEnabled`, `browserAppIds` and `browserEngine`.
- **LibreWolf plugin** (`plugins/librewolf`): tabs in place of the address bar, without the separate tab row.
- Icons of the default search engines in the web mode; `localhost` and IP addresses open over `http://`.

## [3.0.1] – 2026-11-26

### Fixed

- **Hardening (not an observed bug):** if the compositor did not activate the panel window after a click or
  the shortcut, the field would look focused while the keys went elsewhere, and nothing would close it,
  because closing only followed the window *losing* activation. The widget now asks again twice (300 ms
  apart) and otherwise releases the input cleanly; the focus look, cursor and inline suggestion are shown
  only while the panel window really receives the keys.
- **The same global shortcut on several instances** (one Search Bar per panel): every instance assigned
  **Ctrl+K** on its first start, so two panels requested keyboard focus at once. The default is now assigned to
  one instance only (not when another Search Bar already has the key; the oldest of several new ones wins), and
  an existing duplicate is removed on start from the newer instance (higher applet id). Logic in
  `Util.searchBarInstances` / `widgetShortcuts` / `shortcutPlan`, with unit tests.

## [3.0.0] – 2026-11-25

Target platform: Fedora 44 (Plasma 6.8.3, KDE Frameworks 6.32, Qt 6.11, Wayland).

### Fixed

- **"QML Dialog: trying to show an empty dialog"** (logged hundreds of times) and stutter while typing:
  the results window opened while its content was 0 px high and was destroyed and re-created between key
  presses while KRunner restarted its query. The content is never 0 px high now, the window opens immediately
  but closes with a 200 ms delay, and the status line ("Searching…" with a busy indicator / "Nothing found ·
  Ctrl+Enter runs the text in the terminal") appears only after the query has settled (250 ms).
- **Programs started from the widget died with plasmashell.** Terminals, applications and files are now started
  detached (`setsid` + their own transient systemd scope in `app.slice`, like KRunner). Previously they lived
  in plasmashell's cgroup and `plasma-plasmashell.service` (`KillMode=control-group`) killed them whenever
  plasmashell restarted or crashed.
- **Possible plasmashell freezes:** processes started through `core.exec` are never killed any more
  (plasma5support's `QProcess` destructor blocks in `waitForFinished()`); `exec` callbacks are guarded by
  `try/catch`.
- `wl-copy`/`xclip` and `notify-send` kept their command sources open forever; their output is redirected now.
- The global shortcut was reset to **Ctrl+K** on every plasmashell start, overwriting a shortcut changed or
  removed by the user. The default is now assigned only on the first start.
- Local files whose names contain `#`, `?`, `%` or spaces did not open (file URLs are percent-encoded now).
- The results window could extend beyond the screen edge; it is clamped to the screen now and has a minimum width.
- File search no longer piles up concurrent searches: only one `find`/`fd` runs at a time (single-flight), at
  low CPU and I/O priority; path completion in the terminal mode is single-flight as well.
- Performance improvements in the results list.

### Added

- Clear button in the field; animated focus and hover states.
- The shortcut chip in the empty field shows the **actually configured** global shortcut and can be hidden.
- New *General* options: field width, shortcut hint, ghost text on/off, "first Esc clears, second closes".
- Keys: **PageUp/PageDown** (move by 5 rows), **Ctrl+N/Ctrl+P** (next/previous), **Tab** also accepts the
  ghost text, pressing the global shortcut again while typing selects all text.
- **Ctrl+Enter** also records the command in the terminal history.
- Hovering a KRunner result moves the single selection to it.
- GUI applications started from the `:` system mode are launched detached as well.
- The help page (`?`) lists the new shortcuts.
- `core.exec()` returns a handle, new `core.cancel(handle)` and `core.launch(cmd)`; `Util.fileUrl()` and
  `Util.detachedCommand()` (see `docs/ARCHITECTURE.md`).
- Tests and tooling: `tests/js` (node:test unit tests for `util.js` and `terminals.js`), `tools/check.sh`
  (unit tests + qmllint, `--smoke` for the headless smoke test); the smoke test also catches
  "trying to show an empty dialog".
- `install.sh` detects an existing installation and upgrades it, supports `--uninstall` and `--clear-cache`,
  and prints how to reload plasmashell instead of restarting it.

### Changed

- Configuration pages are based on `KCM.SimpleKCM` and scroll properly.
- `Terminals.buildCommand()` no longer contains `setsid`; callers start the line with `core.launch()`.
- `metadata.json`: version 3.0.0, `BugReportUrl`, `FormFactors`; the empty author e-mail was removed.

## [2.0.0]

- Previous release (no detailed changelog was kept before 3.0.0).
