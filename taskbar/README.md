# Svec Studio Taskbar for KDE Plasma 6

Part of [Svec Studio Fedora theme](../README.md). In Plasma it is listed as **Expanding Icons Task Manager**
(Czech: *Správce úloh s rozbalovacími ikonami*).

A task manager without labels or a background, only icons. The one you point at smoothly grows into a pill
with the window title, and its neighbours slide aside so they are never covered.

![The hovered icon expands into a label](docs/screenshots/hover-label.png)

**On Windows 11?** There is a [Windows version](windows/README.md): a separate, auto-hiding bar on every monitor.

## Features

- **A full task manager:** pinned apps, grouping, reordering, sorting, filters and `Meta+1…9`.
- **Readable on any wallpaper**, thanks to a contrast outline, a backdrop behind the label, or both.
- **Window previews** with live thumbnails (optional).
- **Sound badge** on apps that play audio; a click mutes them.
- **Drag to close:** pull an icon toward the middle of the screen and release it when the red cross appears.
- **Transparent panel** with a single switch.

[All features](docs/features.md) · [Settings](docs/settings.md) · [How the expansion works](docs/how-it-works.md)

| Contrast outline on a light page | Accent colour labels |
|---|---|
| ![Light background](docs/screenshots/light-background.png) | ![Accent colour](docs/screenshots/accent-color.png) |

## Installation

```sh
git clone https://github.com/pauliquib/svec-studio-fedora-theme.git
cd svec-studio-fedora-theme/taskbar
./install.sh
```

Then add **Expanding Icons Task Manager** to a panel: Edit Mode → Add Widgets. You will probably want to
remove the stock Task Manager from that panel.

To update, run `git pull && ./install.sh`. To uninstall, run `kpackagetool6 -t Plasma/Applet -r org.psvec.chiptasks`.

## Limitations

- The labels expand only in horizontal panels. Vertical panels show icons with the hover highlight only.
- No multi-row layout and no minimize-to-icon animation.
- Media controls are not part of the previews; use the Media Player widget for those.

## License

GPL-2.0-or-later, see [LICENSE](LICENSE). The motion is a port of the app rail on [svec-elektro.cz](https://svec-elektro.cz).
