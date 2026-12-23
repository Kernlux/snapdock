// Phase 3 data layer: fuel gauge, weather, alarms, radio, clock timers.
// Event-driven where possible: the minute clock is a SystemClock, the alarm
// check is ONE single-shot timer aimed at the next due time, countdown/timer use
// an in-process 1s tick only while one is running. The only polls are low-cadence
// (fuel 2 min, weather 20 min) and radio status 3s while the radio card is open.
import QtQuick
import Quickshell

Item {
  id: w
  required property var root

  // ---- clock ----
  property bool h24: root.clock24h
  SystemClock { id: sysClock; precision: SystemClock.Minutes }
  readonly property var now: sysClock.date
  function pad(n) { return (n < 10 ? "0" : "") + n }
  function fmt(h, m) {
    if (h24) return pad(h) + ":" + pad(m)
    return ((h % 12) === 0 ? 12 : h % 12) + ":" + pad(m)
  }
  function ampm(h) { return h24 ? "" : (h < 12 ? "AM" : "PM") }
  readonly property string timeText: { var d = now; return fmt(d.getHours(), d.getMinutes()) }
  readonly property string dateText: Qt.formatDate(now, "ddd d MMM")

  // timer (count up) and countdown (count down); in-process, 1s tick only while running
  property int timerSecs: 0
  property bool timerRunning: false
  property int cdTotal: 300
  property int cdLeft: 300
  property bool cdRunning: false
  property bool cdDone: false
  Timer {
    interval: 1000; repeat: true; running: w.timerRunning || w.cdRunning
    onTriggered: {
      if (w.timerRunning) w.timerSecs++
      if (w.cdRunning) {
        w.cdLeft--
        if (w.cdLeft <= 0) { w.cdLeft = 0; w.cdRunning = false; w.cdDone = true; w.root.log("countdown done"); chime.run(["sd-alarms", "chime", "Countdown", "Time is up"]) }
      }
    }
  }
  function cdStart(s) { cdSet(s); cdRunning = true }
  function cdSet(s) { cdTotal = s; cdLeft = s; cdRunning = false; cdDone = false }
  function mmss(s) { var h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60); return (h ? h + ":" + pad(m) : m) + ":" + pad(s % 60) }
  Cmd { id: chime; root: w.root; tag: "chime"; wantJson: false }

  // ---- alarms ----
  property var alarms: []
  property var ringing: []
  property string nextAlarm: ""
  Cmd {
    id: alarmCmd; root: w.root; tag: "alarms"
    onDone: function(d, ok) {
      if (!ok || !d) return
      w.alarms = d.alarms || []; w.ringing = d.ringing || []
      w.nextAlarm = d.next ? d.next.time + (d.next.label ? " " + d.next.label : "") : ""
      if (d.fired && d.fired.length) w.root.log("alarm fired: " + JSON.stringify(d.fired))
      w.scheduleNext()
    }
  }
  Cmd { id: nextCmd; root: w.root; tag: "alarm-next"
    onDone: function(d, ok) {
      if (!ok || !d || d.none) { alarmTimer.stop(); return }
      // aim ONE timer at the due time (+1s), capped at 1h so clock changes resync
      alarmTimer.interval = Math.max(1000, Math.min(3600000, (d["in"] + 1) * 1000)); alarmTimer.restart(); w.root.log("alarm timer armed: " + alarmTimer.interval + "ms")
    } }
  Timer { id: alarmTimer; repeat: false; onTriggered: w.alarmTick() }
  function scheduleNext() { nextCmd.run(["sd-alarms", "next"]) }
  function alarmTick() { alarmCmd.run(["sd-alarms", "tick"]) }
  function alarmList() { alarmCmd.run(["sd-alarms", "list"]) }
  function alarmDo(args) { act.run(["sd-alarms"].concat(args)) }
  Cmd { id: act; root: w.root; tag: "alarm-act"; onDone: function(d, ok) { w.alarmList() } }

  // ---- world clocks ----
  property var world: []
  Cmd { id: worldCmd; root: w.root; tag: "world"; onDone: function(d, ok) { if (ok && d) w.world = d } }
  function worldRefresh() { worldCmd.run(["sd-clock", "zones"].concat(root.worldZones)) }
  Connections { target: sysClock; function onDateChanged() { if (clockCardOpen) w.worldRefresh() } }
  property bool clockCardOpen: false

  // ---- weather ----
  property var weather: null
  Cmd { id: wCmd; root: w.root; tag: "weather"; onDone: function(d, ok) { if (d) w.weather = d } }
  function weatherRefresh(force) { wCmd.run(force ? ["sd-weather", "--force"] : ["sd-weather"]) }
  Timer { interval: 1200000; repeat: true; running: !w.root.lite; onTriggered: w.weatherRefresh(false) }   // lite: refreshed at start / by hand only
  readonly property var wxCur: weather && weather.current ? weather.current : weather
  readonly property int wxCode: wxCur && wxCur.code !== undefined ? wxCur.code : 3
  readonly property bool wxIsDay: wxCur && wxCur.isDay !== undefined ? wxCur.isDay !== false : (now.getHours() >= 7 && now.getHours() < 19)
  readonly property bool wxF: root.settingsRaw["weather.unit"] === "F"
  function wxDeg(c) { return Math.round(wxF ? c * 9 / 5 + 32 : c) + "°" }
  readonly property string weatherText: weather && weather.temp !== undefined ? wxDeg(weather.temp) : "--"
  readonly property string weatherTip: weather && weather.temp !== undefined
    ? (weather.place ? weather.place + "  " : "") + wxDeg(weather.temp) + "  " + (weather.text || "") + ", feels " + wxDeg(weather.feels) + (weather.stale ? "  (old data)" : "")
    : (weather && weather.problem === "no-location" ? "Weather: click to pick your city" : "Weather: click to open")

  // ---- fuel ----
  property var fuel: null
  Cmd { id: fCmd; root: w.root; tag: "fuel"; onDone: function(d, ok) { if (ok && d) w.fuel = d } }
  function fuelRefresh(live) { fCmd.run(live ? ["sd-fuel", "status", "--live"] : ["sd-fuel", "status"]) }
  Timer { interval: 120000; repeat: true; running: !w.root.lite; onTriggered: w.fuelRefresh(false) }      // lite: refreshed when the fuel card opens
  // only providers that can actually show something; ledger buckets with no wallet/limits (kind "unknown") are hidden
  readonly property var fuelAgents: fuel && fuel.agents ? fuel.agents.filter(function(a) { return a.kind !== "unknown" || a.level !== null }) : []
  readonly property real fuelLevel: fuel && fuel.level !== null && fuel.level !== undefined ? fuel.level : -1

  // ---- radio (never plays by itself: only the Play button calls `play`) ----
  property var radio: null
  property bool radioOpen: false
  Cmd { id: rCmd; root: w.root; tag: "radio"; onDone: function(d, ok) { if (ok && d) w.radio = d } }
  Cmd { id: rAct; root: w.root; tag: "radio-act"; wantJson: false; onDone: function() { w.radioRefresh() } }
  function radioRefresh() { rCmd.run(["sd-radio", "status"]) }
  function radioDo(args) { rAct.run(["sd-radio"].concat(args)) }
  Timer { interval: 3000; repeat: true; running: w.radioOpen; onTriggered: w.radioRefresh() }
  Timer { interval: 20000; repeat: true; running: w.radioOpen; onTriggered: w.radioDo(["active", "on"]) }
  onRadioOpenChanged: {
    if (radioOpen) { radioDo(["active", "on"]) } else radioDo(["active", "off"])
  }

  Component.onCompleted: { weatherRefresh(false); fuelRefresh(false); alarmTick() }
}
