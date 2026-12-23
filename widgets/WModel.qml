// The data the desktop widgets share. Everything here is asked only while a widget that needs it is on screen:
//   scores / prices / flights: ONE short helper (sd-ticker status) once a minute; it decides what may go online and rate-limits itself
//   weather: sd-weather every 20 min (only with a city chosen); fuel: sd-fuel every 2 min (local files only)
// What comes back is plain text, capped. Nothing from a feed is ever run or opened.
import QtQuick
import Quickshell
import Quickshell.Io

Item {
  id: m
  property var kinds: []
  property var pos: ({})
  property string tickerSig: ""
  property bool clock24h: false
  property bool weatherOk: false
  property bool weatherF: false
  readonly property bool wantTicker: kinds.indexOf("crypto") >= 0 || kinds.indexOf("stocks") >= 0 || kinds.indexOf("flights") >= 0 || kinds.indexOf("sports") >= 0

  function clean(t, n) { return String(t === undefined || t === null ? "" : t).replace(/[\u0000-\u001f\u007f]/g, " ").slice(0, n) }

  // ---- scores, prices, flights
  property var items: []
  Process {
    id: tick
    command: [Quickshell.shellDir + "/../bin/sd-ticker", "status"]
    stdout: StdioCollector {
      onStreamFinished: {
        var d = null
        try { d = JSON.parse(text) } catch (e) { return }
        if (!d || d.ok !== true || !Array.isArray(d.items)) return
        var out = []
        for (var i = 0; i < d.items.length && out.length < 60; i++) {
          var it = d.items[i]
          if (!it || typeof it.text !== "string") continue
          out.push({ text: m.clean(it.text, 70), kind: m.clean(it.kind, 12), src: m.clean(it.src, 12), state: m.clean(it.state, 12), fav: it.fav === true,
                     chg: (typeof it.chg === "number" && isFinite(it.chg)) ? it.chg : null })
        }
        m.items = out
      }
    }
  }
  Timer { interval: 60000; repeat: true; running: m.wantTicker; triggeredOnStart: true; onTriggered: if (!tick.running) tick.running = true }
  onTickerSigChanged: if (wantTicker) pollSoon.restart()
  onWantTickerChanged: if (wantTicker) pollSoon.restart(); else items = []
  Timer { id: pollSoon; interval: 700; onTriggered: if (!tick.running) tick.running = true }

  function itemsFor(kind) {
    var want = kind === "crypto" ? "crypto" : kind === "stocks" ? "stock" : kind === "flights" ? "flight" : kind === "sports" ? "sport" : ""
    var out = []
    for (var i = 0; i < items.length; i++) {
      var it = items[i]
      if (it.kind === want || (it.kind === "hint" && it.src === kind)) out.push(it)
    }
    return out
  }

  // ---- weather
  property string weatherText: ""
  property string weatherSig: ""          // the chosen city: when it changes the widget asks again at once
  property bool wxForce: false
  onWeatherSigChanged: if (kinds.indexOf("weather") >= 0 && weatherOk) { wxForce = true; if (!wx.running) wx.running = true }
  Process {
    id: wx
    command: wxForce ? [Quickshell.shellDir + "/../bin/sd-weather", "--force"] : [Quickshell.shellDir + "/../bin/sd-weather"]
    onExited: wxForce = false
    stdout: StdioCollector {
      onStreamFinished: {
        var d = null
        try { d = JSON.parse(text) } catch (e) { return }
        if (!d || typeof d.temp !== "number" || !isFinite(d.temp)) return
        var t = m.weatherF ? d.temp * 9 / 5 + 32 : d.temp
        m.weatherText = (d.place ? m.clean(d.place, 16) + "  " : "") + Math.round(t) + "\u00B0 " + m.clean(d.text, 18)
      }
    }
  }
  Timer { interval: 1200000; repeat: true; running: m.kinds.indexOf("weather") >= 0 && m.weatherOk; triggeredOnStart: true; onTriggered: if (!wx.running) wx.running = true }

  // ---- AI fuel gauge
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
  Timer { interval: 120000; repeat: true; running: m.kinds.indexOf("fuel") >= 0; triggeredOnStart: true; onTriggered: if (!fuelP.running) fuelP.running = true }

  // ---- clock
  SystemClock { id: sc; precision: SystemClock.Minutes; enabled: m.kinds.indexOf("clock") >= 0 }
  function pad(n) { return (n < 10 ? "0" : "") + n }
  readonly property string timeText: { var d = sc.date, h = d.getHours(); return clock24h ? pad(h) + ":" + pad(d.getMinutes()) : (h % 12 === 0 ? 12 : h % 12) + ":" + pad(d.getMinutes()) + (h < 12 ? " AM" : " PM") }
  readonly property string dateText: { var d = sc.date; return ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"][d.getDay()] + " " + d.getDate() + " " + ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"][d.getMonth()] }

  // ---- saving what you did (drag, size, front/back, close): one write at a time, through the settings helper, fixed command
  property var queue: []
  function save(key, value) {
    var q = queue.filter(function(x) { return x[0] !== key })
    q.push([key, JSON.stringify(value)])
    queue = q
    saveSoon.restart()
  }
  Timer { id: saveSoon; interval: 500; onTriggered: m.pump() }
  function pump() {
    if (wr.running) { saveSoon.restart(); return }
    if (queue.length === 0) return
    var j = queue[0]; queue = queue.slice(1)
    wr.command = [Quickshell.shellDir + "/../bin/sd-settings", "set", j[0], j[1]]
    wr.running = true
  }
  Process { id: wr; onExited: if (m.queue.length > 0) saveSoon.restart() }

  function openCard(name) {
    if (/^(pick:(crypto|stocks|flights|sports)|weather)$/.test(name))
      Quickshell.execDetached(["quickshell", "ipc", "-p", Quickshell.shellDir + "/../shell", "call", "snapdock", "openCard", name])
  }
  function posOf(kind) { var p = pos && pos[kind]; return (p && typeof p === "object") ? p : ({}) }
  function setPos(kind, x, y, size, front, screenName) {
    var np = {}
    for (var k in pos) np[k] = pos[k]
    np[kind] = { x: Math.round(x), y: Math.round(y), size: size, front: front, screen: screenName || "" }
    pos = np
    save("widgetPos", np)
  }
  function close(kind) {
    var nk = kinds.filter(function(x) { return x !== kind })
    kinds = nk
    save("widgets", nk)
  }
}
