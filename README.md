# SnapDock

A dock, window snapping and an optional top bar for Hyprland on Arch Linux and Omarchy. By Kernlux Development Labs.

**Status: in testing.** It runs daily on our own machines. It is a young project: expect rough edges, and tell us about them.

## Install (one line)

This downloads the package, checks its checksum, and only then installs it. `sudo` asks for **your** password in your own terminal; nothing is installed in the background.

```
cd ~ && curl -fLO https://codeberg.org/kernlux/snapdock/releases/download/v4.0.0-63/snapdock-4.0.0-63-any.pkg.tar.zst && echo "e51373370410c396ba44c6d7ca95b99b9aba79764da864bab261f57f3e6b6f0f  snapdock-4.0.0-63-any.pkg.tar.zst" | sha256sum -c - && sudo pacman -U snapdock-4.0.0-63-any.pkg.tar.zst && systemctl --user enable --now snapdock.service
```

The last part starts SnapDock and lets it start with your session; leave it off the line if you only want to install.

Installing replaces an older SnapDock and restarts the dock for a few seconds. Your settings (`~/.config/snapdock`) are kept.

## What you get

- A dock with five looks (Classic, Glass A, B, C and WAVE, plus Glass D and Neon ring under "More looks"), a picker with previews in Settings, and menus that stay narrow and wrap long words. The clock and the weather are two separate dock items.
- A window handle on every window: minimize, maximize, close and snap, drag it to an edge or between the bars to snap, a layout picker, thirds and quarters, and keys (`Ctrl+Alt+<digit>` to snap).
- Send a window to workspace N: `Ctrl+Super+Shift+<N>`, or drag a window by its handle and drop it on a number that appears in the middle of each screen. Nothing in your Hyprland config is edited; the keys are registered while SnapDock runs.
- Cards and tools: nine clock faces, weather, radio, TV, notes, screenshots, search, updates badge, screensavers and a themes card that only uses Omarchy's own `omarchy-theme-set`.
- 33 interface languages, picked in Settings (machine-translated, not yet reviewed by native speakers).
- Top bar: **SnapDock Bar** is an Omarchy bar plugin made from your own Omarchy's bar files, so every bar plugin you use keeps loading. It wears one of three SnapDock looks. Turn it on in Settings > Top bar, or with `snapdock omarchy-bar install`; go back with `snapdock omarchy-bar remove`. If it ever fails to load, Omarchy falls back to its own bar.
- An optional Omarchy bar widget with minimize, maximize and snap buttons:

```
snapdock omarchy-widgets install
```

Remove it again with `snapdock omarchy-widgets remove`.

## What it does not do

- No root helper, no pacman hook, no systemd system service, no install script: the package contains none (check with `pacman -Qi snapdock` and `tar -tf` on the package).
- No remote code and no listener on the network. Anything that talks to the internet (weather, radio, prices) is documented in `guide/` and can be switched off.
- Window titles, app names and anything else that comes from outside are drawn as plain text and are never run as commands.

## Requirements

Hyprland with Quickshell. Developed and tested on Hyprland 0.5x with a Lua config. Which older graphics cards work was not tested: if Hyprland starts on your machine, check the dock; it switches to a light mode by itself on weak graphics.

## Going back

```
sudo pacman -Rns snapdock
```

## Build it yourself

```
git clone https://codeberg.org/kernlux/snapdock
cd snapdock && ./build-pkg.sh
```

The package lands in `dist/`.

## Not checked

Real-hardware CPU use of the glass looks, behaviour across suspend and monitor unplug on every setup, SnapDock Bar on Omarchy versions other than the one it was made on (after an Omarchy update run `snapdock omarchy-bar install` again), and the translations (machine-made, five of 33 checked by eye). We do not claim it is free of vulnerabilities; the guide `guide/security.md` explains what is protected and how it was tested. Please report problems at info@omarchystore.com.

## Licence

Free to use on any number of computers. You may not sell it, publish modified copies or include it in another product without written permission. See `LICENSE`.
