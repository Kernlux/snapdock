---
title: SnapDock Bar: one top bar with all your plugins
keywords: bar, top bar, omarchy bar, plugins, replace, double bar, two bars, snapdock bar, glass, clear, solid, tray, clock
summary: SnapDock Bar is a full Omarchy bar plugin: it hosts every plugin you use, so there is one bar and nothing is lost.
---

# SnapDock Bar

Press **Settings > Top bar > Use SnapDock Bar (all my plugins)**. SnapDock makes a bar plugin (`kernlux.snapdock-bar`, kind `bar`) from the bar files of the Omarchy installed on this computer and tells Omarchy to use it (`omarchy bar use`). The plugin runs inside Omarchy's own shell, so Omarchy Store, voxtype, the tray, the clock and any number of other plugins load exactly as on the stock bar, in the places `omarchy bar move` / `put` give them. SnapDock's separate top bar switches itself off, so there are never two bars.

- **Safe:** if the plugin cannot load, Omarchy falls back to its own bar by itself (never none). Back to the built-in bar any time: **Go back to Omarchy's built-in bar** (`omarchy bar reset`). Nothing is deleted, and `shell.json` is saved first (`shell.json.bak-before-snapdock-bar`).
- **After an Omarchy update:** press the first button again (or `snapdock omarchy-bar install`) to make the plugin from the new Omarchy; your layout and plugins stay. `snapdock omarchy-bar status` tells you when that is due.
- **Look:** clear, glass or solid are Omarchy's own bar backgrounds (`omarchy bar background`).
- **Buttons:** the SnapDock minimize / maximize / snap buttons are put on the bar as an ordinary bar widget.
- No hooks, no root, no network. The plugin files are plain QML copied from Omarchy; nothing runs at login.
