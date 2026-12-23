---
title: Update bubble on the Omarchy Store icon
keywords: updates, update, bubble, badge, notification, red number, count, store, apps, omarchy, system, check now, right-click, pacman, battery, metered, offline
summary: A red number on the Omarchy Store icon shows how many updates are waiting; right-click it to see Store, app and Omarchy updates and check each. It never installs anything.
---

# Update bubble on the Omarchy Store icon

When something is waiting, the **Omarchy Store** icon in the dock shows a small red number (99+ if more). When nothing is waiting there is **no bubble at all**: the icon looks like every other icon.

## What is counted

- **Omarchy Store update:** a newer version of the Store app itself.
- **App updates:** only apps you already have. New apps in the store are never counted.
- **Omarchy system updates:** Omarchy's own updates. Turn on "Count all system updates too" in Settings to include every waiting package.

## Right-click the Store icon

You get the three lines, each with its own count (or "up to date") and a **Check now** button. Click a line to see the names. **Check all now** re-checks everything. **Open the Store** opens it.

SnapDock never installs an update for you. For Omarchy system updates it shows what is waiting and you run the updater yourself in a terminal (`omarchy-update`).

## How it works, and what it never does

About 25 seconds after the dock starts, and then every 6 hours, it asks the store for its list and your computer which packages are older. Everything is read-only and needs no password. It never installs, never opens a terminal, never uses root, does not run on battery power or a metered connection, and is off in Light mode. If you are offline or a tool is missing there is simply no bubble.

## Change it

**Settings, Screens & looks:** **Update bubble on the Omarchy Store icon** (on or off), **Count all system updates too**, and **Check for updates every** (1, 6, 12 or 24 hours). The Store icon has to be pinned to the dock.
