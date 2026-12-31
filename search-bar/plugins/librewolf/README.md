# LibreWolf plugin for the Search Bar

Part of the [Search Bar](../../README.md) in the [Svec Studio Fedora theme](../../../README.md).

The panel already has a search field, so the browser does not need a second one. The tabs move into the
place of the address bar and the separate tab row disappears.

![LibreWolf with the tabs in place of the address bar](screenshot.png)

- While a LibreWolf window is active, the Search Bar **on the same screen** works as its address bar: the
  magnifier turns into the icon of the search engine, **Enter** searches or opens the typed address in a new tab.
- **Ctrl+K** opens the Search Bar on the screen with the active LibreWolf window.
- **Ctrl+L** temporarily shows the original address bar in place of the tabs, for example to check or copy the
  address of the page. It is not visible otherwise.

## Installation

Needs the [Search Bar](../../README.md#installation) 3.1 or newer. Tested with LibreWolf 162 on Plasma 6.8.

```bash
./install.sh                # default profile; --profile <folder> for another one
./install.sh --uninstall
```

Restart LibreWolf afterwards. The script copies `chrome/userChrome.css` into the profile and allows custom
styles in `user.js`; it does not overwrite a `userChrome.css` of your own.

## Settings

The widget part works without this plugin too: *Configure Search Bar… → General → Active browser* turns it on
or off and sets the search engine (Google by default; the name must be in the list on the *Modes* page). One letter picks another engine: `w prague` searches Wikipedia.

The layout does not apply while customizing toolbars, in pop-up windows and with vertical tabs.
