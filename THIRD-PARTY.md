# Third-party notices

SnapDock is MIT-licensed (see `LICENSE`, Copyright (c) 2026 Kernlux Development Labs). This file lists everything in this repository or package that is
not original SnapDock work, and the outside things SnapDock talks to. Checked against the repository on 24 Dec 2026.

## Code, fonts, sounds, scripts

- **No third-party code is copied into SnapDock.** No fonts, sounds, music, wallpapers, videos or binaries are shipped; SnapDock uses the fonts and
  sounds of your own system.
- **Technique credit:** the dock magnifier (`shell/DockLens.qml`) uses a technique described by *Animated Dock* by Davedes83
  (github.com/Davedes83/animated-dock, MIT): a Gaussian falloff of each icon's distance to the pointer, one easing loop for the whole dock, and a layout
  anchored under the pointer. The file is our own code; nothing was copied from, installed from or bundled with that project.
- **Omarchy's bar:** "SnapDock Bar" is generated on your own computer as a copy of the bar files of the Omarchy you have installed (Omarchy is MIT,
  by DHH and contributors), with one change of the bar background. The copy lives in your `~/.config/omarchy/plugins`, not in this repository.

## Icons

- The icon set in `shell/icons/` and the look previews in `shell/looks/` are SnapDock artwork (Kernlux Development Labs), MIT like the code.
- **Brand marks.** A dock has to show which app an icon opens, so the set contains stylised renditions of these products' marks: ChatGPT, Chrome,
  Chromium, Claude, Copilot, Discord, Gemini, GitHub, Gmail, Google Maps, Grok, Instagram, Netflix, Perplexity, Spotify, Telegram, TikTok, WhatsApp,
  X, YouTube, DeepSeek (and their `web-*` variants). These names, logos and marks belong to their owners. They are used only to identify the app a
  button opens; **the MIT licence does not cover them and no endorsement is implied.** If you redistribute SnapDock and do not want them, delete
  those files from `shell/icons/`; the dock falls back to a letter tile.

## Services SnapDock can contact (not bundled; only while the matching card or widget is on)

Open-Meteo (weather, geocoding), CoinGecko and Yahoo Finance (prices), ESPN and balldontlie (scores), adsb.lol and hexdb.io (flights), 1UP Radio
(1upradio.com: station names and stream addresses; the music belongs to the station), the Omarchy Store (omarchystore.com: TV list, catalogue),
Hugging Face (the optional voice model, only when you press Download), and, if you add the AI fuel gauge or turn on cloud voice or the helper,
the provider you choose (OpenAI, Groq, DeepSeek and others, with your own key). Each service has its own terms; some of these are public endpoints
without a formal API agreement, so check the terms of any you rely on. Price figures in `bin/sd-prices.json` are facts taken from each vendor's public
pricing page.

## Programs SnapDock can drive (not bundled; installed by you)

Quickshell (LGPL-3.0), Hyprland (BSD-3-Clause), Omarchy (MIT), lan-mouse (GPL-3.0), whisper.cpp (MIT), mpv (GPL-2.0+/LGPL-2.1+), yt-dlp (Unlicense),
grim and slurp (MIT), wl-clipboard (GPL-3.0), ImageMagick (ImageMagick licence), Ollama (MIT). SnapDock runs them as separate programs; none of their code is
part of this package.
