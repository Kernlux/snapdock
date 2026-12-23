---
title: Troubleshooting
keywords: problem, fix, dock missing, frozen, blank card, radio silent, screenshot hangs, log, status, stop, start, restart
summary: What to try when the dock is missing, frozen, or a card or feature does not work.
---

# Troubleshooting

## Where the log is
`~/.local/state/snapdock/snapdock.log`. Settings, **About**, **Open the log folder** opens that folder. Radio and screenshots keep `radio.log` and `sd-shot.log` in the same folder. Look at the end of the file for the newest lines.

## Dock missing
1. In a terminal: `snapdock status`. "stopped" means it isn't running; run `snapdock start`.
2. Running but not on one screen? The dock may be switched off there. Right-click an app icon on a screen that has a dock and choose **Show dock on ...**. Or `snapdock card settings`, **Monitors & dock**.
3. Want it back at every login? `snapdock enable`.

## The dock froze
1. `snapdock stop`. It asks SnapDock to quit, waits about 5 seconds, then forces it, so it can't hang.
2. `snapdock start`.
Your settings and notes are kept.

## A card is blank or empty
- **Weather shows "--":** no place is saved yet (see "Clock, weather and other cards") or you have never been online.
- **Fuel gauge "no data":** that account has no usage record on this computer.
- Any other: close and reopen it, then check the log for a line naming it.

## Radio is silent
Press **Play**; it never starts alone. Check the speaker button isn't muted, you are online, and **mpv** and **yt-dlp** are installed (the card says if not).

## Screenshot hangs on a sleeping screen
SnapDock wakes the screen first and gives up after 12 seconds with an error. Move the mouse, try again, then read `sd-shot.log`.

## Still stuck
`snapdock stop`, then `snapdock start`. 
