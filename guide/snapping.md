---
title: Snapping windows
keywords: snap, halves, thirds, quarters, maximize, layout, monitor, drag, picker, assist, zones, top bar
summary: Put windows into halves, thirds, quarters or your own layout, then fill the empty spots.
---

# Snapping windows

**Every window has a slim handle** (a small bar with three dots) in the middle of its top edge. Point at it for minimize, maximize / restore, layouts and close; drag it to move the window and snap at the edges and corners (let go to snap); double-click it to maximize / restore; right-click for the window menu. Keys: Ctrl+Alt+1, 2, 3 = thirds, 4 / 5 = left / right half, 6 = top half, B = bottom half, 7 / 8 / 9 / 0 = corners, M = maximize / restore, N = minimize. A key that is already bound is never taken over. Snapped and maximized windows fill the area between the top bar and the dock.

Snapping resizes a window to fit part of the screen. Snapped windows stay clear of the dock and can still be moved.

## Pick a layout (Snap layouts)

1. Click the window you want to place.
2. Rest the pointer on the thin bar at the top-centre of the screen, or click the **Snap layouts** icon on the dock.
3. Click a spot in a layout (Halves, Thirds, Quarters, Main + stack, Top + bottom, Full and more).

## Fill the other spots (Snap assist)

After step 3, your other open windows on that desktop are offered for each empty spot. Click one to place it, or click **Skip**. The picker closes when you finish, or shortly after the pointer leaves it.

## Drag it, like Windows

Drag a window to the top of a screen: a layout panel drops down. Drop on a spot, then choose which of your other windows fills the rest. See "Drag a window to the edge".

## Quick ways

- **Double-click the top-centre bar:** the active window fills the screen. Double-click again to put it back.
- **Right-click an app icon:** use the snap buttons (left, right, top, bottom, maximize, restore).
- **A new window pairs automatically:** if one big window is open and you start another app, they share the screen left and right. Turn this off in Settings, "New window joins the one on screen", or right-click the Snap layouts icon.

## Your own layouts

Click the **Custom layouts** icon (fifth on the left group). Pick 1 to 4 columns, 2×2, 2 rows, 3 rows or "main+2", or draw boxes with the pencil. Click a box to snap the active window into it, or click the ▦ button to fill boxes with your open windows. Layouts are saved per screen.

## Not built
SnapDock itself adds no keyboard shortcuts for snapping, and has no "arrange all windows" command.

## Send a window to another workspace

- **Keys:** Super+Shift+N is Omarchy's own and keeps working. **Ctrl+Super+Shift+N** does the same (N = 1 to 9, 0 = workspace 10) and is set up by SnapDock at run time, with no change to any Hyprland file. Each screen has its own workspaces 1 to 10; the key acts on the screen the window is on. It follows the window by default; `snapdock`'s setting `sendFollow` = false keeps you where you are.
- **Drag:** while you drag a window (by its handle, with Super+drag, or by an app's own title bar) a strip of numbers 1 to 10 shows in the middle of every screen. Let go over a number and the window moves to that workspace of that screen. Hold Shift while letting go to go there with it.
