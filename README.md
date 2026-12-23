# SnapDock

A dock, window snapping and an optional top bar for Hyprland on Arch Linux and Omarchy. By Kernlux Development Labs.

**Status: in testing.** It runs daily on our own machines. It is a young project: expect rough edges, and tell us about them.

## Install (one line)

This downloads the package, checks its checksum, and only then installs it. `sudo` asks for **your** password in your own terminal; nothing is installed in the background.

```
cd ~ && curl -fLO https://codeberg.org/kernlux/snapdock/releases/download/v4.0.0-53/snapdock-4.0.0-53-any.pkg.tar.zst && echo "dc7749f53ab7ed286266cf16b3866a7b78cbd8bd777cb3213dd8f16fbe2e3ca2  snapdock-4.0.0-53-any.pkg.tar.zst" | sha256sum -c - && sudo pacman -U snapdock-4.0.0-53-any.pkg.tar.zst && systemctl --user enable --now snapdock.service
```

The last part starts SnapDock and lets it start with your session; leave it off the line if you only want to install.

Installing replaces an older SnapDock and restarts the dock for a few seconds. Your settings (`~/.config/snapdock`) are kept.

## What you get

- A dock with five looks (Classic, Glass A, B, C and WAVE, plus Glass D and Neon ring under "More looks"), a picker with previews in Settings, and menus that stay narrow and wrap long words.
- Window snapping: halves, thirds, quarters, a layout picker, drag to an edge, keyboard route (`snapdock win left` and others), minimize, maximize and restore for any window.
- Cards and tools: nine clock faces, weather, radio, TV, notes, screenshots, search, updates badge.
- An optional SnapDock top bar. It is **off** by default and never hides the Omarchy bar unless you switch that on.
- An optional Omarchy bar widget with minimize, maximize and snap buttons, so they sit next to your other Omarchy plugins:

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

Real-hardware CPU use of the glass looks, behaviour across suspend and monitor unplug on every setup, and translations (the interface is English only for now). We do not claim it is free of vulnerabilities; the guide `guide/security.md` explains what is protected and how it was tested. Please report problems at info@omarchystore.com.

## Licence

Free to use on any number of computers. You may not sell it, publish modified copies or include it in another product without written permission. See `LICENSE`.
