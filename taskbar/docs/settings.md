# Taskbar settings

[← Taskbar](../README.md)

Right click on the widget opens them. Every option and its default:

## Appearance

| Option | Default |
|---|---|
| Expand the icon with a label on hover | on |
| Label shows: window title / application name | window title |
| Maximum label width | 240 px |
| Highlight background on hover | on |
| Labels in the system accent color | off |
| Label font weight: normal … black | semi-bold |
| Label font size | theme default |
| Readability: off / contrast outline / backdrop behind label / outline and backdrop | contrast outline |
| Outline width / soft edge | 1.4 px / 1.9 px |
| Outline opacity | 82 % |
| Outline color: automatic (opposite of the label) / dark / light / custom | automatic |
| Backdrop opacity | 90 % |
| Show a dot or line for running and active windows | on |
| Indicator color: accent / text color / from the app icon / custom | accent color |
| Contrast outline around indicators | on |
| Show window previews when hovering over tasks | off |
| Hide other windows when hovering over previews | on |
| Show an indicator when a task is playing audio | on |
| Mute task when clicking the indicator | on |
| Audio indicator style: accent color / theme / icon only / outline ring | accent color |
| Audio indicator size: small / normal / large | normal |
| Audio indicator position: top right / top left / bottom right / bottom left | top right |
| Icon size | automatic |
| Spacing between icons: small / normal / large | normal |
| Fill free space on panel, icon alignment start / center / end | off, center |
| Reserve space for expanded labels | on |
| Hide the background of this panel | off |

## Behavior

| Option | Default |
|---|---|
| Group: do not group / by program name | by program name |
| Clicking grouped task: cycles / side by side / textual list | cycles through tasks |
| Sort: manually / alphabetically / by desktop / by activity / by horizontal window position | manually |
| Clicking active task minimizes it | on |
| Middle-clicking: nothing / close / new window / minimize-restore / toggle grouping / to current desktop | opens a new window |
| Scrolling: nothing / cycles through all tasks / cycles through windows of the hovered task | does nothing |
| Skip minimized tasks when scrolling | on |
| Show only tasks from the current desktop / activity / screen, or minimized only | on / on / on / off |
| Unhide an auto-hiding panel when a window wants attention | on |
| New tasks appear to the right / left | right |
| Dragging a task toward the screen center closes it | on |

## Readability

Without a panel background, icons and labels sit directly on the wallpaper or windows, and a label
whose colour is close to the colour behind it disappears. The widget cannot read the pixels behind
it, so it does not guess. Instead it uses the two techniques that docks and desktop icons use:

- **Contrast outline** (default): icon, label and indicator are drawn in one layer through a small
  fragment shader (`package/contents/shaders/outline.frag`). It dilates their silhouette by 1–2 px
  in 16 directions and adds a feathered edge, in the opposite brightness of the label colour (dark
  for light text, light for dark text). This is how desktop icon labels and subtitles stay readable
  on any background. A blurred drop shadow is not enough, because blurring thins it out on light
  backgrounds. Width, soft edge, opacity and colour are adjustable, with a live preview on light,
  dark and colourful backgrounds in the settings. A wide or very opaque outline fills the inside of
  outline-style icons; a heavier label font weight keeps thin text strokes from drowning in it.
- **Backdrop**: a pill in the theme background colour, lifted by a soft drop shadow like a tooltip,
  fades in behind the expanded label. The label always keeps the contrast of your colour scheme.
  Its opacity follows the expansion, so resting icons stay frameless.

After editing the shader, rebuild it with `qsb --qt6 -o outline.frag.qsb outline.frag`
(package `qt6-qtshadertools`).
