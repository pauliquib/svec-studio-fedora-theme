# Svec Studio Fedora theme

Four small tools that give KDE Plasma 6 a calmer, consistent look. Each one works on its own, so
install only what you like. The taskbar also runs on [Windows 11](taskbar/windows/README.md).

![Taskbar: the hovered icon expands into a label with the window title](taskbar/docs/screenshots/hover-label.png)

| | What it does |
|---|---|
| [**Taskbar**](taskbar/README.md) | Icons without labels. The one you point at grows into a pill with the window title. |
| [**Search bar**](search-bar/README.md) | A command palette in the panel: apps, files, commands, web and system actions. Opens with `Ctrl+K`. Optional [LibreWolf plugin](search-bar/plugins/librewolf/README.md): tabs instead of a second search bar. |
| [**Colours**](colors/README.md) | Panel, title bar, border and accent colours on one System Settings page, with a live preview. |
| [**Icons**](icons/README.md) | Outline icons for the whole system, in the accent colour, white or black. |

![Search bar in the Plasma panel](search-bar/docs/screenshots/dark-theme.png)

| Colours | Icons |
|:---:|:---:|
| <img src="colors/docs/screenshots/panel-window-colours.png" width="420" alt="Panel &amp; Window Colours in System Settings"> | <img src="icons/screenshots/screenshots-accent.png" width="420" alt="Overview of the outline icons"> |

## Install

```sh
git clone https://github.com/pauliquib/svec-studio-fedora-theme.git
cd svec-studio-fedora-theme

(cd taskbar && ./install.sh)       # then add "Expanding Icons Task Manager" to a panel
(cd search-bar && ./install.sh)    # then add the search bar to a panel
(cd search-bar/plugins/librewolf && ./install.sh)    # optional, for LibreWolf
(cd colors && ./install.sh)        # needs build packages, see colors/README.md
mkdir -p ~/.local/share/icons && cp -r icons/themes/SvecStudio-* ~/.local/share/icons/
```

Run only the lines you want. Settings, updates and removal are described in the README of each part.
For Windows 11, follow the [Windows README](taskbar/windows/README.md).

## License

The icons are under [MIT](icons/LICENSE), everything else is GPL-2.0-or-later.
