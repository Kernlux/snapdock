---
title: Light mode for older computers
keywords: lite, light mode, old computer, slow, weak graphics, low memory, animations, force on, force off, battery
summary: A plainer, lighter look that SnapDock turns on by itself for weak computers; you can force it on or off.
---

# Light mode

Light mode makes SnapDock use less of the computer.

## What changes
- All animations stop, including the dock wave.
- Icons are drawn flat (no blinking or zoom on hover).
- The weather (every 20 minutes) and fuel gauge (every 2 minutes) stop refreshing by themselves. The weather updates at start or when you right-click the clock and choose **Refresh the weather**. The fuel gauge updates when you open its card.

Nothing else is removed.

## When it turns on by itself
At start, SnapDock checks the computer once (nothing is sent anywhere). It chooses light mode if any of these is true:
- the screen is drawn by the processor instead of a graphics chip;
- the graphics chip reports under 512 MB of its own memory;
- there is under 2 GB of memory;
- there is only one processor core.

## Check it, or force it
1. Click the gear (**Settings**), open **Screens & looks**.
2. Under **Light mode** choose **Automatic**, **On** or **Off**. The line beneath says whether it is on and why.
3. **Animations** is a separate switch, handy on a normal computer.

From a terminal: `snapdock set lite '"on"'` (or `'"off"'`, `'"auto"'`).

## Limits
SnapDock still needs the Hyprland desktop, which needs real 3D graphics. A very old computer that can't run Hyprland can't run SnapDock.
