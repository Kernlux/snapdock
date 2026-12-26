# Changelog

SnapDock is an independent community project by Kernlux Development Labs, MIT licence. Versions are the package release number
(4.0.0-NN). Nothing here is installed or enabled by the package itself.

## 4.0.0-70 (small fix release)

Fixed
- The window-buttons widget for the Omarchy bar did not load on older Omarchy shells (4.0.x), because they have no `Translations` type.
  It now loads there and shows English tooltips; newer shells still get the translated ones. On an older shell the log shows one
  harmless warning line from the translation fallback.
- Installing the bar plugin copied it into a staging folder inside Omarchy's plugins folder, so Omarchy sometimes loaded the half-copied
  folder and logged errors for a moment. It is now copied next to the plugins folder and moved in with one rename.
- "Update now" restarts the desktop widgets as well as the dock (they run from the same files and kept running the old code).
- The dock's command filter accepted a bare `hl.dsp.exec_cmd(...)` call in its shape check. Nothing could reach it, because every value the
  dock puts into a command is already a checked token, but the filter now refuses `exec_cmd` and `exec_raw` as a second line of defence.
  The same call also exists in 4.0.0-69.

Unchanged: everything from 4.0.0-69 (screens +1 / -1 pixel buttons, new windows never hidden behind others, minimize and restore, the update
button, the Store icon). No new feature, no new permission, no hook, no install script.

## 4.0.0-69

- Settings > Screens: plus-one and minus-one pixel buttons for each screen's position; Alt + arrow keys move one pixel; holding Alt while
  dragging turns edge snapping off.
- A new window that would open hidden under floating or maximized windows is brought forward: with two big windows open the three share the
  screen in thirds; with more it pops up on top, centred.
- The update bubble sits at the bottom-right of a dock icon so the Store logo's notch stays visible.

## 4.0.0-68

- Store icon built from the real logo in the dock's glass finish; top bar widgets as tall as the bar; the bar wears the dock's glass live.
