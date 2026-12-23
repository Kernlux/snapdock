---
title: Settings
keywords: settings, gear, icon size, animations, clock face, 24-hour, search settings, monitors, log folder, week start
summary: Where to change the dock's look and behaviour, and what each section holds.
---

# Settings

Click the **gear** icon at the right of the dock. A search box at the top filters every setting (try "screensaver", "portrait", "24-hour"). Click a section title to open it. Changes apply at once.

## Sections
- **Screens & looks:** shortcuts to Wallpapers, Screensavers, Rabbit Ears and Radio; **Animations** (turn off for older graphics); **Dock wave** (Off, Subtle, Normal, Strong); **Light mode** (Automatic / On / Off); **Voice search**, **Voice engine**, **Voice key**, a speed test and the speech-model download; **Help & guide**, **Help helper (AI)** and **Helper key**.
- **Monitors & dock:** dock on or off per screen; **Clock face**; **Icon size** (Small, Medium, Large). Icons also shrink to fit a screen.
- **Snapping & layouts:** **Layout panel when dragging**; **Snap assist**; **Window controls** (the pill on each window and dragging to an edge); "New window joins the one on screen"; Snap layouts; Custom layouts.
- **Share mouse & keyboard:** opens that card.
- **Clock & weather:** **24-hour clock**; shortcuts to the clock, calendar and fuel gauge.
- **Search & privacy:** "Understand what I describe" (off).
- **About:** version note and **Open the log folder**.

## Where settings are kept
In `~/.config/snapdock/settings.json`, written only by a small helper, safely, so two changes can't clash. It also opens from a terminal: `snapdock card settings`.

## Reset or remove
Deleting that file puts everything back to defaults. `snapdock uninstall` stops SnapDock and prints the command to remove the package; it keeps your settings.

## Not built
No auto-hide, no dock lock, no backup/restore, no first-run tour, no badge counts on app icons.
