---
title: Web shortcuts
keywords: web, shortcut, website, youtube, chatgpt, gemini, browser, add, remove, icon, url
summary: Dock icons that open a website in your normal browser, and how to add or remove one.
---

# Web shortcuts

A web shortcut is a dock icon that opens a website. It opens in your **real browser** (your default browser if it is a normal one, otherwise Chrome, Chromium, Firefox or Brave, whichever SnapDock finds first). Only addresses starting with http:// or https:// are accepted.

## Use one
Click the icon. Your browser opens that page. There is no "app window" for it and no blue dot.

## Icons you get
Sites such as YouTube, Instagram, TikTok, X, Discord, Claude, Gemini, Gmail, DeepSeek, GitHub, ChatGPT, Spotify, Netflix, WhatsApp, Perplexity and Google Maps have their own picture. Any other site gets a round badge with its first letter.

## Add or remove one
There is no picker screen in 4.0. Use a terminal (replace the name and address):

1. To add: `/usr/share/snapdock/bin/sd-settings web-add "My site" https://example.com`
2. To remove: `/usr/share/snapdock/bin/sd-settings web-rm web:example.com`

The new icon appears in a moment. The id is "web:" plus the site name, e.g. web:www.youtube.com. The star in an icon's right-click menu does not remove a web shortcut.

If you used SnapDock 3.x, your earlier shortcuts (YouTube, Instagram, TikTok, X, Discord, Claude, Gemini, DeepSeek, Gmail) are copied across once.

## Why not the system opener?
Opening through the system's generic link opener once started endless copies of itself on one computer. SnapDock starts the browser directly instead.
