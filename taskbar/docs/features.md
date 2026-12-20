# All taskbar features

[← Taskbar](../README.md)

- Icons only. The applet draws no background of its own and can also hide the background of the
  panel it sits in.
- The hovered icon expands to show the **window title** or the **application name** (configurable).
- The motion is continuous across the whole rail, not a per-icon hover:
  - the closest icon wins and stays sticky while you read its label;
  - icons fade out with distance;
  - neighbours are nudged outward by half of the growth.
- **Readable on any wallpaper.** A contrast outline around icons and text, like desktop icon labels,
  a theme-coloured backdrop behind the expanded label, or both, with adjustable strength.
- Full task manager built on the same `TasksModel` as the stock Plasma one:
  - pinned launchers, window grouping and drag-and-drop reordering;
  - sorting manually, alphabetically, by desktop, by activity or by window position;
  - filters for the current desktop, activity and screen, or minimized windows only.
- **Window previews** on hover (optional): live thumbnails of every window of the task. Click a
  thumbnail to switch to the window, close it from the preview, and hovering a preview can
  highlight that window and hide the others.
- **Audio indicator**: a badge on tasks that play sound. Clicking it mutes or unmutes the task.
  The badge follows the system accent color by default; theme circle, icon only and outline ring
  styles, three sizes and four corners are available.
- Indicator on the panel edge side: a short line for the active window, an orange line for a window
  that demands attention, and a dot for running windows. It can be turned off; its colour follows
  the accent, the text colour, the app icon or a custom colour, and its outline can be turned off
  separately.
- **Left click** activates a window. Clicking the active window minimizes it. Clicking a group
  cycles through its windows, shows them side by side (KWin Window View) or shows a list.
- **Middle click**, **scroll wheel** and the order of new tasks are configurable, the same way as in
  the stock task manager.
- **Right click** opens a menu with new instance, pin/unpin, mute, minimize, maximize, close and
  the applet settings.
- **Drag to close**: pull a running task's icon away from the panel toward the screen center. The
  icon's ghost stays under the cursor where it was grabbed, the screen gradually dims, and halfway
  to the center a red cross appears in the middle; releasing then
  closes the window (or every window of a group), releasing earlier cancels it. Can be turned off.
- Dragging files over a task raises its window. Dropping files opens them with that application,
  and dropping a `.desktop` file pins it.
- **Meta+1…9** activates the tasks, and an auto-hiding panel shows up when a window wants attention.
- Respects the Plasma animation speed. With animations disabled, the change is instant.
- The motion uses real frame time, so it runs at the same speed on 60 Hz and 144 Hz screens.

## Fully transparent panel

Enable **Hide the background of this panel** in [Appearance](settings.md#appearance). Only the panel that contains the
widget loses its background, blur and shadow. Other panels are not affected, and turning the option
off brings the background back.

It works by setting the panel containment's `backgroundHints` to `NoBackground`. The Plasma shell
(`Panel.qml`) then skips drawing the panel frame, so no extra widget or theme is needed.
