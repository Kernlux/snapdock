---
title: Share your mouse and keyboard
keywords: lan mouse, share, mouse, keyboard, two computers, fingerprint, pairing, edge, left, right, firewall, ufw, autostart
summary: Use one mouse and keyboard across two computers on your network, paired safely with a fingerprint.
---

# Share your mouse and keyboard

Move the pointer off the edge of one computer and onto the other. This uses a free program called **Lan Mouse**, which SnapDock never installs or starts for you. Sharing is **off** until you switch it on.

## Before you start
1. Install Lan Mouse on both computers: `sudo pacman -S lan-mouse` (you type it; SnapDock only shows it).
2. Start it on each: `lan-mouse --capture-backend layer-shell daemon` ("daemon" just means a program that waits quietly in the background). SnapDock does not start it for you.

## Pair the computers (both sides must agree)
1. Click the **share mouse & keyboard** icon, then **Add a computer**.
2. The card shows **this computer's fingerprint** (a long code that proves it is you). Give it to the other computer.
3. On the other computer, run the one line the card shows (`lan-mouse cli authorize-key ...`).
4. Back here, type a name, the other computer's IP address and **its** fingerprint, and pick which edge it sits on: left, right, top or bottom.
5. Click **Add this computer**, then flip its switch **on** when the other side is ready.

A green dot means connected; amber means waiting. If you use the ufw firewall, the card prints the `sudo ufw allow ...` line for each side; you run it.

## Things to know
- Only edge positions exist. There is **no height offset**, so the pointer crosses at the same height.
- Snapping stays per computer.
- **Take the mouse back** switches everything off. If stuck on the other screen, press **Ctrl+Shift+Super+Alt** together.
- "Start Lan Mouse when I log in" is an optional switch; it is off until you turn it on.
