---
title: Voice search and the Help helper
keywords: voice, microphone, speak, whisper, speech, offline, cloud, help, helper, model download, privacy
summary: Optional hold-to-talk voice search, on your computer or (only if you agree) in the cloud, and an optional Help helper that answers only from this guide.
---

# Voice search and the Help helper

## Voice search (built, optional, off by default)
You talk, SnapDock types the words into Search. It runs **on your own computer**; no sound is sent anywhere.

1. Open **Settings**, **Screens & looks**. "Voice search is not available here" lists why (no microphone, under 4 GB memory, or an older processor). The microphone button stays hidden then, and until steps 2 and 3 are done.
2. In a terminal, install the speech engine once: `sudo pacman -S whisper-cpp` (SnapDock only prints this).
3. Switch **Voice search** on, then press **Download the speech model** (74 MB, checked against its published checksums before it is used).
4. Open Search. A microphone button appears beside the box. **Hold** it, speak, let go. Up to 10 seconds are heard; English only.

The engine runs only while you hold the button. The recording is a private temporary file, deleted straight after.

## Cloud voice (optional, only if you agree)
If your computer is too slow to understand speech itself, SnapDock **offers** the cloud once, in plain words: "Your computer is too slow for private on-device voice. Send your voice to Groq instead? Your audio leaves this machine." You answer **Yes**, **No** or **Use typing only**, and it remembers.

- It also needs **your own key**. Make a free key on the provider's website and paste it in **Settings, Voice key**. SnapDock ships with no key.
- Only a short recording (up to 12 seconds) is sent, only while you hold the microphone, over a secure connection, once. It is never retried.
- While the microphone is open, a line says where your voice is going. **Esc** cancels: nothing is kept and nothing is sent.
- No key yet? The microphone says "add a voice key or use typing". Offline? It uses the on-computer engine if you set it up; otherwise the button hides.
- Change your mind any time in **Settings, Voice engine**: On this computer, Cloud, Both, or Typing only.

## Help helper (optional, off by default)
In the **Help** card you can type a question, or hold the microphone to say it. The helper answers **only from these articles**. If it cannot, it says so and shows the closest article. It can only show you text: it never runs anything, changes a setting or opens a link by itself.

1. Open **Settings** and switch on **Help helper (AI)**.
2. Under **Helper key**, pick a provider and paste **your own key**, or pick **Ollama (this computer)** which needs no key and sends nothing anywhere.
3. Ask. For a cloud provider, SnapDock first shows exactly what would be sent (your question and a few paragraphs of this guide, nothing else) and who gets it, and waits for you to press **Send**. Every time.

Offline, or no key? You simply get the closest guide article. Searching the guide always works and sends nothing.
