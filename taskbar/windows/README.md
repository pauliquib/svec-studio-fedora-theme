# Svec Studio Taskbar for Windows 11

Windows version of the [Plasma widget](../README.md) in this repository: a transparent, icon-only bar where the
hovered icon grows into a pill with the window title. Python + Qt Quick (PySide6), Windows API
through ctypes. It runs next to the Windows taskbar and does not modify it.

## Use

- Start it with `spustit.cmd`. To start after login, put a shortcut to that file into the Startup folder
  (`Win+R`, `shell:startup`). Quit: right click on the bar → **Ukončit lištu**.
- Every screen has its own bar with the windows of that screen (`onlyCurrentScreen`; `false` shows all windows on
  every bar). Windows on other virtual desktops are left out.
- The bar is hidden. Rest the pointer at the bottom screen edge, where the icons are, and it slides in
  over the windows; it hides when the pointer leaves. It stays away from full-screen windows.
- Left click activates a window; clicking the active window minimizes it.
- Settings: `config.json`, applied within 2 seconds after saving. Names and values follow
  `main.xml` of the Plasma widget; all supported options are in `DEFAULTS` in `app/main.py`.
  New ones: `thickness` (bar height in pixels, icons scale with it), `autoHide`, and `reserveScreenSpace` (maximized windows end
  above the bar; only with `autoHide` off).
- Readability defaults to a backdrop behind the label (`legibilityMode` 2). The contrast outline (1) of
  the widget suits its outline icons, around full-colour Windows icons it looks like a dirty halo.
- Problems are written to `taskbar.log`.

## Install

Tested on Windows 11 with Python 3.14. In this folder run:

```
python -X utf8 -I -m venv .venv
.venv\Scripts\python.exe -X utf8 -I -m pip install PySide6-Essentials==6.12.1
```

## Files

| File | Content |
|---|---|
| `ui/Main.qml` | drawing and motion, taken over from the widget's `main.qml` |
| `ui/OutlineEffect.qml`, `ui/outline.frag*`, `ui/legibility.js` | contrast outline, copied from the widget |
| `app/main.py` | window list, settings, bar of each screen, menu |
| `app/win32.py` | Windows API: windows, icons, reserved screen space, theme |
| `tests/test_taskbar.py` | model and motion |
| `tests/live_check.py` | real clicks on the running bar; `--quit` also tests the menu and ends the bar |

## Not there yet

Pinned applications, grouping, window actions on right click, attention state, reordering, middle click and wheel, previews, audio, drag to close, own icon set.

Windows of programs run as administrator can be activated but probably not minimized from the bar.

## License

GPL-2.0-or-later, as the original widget, see [LICENSE](../LICENSE).
