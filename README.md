# SnapDock

A dock, window snapping and an optional top bar for Hyprland on Arch Linux and Omarchy. By Kernlux Development Labs.

**Status: in testing.** It runs daily on our own machines. It is a young project: expect rough edges, and tell us about them (info@omarchystore.com).

**License: MIT** (SPDX `MIT`), Copyright (c) 2026 Kernlux Development Labs.

![The SnapDock label, pinned apps and dock tools on the Omarchy bar](screenshots/bar.png)

![The SnapDock dock](screenshots/dock.png)

## Install (one line)

This downloads the package, checks its checksum, installs it with your own `sudo` password in your own terminal, and starts SnapDock. Nothing is installed in the background.

```
cd ~ && curl -fLO https://codeberg.org/kernlux/snapdock/releases/download/v4.0.0-70/snapdock-4.0.0-70-any.pkg.tar.zst && echo "4f6612527a765f7829953b9ac6ad08c2b36b78de59727d7050b50c1d543738e9  snapdock-4.0.0-70-any.pkg.tar.zst" | sha256sum -c - && sudo pacman -U snapdock-4.0.0-70-any.pkg.tar.zst && systemctl --user enable --now snapdock.service
```

Installing replaces an older SnapDock and restarts the dock for a few seconds. Your settings (`~/.config/snapdock`) are kept.

## Updating

Open SnapDock Settings: the top row reads `SnapDock <version>` with a **Check for update** button. Nothing is checked until you press it. If there is a newer version the button says **Update to version X**; pressing it opens a visible terminal that shows every step, checks the download's sha256 before anything is installed, and lets `sudo pacman -U` ask for your password. Then the dock restarts itself. The check reads one small file (version number and sha256, 4 KiB at most) from this repository; it never downloads or runs code by itself.

## What you get

- A dock with five looks (Classic, Glass A, B, C and WAVE, plus Glass D and Neon ring under "More looks"), a picker with previews in Settings, nine clock faces, weather, radio, TV, notes, screenshots, search, screensavers and a themes card that only uses Omarchy's own `omarchy-theme-set`.
- A window handle on every window: minimize, maximize, close and snap, drag it to an edge to snap, a layout picker, thirds and quarters, and keys (`Ctrl+Alt+<digit>` to snap).
- Send a window to workspace N: `Ctrl+Super+Shift+<N>`, or drag a window by its handle and drop it on a number (shown in the middle of each screen and in the top corner while you drag). Nothing in your Hyprland config is edited; the keys are registered while SnapDock runs.
- **SnapDock Bar**: an Omarchy bar plugin made from your own Omarchy's bar files, so every bar plugin you use keeps loading, wearing one of three SnapDock looks. Press **Use SnapDock Bar** in Settings > Top bar (the box reads back from Omarchy's shell whether it is really loaded, and shows the result or the error). **Back to Omarchy's bar** switches back. Command line: `snapdock omarchy-bar install` / `remove`.
- Three small Omarchy bar-widget plugins (in `omarchy-plugins/`, installed by the bar button, usable on the stock bar too): window buttons, the SnapDock label with your pinned apps and dock tools, and a clock face. Plugins you add with `omarchy plugin add` appear on SnapDock Bar like on the stock bar.
- 32 interface languages besides English, picked in Settings (machine-translated, not reviewed by native speakers).

## What it does not do

- No root helper, no pacman hook, no systemd system service, no install script: the package contains none (check with `pacman -Qip` and `tar -tf` on the package).
- SnapDock never runs as root by itself. The only root step is the `sudo pacman -U` you start in the visible update window or the install line above, with your own password.
- No remote code and no listener on the network. Anything that talks to the internet (weather, radio, prices, update check) is documented in `guide/` and can be switched off.
- Window titles, app names and anything else that comes from outside are drawn as plain text and are never run as commands.

## Things to know

- The optional **AI fuel gauge** asks your AI provider how much of your allowance is left. It looks for your provider key in your environment, then in `~/.hermes/.env` and the Hermes auth store if you use Hermes Agent. It never prints or stores the key, and does nothing until you add the gauge. Skip it if you do not want that.
- Weather, radio, TV and scores contact public services only while their card or widget is on.

## Known limits: not proven yet

- The top-bar plugin was made and tested on Omarchy 4.0.0.alpha. After an Omarchy update, press Refresh SnapDock Bar in Settings. What Omarchy does if the SnapDock Bar plugin fails to load was **not tested**; `snapdock omarchy-bar remove` gives you the stock bar back.
- The sha256 in the update file comes from this same project page: it catches a damaged or swapped download, it does not replace trust in the page. The full update (install and restart on a real machine) has been tested in a lab with stand-ins for `sudo`; the final `pacman -U` step runs the same way as the install line.
- Real-hardware CPU use of the glass looks, behaviour across suspend and monitor unplug on every setup, and older graphics cards were not tested. On weak graphics the dock switches to a light mode by itself.
- Translations are machine-made. The tooltips of the bar strip are English only.
- Not built yet: hover previews, auto-hide, badges, a task manager, a first-run tour, backup/restore, the layout and world-clock editors, the scores/prices scroller in the bar.
- We do not claim it is free of vulnerabilities; `guide/security.md` explains what is protected and how it was tested.

## Requirements

Hyprland with Quickshell. Developed and tested on Hyprland 0.5x with a Lua config.

## Going back

```
sudo pacman -Rns snapdock
```

## Build it yourself

```
git clone https://codeberg.org/kernlux/snapdock
cd snapdock && bash build-pkg.sh
```

The package lands in `dist/`.

## License

MIT (SPDX: `MIT`), Copyright (c) 2026 Kernlux Development Labs. See [`LICENSE`](LICENSE). Credits for the lens technique, the brand-mark icons (which the MIT license does not cover) and the services and programs SnapDock talks to are in [`THIRD-PARTY.md`](THIRD-PARTY.md).

Developer: Kernlux Development Labs.
