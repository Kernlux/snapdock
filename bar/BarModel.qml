// The data every look shares: time, sound, network, bluetooth, battery. One copy for all screens and all looks, so switching a look
// never starts or stops a service. It reads only; the one thing it can write is the volume / mute of the default speaker (the user's click).
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower

Item {
  id: m
  property bool clock24h: false
  property bool menuMotion: false      // the power menu slides out of the bar (Settings > Menus slide out; off with Animations off / Light mode)
  property bool barVisible: true       // set by the bar window: the slow network poll only runs while a bar is on screen

  // ---- what the bar can start (fixed programs only; an app id is never run as a command, it is only handed to sd-launch as a desktop id)
  property var apps: []
  function launchApp(id) { if (/^[A-Za-z0-9][A-Za-z0-9._:@+-]{0,119}$/.test(id) && id.indexOf("..") < 0) Quickshell.execDetached([Quickshell.shellDir + "/../bin/sd-launch", id]) }
  function openMenu() { Quickshell.execDetached(["omarchy-menu"]) }

  // ---- time
  SystemClock { id: sc; precision: SystemClock.Minutes }
  readonly property var now: sc.date
  function pad(n) { return (n < 10 ? "0" : "") + n }
  readonly property string timeText: {
    var d = now, h = d.getHours()
    if (clock24h) return pad(h) + ":" + pad(d.getMinutes())
    return (h % 12 === 0 ? 12 : h % 12) + ":" + pad(d.getMinutes()) + (h < 12 ? " AM" : " PM")
  }
  readonly property string timeShort: {
    var d = now, h = d.getHours()
    if (clock24h) return pad(h) + ":" + pad(d.getMinutes())
    return (h % 12 === 0 ? 12 : h % 12) + ":" + pad(d.getMinutes())
  }
  readonly property var dayNames: ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
  readonly property var monthNames: ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
  readonly property string dateText: dayNames[now.getDay()] + " " + now.getDate() + " " + monthNames[now.getMonth()]

  // ---- sound (default speaker)
  readonly property var sink: Pipewire.defaultAudioSink
  PwObjectTracker { objects: m.sink ? [m.sink] : [] }
  readonly property real volume: sink && sink.audio ? sink.audio.volume : 0
  readonly property bool muted: sink && sink.audio ? sink.audio.muted : false
  readonly property bool hasAudio: sink !== null && sink !== undefined && sink.audio !== null && sink.audio !== undefined
  function toggleMute() { if (hasAudio) sink.audio.muted = !sink.audio.muted }
  function bumpVolume(step) { if (hasAudio) sink.audio.volume = Math.max(0, Math.min(1, sink.audio.volume + step)) }

  // ---- bluetooth
  readonly property var btAdapter: Bluetooth.defaultAdapter
  readonly property bool btOn: btAdapter ? btAdapter.enabled : false
  readonly property int btConnected: {
    if (!btAdapter || !btAdapter.devices) return 0
    var n = 0, v = btAdapter.devices.values
    for (var i = 0; v && i < v.length; i++) if (v[i].connected) n++
    return n
  }

  // ---- battery (only when the computer has one)
  readonly property var bat: UPower.displayDevice
  readonly property bool hasBattery: bat !== null && bat !== undefined && bat.isPresent === true && bat.isLaptopBattery === true
  readonly property int batPercent: {
    if (!hasBattery) return 0
    var p = bat.energyCapacity > 0 ? bat.energy / bat.energyCapacity * 100 : (bat.percentage <= 1 ? bat.percentage * 100 : bat.percentage)
    return Math.max(0, Math.min(100, Math.round(p)))
  }
  readonly property bool charging: hasBattery && !UPower.onBattery

  // ---- network: one tiny local read every 20 s while a bar is visible (nmcli talks to NetworkManager on this machine, nothing leaves it)
  property string netKind: "none"      // wifi | eth | none
  Process {
    id: net
    command: ["nmcli", "-t", "-f", "TYPE,STATE", "device", "status"]
    stdout: StdioCollector {
      onStreamFinished: {
        var k = "none", ls = text.split("\n")
        for (var i = 0; i < ls.length; i++) {
          var p = ls[i].split(":")
          if (p[1] !== "connected") continue
          if (p[0] === "ethernet") { k = "eth"; break }
          if (p[0] === "wifi") k = "wifi"
        }
        m.netKind = k
      }
    }
  }
  Timer { interval: 20000; repeat: true; running: m.barVisible; triggeredOnStart: true; onTriggered: if (!net.running) net.running = true }

  // ---- scroller: scores, prices, flights. Off unless you switched a source on in Settings; then ONE short local helper (sd-ticker) is asked once a minute
  // while a bar is visible. The helper decides what may go online (and rate-limits itself); the bar only shows what comes back: plain text, capped.
  property bool tickerOn: false
  property var laneItems: []             // [{text, kind, chg}]
  property string alertText: ""
  function clean(t, n) { return String(t === undefined || t === null ? "" : t).replace(/[\u0000-\u001f\u007f]/g, " ").slice(0, n) }
  Process {
    id: tick
    command: [Quickshell.shellDir + "/../bin/sd-ticker", "status"]
    stdout: StdioCollector {
      onStreamFinished: {
        var d = null
        try { d = JSON.parse(text) } catch (e) { return }
        if (!d || d.ok !== true || !Array.isArray(d.items)) return
        var out = []
        for (var i = 0; i < d.items.length && out.length < 14; i++) {
          var it = d.items[i]
          if (!it || typeof it.text !== "string") continue
          out.push({ text: m.clean(it.text, 70), kind: m.clean(it.kind, 12), chg: (typeof it.chg === "number" && isFinite(it.chg)) ? it.chg : null })
        }
        m.laneItems = out
        if (Array.isArray(d.alerts) && d.alerts.length > 0 && d.alerts[0] && typeof d.alerts[0].text === "string") { m.alertText = m.clean(d.alerts[0].text, 90); alertGone.restart() }
      }
    }
  }
  Timer { interval: 60000; repeat: true; running: m.tickerOn && m.barVisible; triggeredOnStart: true; onTriggered: if (!tick.running) tick.running = true }
  property string tickerSig: ""          // the ticker settings as text: when you change them the scroller is refreshed at once
  onTickerSigChanged: if (tickerOn) pollSoon.restart()
  Timer { id: pollSoon; interval: 600; onTriggered: if (!tick.running) tick.running = true }
  Timer { id: alertGone; interval: 9000; onTriggered: m.alertText = "" }
  onTickerOnChanged: if (!tickerOn) { laneItems = []; alertText = "" }

  // ---- weather: only when you have picked a city in the dock's Weather card. The dock's own helper (sd-weather) is asked every 20 minutes and keeps the old
  // answer when the service is down.
  property bool weatherOn: false
  property bool weatherF: false
  property string weatherText: ""
  Process {
    id: wx
    command: [Quickshell.shellDir + "/../bin/sd-weather"]
    stdout: StdioCollector {
      onStreamFinished: {
        var d = null
        try { d = JSON.parse(text) } catch (e) { return }
        if (!d || typeof d.temp !== "number" || !isFinite(d.temp)) return
        var t = m.weatherF ? d.temp * 9 / 5 + 32 : d.temp
        m.weatherText = Math.round(t) + "\u00B0 " + m.clean(d.text, 18)
      }
    }
  }
  Timer { interval: 1200000; repeat: true; running: m.weatherOn && m.barVisible; triggeredOnStart: true; onTriggered: if (!wx.running) wx.running = true }
  onWeatherOnChanged: if (!weatherOn) weatherText = ""

  // ---- dock tools in the bar. The allowed ids are fixed here; a click asks the dock (local call, nothing else) to open that card.
  readonly property var toolIds: ["fuel", "clock", "calendar", "calc", "notes", "radio", "tv", "wallpaper", "saver", "launchpad", "shot", "snap", "lanmouse", "displays", "settings"]
  property var tools: []
  function openCard(id) {
    if (toolIds.indexOf(id) < 0) return
    Quickshell.execDetached(["quickshell", "ipc", "-p", Quickshell.shellDir + "/../shell", "call", "snapdock", "card", id])
  }
  // the AI fuel gauge: ask the dock's own helper (sd-fuel, local files only) every 2 minutes, and only while the gauge is in a visible bar
  property int fuelPct: -1
  Process {
    id: fuelP
    command: [Quickshell.shellDir + "/../bin/sd-fuel", "status"]
    stdout: StdioCollector {
      onStreamFinished: {
        var d = null
        try { d = JSON.parse(text) } catch (e) { return }
        if (d && typeof d.level === "number" && isFinite(d.level) && d.level >= 0 && d.level <= 1.0001) m.fuelPct = Math.round(d.level * 100)
      }
    }
  }
  Timer { interval: 120000; repeat: true; running: m.tools.indexOf("fuel") >= 0 && m.barVisible; triggeredOnStart: true; onTriggered: if (!fuelP.running) fuelP.running = true }
  onToolsChanged: if (tools.indexOf("fuel") < 0) fuelPct = -1
}
