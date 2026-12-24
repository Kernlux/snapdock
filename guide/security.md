---
title: Security and privacy
keywords: security, privacy, network, internet, root, sudo, hooks, telemetry, weather, radio, fuel, voice, data leaves
summary: What SnapDock never does, and exactly when something leaves your computer.
---

# Security and privacy

## What SnapDock never does
- It runs as you. It never uses **root** by itself. The one exception is the update window you open yourself (Settings, top row: "Update now"): it shows every step in a visible terminal, checks the download's sha256 before anything is installed, and then `sudo pacman -U` asks for YOUR password. Nothing is checked or downloaded until you press the button. Commands for anything else that needs root are printed for you to run.
- It has **no hooks**: no install or removal scripts that run by themselves.
- It never installs software in the background.
- It never downloads and runs code. The one download, the voice model, is data, checked first.
- It collects no usage statistics.
- It is capped at 400 processes and 1.5 GB of memory.

## What leaves the computer, and when
| What | When | Goes to |
|---|---|---|
| Weather | At start, then every 20 minutes (not in light mode), if a place is saved | open-meteo.com: your saved coordinates |
| Fuel gauge | At start, when its card opens or Refresh is pressed, and every 2 minutes unless light mode | api.deepseek.com, only if a DeepSeek key is on this computer; all else is read from local files |
| Radio | When you play or open it | 1upradio.com, a fallback copy on github.io, and YouTube audio |
| Live TV card (opened with `snapdock card tv`; no dock icon) | Only when you press Update or play a channel | omarchystore.com lists; the channel's own stream |
| Web shortcuts | When you click one | Your browser contacts that site |
| Search with AI | Only if you turn on "Understand what I describe" | The AI provider your Hermes tool uses |
| Voice model | Only when you press Download | huggingface.co |

Voice listening, notes, alarms, wallpapers, screenshots and recordings stay on your computer. There is no cloud voice in this build.

The fuel gauge has no on/off switch; without a DeepSeek key it makes no request.
