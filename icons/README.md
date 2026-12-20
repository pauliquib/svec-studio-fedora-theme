# Svec Studio Icons

Part of [Svec Studio Fedora theme](../README.md).

Outline icons for KDE Plasma in the style of [Svec Studio](https://github.com/pauliquib/svec-studio). The pack covers
**every icon name in Breeze** (over 7,100), so the whole system changes, including the system tray, applets and
settings pages. No colourful Breeze icon is left behind.

| Accent | White | Black |
|---|---|---|
| ![Accent](screenshots/screenshots-accent.png) | ![White](screenshots/screenshots-white-on-dark.png) | ![Black](screenshots/screenshots-black-on-light.png) |

| Theme | Colour |
|---|---|
| `SvecStudio-Accent` | follows the **accent colour** of the system (outside KDE a fixed `#3daee9`) |
| `SvecStudio-White` | always white |
| `SvecStudio-Black` | always black |

## Installation

```bash
mkdir -p ~/.local/share/icons
cp -r themes/SvecStudio-* ~/.local/share/icons/
```

Turn it on in **System Settings → Colors & Themes → Icons → Outline Icons (Accent / White / Black)**, or:

```bash
kwriteconfig6 --file kdeglobals --group Icons --key Theme SvecStudio-Accent
systemctl --user restart plasma-plasmashell.service
```

An application whose `.desktop` file has `Icon=/absolute/path.png` ignores the theme. Copy the file to
`~/.local/share/applications/` and replace the path with an icon name.

## Changing the icons

1. Add or edit an SVG in `src/`; the file name is the icon name (`svec-<name>.svg`). The icons use
   `viewBox="0 0 24 24"`, `stroke="currentColor"` and `stroke-width="1.75"`.
2. For a standard freedesktop name, add a line to `FDO_MAP` in `build.py`.
3. Run `python3 build.py --install`. It generates `themes/` (about 8,600 icons per variant) and installs them.

How `build.py` fills the gaps:

- It reads the installed Breeze from `/usr/share/icons/breeze`. A name missing in the pack gets the closest glyph
  (`RULES` and `CTX_FALLBACK`). Without Breeze this step is skipped.
- Batteries, UPS, `osd-*` and similar icons are drawn by the script itself.
- `svec-studio`, `cz.svec.Studio` and `start-here*` use a neutral outline "S" (`src/svec-studio.svg`).
- The Accent variant is recoloured the same way as Breeze: `ColorScheme-Accent` and `FollowsColorScheme=true`.

## Credits and license

Some glyphs are based on [Tabler Icons](https://tabler.io/icons) (MIT) and the icons of Svec Studio.

MIT, see [LICENSE](LICENSE).
