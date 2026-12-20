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
- Problems are written to `taskbar.log`.

## Install

Tested on Windows 11 with Python 3.14. In this folder run:

```
python -X utf8 -I -m venv .venv
.venv\Scripts\python.exe -X utf8 -I -m pip install PySide6-Essentials==6.12.1
```

To update, run `git pull`, quit the bar and start it again.

## Settings

Right click on the bar → **Upravit nastavení** opens `config.json` in Notepad. Changes apply within
2 seconds after saving, no restart is needed. An option that is not in the file has its default value;
a typo or a wrong type is ignored and written to `taskbar.log`.

For example, a larger bar that is always visible and keeps maximized windows above itself:

```json
{
  "thickness": 64,
  "autoHide": false,
  "reserveScreenSpace": true
}
```

| Option | Default | Meaning |
|---|---|---|
| **Size and position** | | |
| `thickness` | `48` | height of the bar in pixels, at least 24; icons scale with it |
| `iconSize` | `0` | icon size in pixels, at most the bar height; `0` = about 66 % of the height |
| `iconSpacing` | `1` | gaps between icons: `0` small, `1` medium, `2` large |
| `alignment` | `1` | position on the screen edge: `0` left, `1` center, `2` right |
| `reverseMode` | `false` | reverse the order of icons |
| **Behaviour** | | |
| `autoHide` | `true` | hide the bar until the pointer rests at the bottom edge |
| `reserveScreenSpace` | `true` | maximized windows end above the bar; only with `autoHide` off |
| `onlyCurrentScreen` | `true` | each bar shows the windows of its own monitor; `false` = all windows on every bar |
| `minimizeActive` | `true` | clicking the active window minimizes it |
| **Label** | | |
| `showLabels` | `true` | expand the hovered icon into a label |
| `labelSource` | `0` | `0` window title, `1` application name |
| `maxLabelWidth` | `240` | longest label in pixels |
| `labelFontSize` | `0` | font size in points; `0` = system size |
| `labelFontWeight` | `2` | from `0` regular to `5` black |
| `accentLabels` | `false` | label in the Windows accent colour |
| `showHoverPill` | `true` | light tint under the hovered icon |
| **Readability** | | |
| `legibilityMode` | `2` | `0` off, `1` contrast outline, `2` backdrop behind the label, `3` both |
| `backdropOpacity` | `90` | strength of the backdrop in % |
| `outlineWidth`, `outlineSoftness`, `outlineOpacity` | `1.4`, `1.9`, `82` | shape and strength (%) of the outline |
| `outlineColorMode` | `0` | `0` automatic, `1` dark, `2` light, `3` `outlineCustomColor` |
| **Indicator of open windows** | | |
| `showIndicators` | `true` | line under the active window, dot under the others |
| `indicatorColorMode` | `0` | `0` accent colour for the active window, `1` text colour, `3` `indicatorCustomColor` |
| `indicatorOutline` | `true` | include the indicator in the contrast outline |
| **Motion** | | |
| `hoverAnimationSpeed` | `100` | speed of the expansion in % |
| `equalHoverZones` | `true` | every icon has an equally wide hover zone, so a long label does not cover its neighbours |
| `hoverTransition`, `hoverTransitionWidth` | `true`, `40` | gradual handover between neighbouring icons and its width in % |

The contrast outline suits the outline icons of the Plasma widget. Around full-colour Windows icons it
looks like a dirty halo, so the backdrop is the default here.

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
