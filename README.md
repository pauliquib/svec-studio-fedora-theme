# Svec Studio Fedora theme

A set of tools for the look of Fedora with KDE Plasma 6. Each part is independent and can be
installed on its own. The taskbar also has a [version for Windows 11](taskbar/windows).

| Folder | What it is | Install |
|---|---|---|
| [`colors/`](colors) | **Panel & Window Colours**: a native System Settings module for panel, title bar, border, shadow and saved colour themes, with a live preview | `cd colors && ./install.sh` |
| [`icons/`](icons) | **Outline Icons**: an outline icon pack in Accent, White and Black variants | see [`icons/README.md`](icons/README.md) |
| [`search-bar/`](search-bar) | **Plasma Search Bar**: a VS Code–style command palette in the KDE panel, with live KRunner results and prefix modes | `cd search-bar && ./install.sh` |
| [`taskbar/`](taskbar) | **Expanding Icons Task Manager**: an icon-only task manager whose icons expand into a label on hover | `cd taskbar && ./install.sh` |
| [`taskbar/windows/`](taskbar/windows) | **Svec Studio Taskbar for Windows 11**: the same expanding icons as a separate bar on every monitor | see [`taskbar/windows/README.md`](taskbar/windows/README.md) |

Each part was developed in this repository. Its history was imported from the earlier separate projects.

## License

Each folder has its own `LICENSE`.
