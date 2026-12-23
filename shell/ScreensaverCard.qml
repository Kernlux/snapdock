// Screensavers card (ported from the 3.5.7 widget): every screensaver found on this computer, tick boxes,
// order (▲▼), per-row preview, "Preview now", Stop, "idle wait" and "change every" minutes.
// Backend: bin/sd-widgets screensaver list|preview <id>|stop|next|apply.
// Settings (read from settings.json; written through root.settingsCmd -> sd-settings):
//   screensaver.enabled (ordered id list), screensaver.interval (min), screensaver.idle (min), screensaver.rotate (bool).
// HONEST SCOPE: this card does NOT watch idle time (no idle watcher in the dock, by design).
//   * idle wait is pushed to the Omarchy Store screensaver's own setting (sd-widgets screensaver apply).
//   * taking turns is run by Omarchy's idle timer, not by this card; the card only saves the choices.
// Preview never locks the screen. Nothing runs while the card is closed (no timers at all).
import QtQuick
import Quickshell
import Quickshell.Io

Card {
  id: sc
  required property var root
  title: "Screensavers"; cw: 460; ch: 600

  property var enabled: []
  property int interval: 10
  property int idle: 5
  property bool rotate: false
  property var items: []
  property string msg: ""
  property bool msgBad: false
  property string playing: ""

  readonly property var ordered: {
    var out = [], i, j
    for (i = 0; i < enabled.length; i++) for (j = 0; j < items.length; j++) if (items[j].id === enabled[i]) out.push(items[j])
    for (j = 0; j < items.length; j++) if (enabled.indexOf(items[j].id) < 0) out.push(items[j])
    return out
  }

  onOpenChanged: { if (open) { msg = ""; lister.run(["sd-widgets", "screensaver", "list"]) } }

  FileView {
    id: sf
    path: sc.root.cfgDir + "/settings.json"
    watchChanges: true
    onFileChanged: reload()
    onLoaded: {
      try {
        var d = JSON.parse(text())
        sc.enabled = Array.isArray(d["screensaver.enabled"]) ? d["screensaver.enabled"] : []
        sc.interval = Number(d["screensaver.interval"]) > 0 ? Number(d["screensaver.interval"]) : 10
        sc.idle = Number(d["screensaver.idle"]) > 0 ? Number(d["screensaver.idle"]) : 5
        sc.rotate = d["screensaver.rotate"] === true
      } catch (e) { sc.root.log("screensaver: settings parse error: " + e) }
    }
    onLoadFailed: function(err) { sc.root.log("screensaver: settings not loaded (" + err + "), using defaults") }
  }
  function setS(k, v) {
    if (k === "screensaver.enabled") enabled = v
    if (k === "screensaver.interval") interval = v
    if (k === "screensaver.idle") idle = v
    if (k === "screensaver.rotate") rotate = v
    root.settingsCmd(["set", k, JSON.stringify(v)])
  }
  function toggle(id) {
    var e = enabled.slice(), i = e.indexOf(id)
    if (i >= 0) e.splice(i, 1); else e.push(id)
    setS("screensaver.enabled", e)
  }
  function move(id, dir) {
    var e = enabled.slice(), i = e.indexOf(id), j = i + dir
    if (i < 0 || j < 0 || j >= e.length) return
    e[i] = e[j]; e[j] = id
    setS("screensaver.enabled", e)
  }
  function setIdle(m) { setS("screensaver.idle", m); applyLater.restart() }
  Timer { id: applyLater; interval: 800; onTriggered: runner.run(["sd-widgets", "screensaver", "apply"]) }   // one-shot, after the setting is on disk

  function say(m, bad) { msg = m; msgBad = bad }
  function preview(id) { playing = id; say("Showing it now (it will not lock your screen). Press a key or click Stop to end it.", false)
    if (!runner.run(["sd-widgets", "screensaver", "preview", id])) say("Busy, try again in a moment", true) }

  Cmd { id: lister; root: sc.root; tag: "saver-list"
    onDone: function(data, ok) { if (ok && Array.isArray(data)) sc.items = data; else sc.say("Could not list screensavers (see the dock log)", true) } }
  function menuTest() { var it = ordered.length ? ordered[0] : { id: "", name: "(none)" }; ctx.show(120, 120, it.name, saverEntries(it)) }
  function saverEntries(it) {
    var id = it.id, on = enabled.indexOf(id) >= 0, p = enabled.indexOf(id)
    return [ { label: "Preview now", disabled: id === "", run: function() { preview(id) } },
             { label: on ? "Untick (stop using it)" : "Tick (use it)", disabled: id === "", run: function() { toggle(id) } },
             { sep: true },
             { label: "Move up", disabled: !(on && p > 0), run: function() { move(id, -1) } },
             { label: "Move down", disabled: !(on && p >= 0 && p < enabled.length - 1), run: function() { move(id, 1) } },
             { sep: true },
             { label: "Stop the screensaver", run: function() { runner.run(["sd-widgets", "screensaver", "stop"]) } } ] }
  Cmd { id: runner; root: sc.root; tag: "saver-run"
    onDone: function(data, ok) {
      if (!ok || !data || data.ok !== true) { sc.playing = ""; sc.say("That did not work (see the dock log)", true) }
      else if (data.stopped) { sc.playing = ""; sc.say("Stopped", false) }
      else if (data.applied && data.applied.length) sc.say(data.applied.join("; "), false)
      else if (data.showing) sc.playing = data.showing } }

  Column {
    anchors.fill: parent; spacing: 8

    Row { spacing: 6
      Pill { label: "▶  Preview now"; accent: true
        onClicked: sc.enabled.length ? (runner.run(["sd-widgets", "screensaver", "next"]) ? sc.say("Showing the next ticked one (no lock).", false) : sc.say("Busy, try again in a moment", true))
                                     : (sc.items.length ? sc.preview(sc.items[0].id) : sc.say("No screensaver found", true)) }
      Pill { label: "■  Stop"; onClicked: if (!runner.run(["sd-widgets", "screensaver", "stop"])) sc.say("Busy, try again in a moment", true) }
    }
    Text { width: parent.width; color: "#99ffffff"; font.pixelSize: 11; wrapMode: Text.Wrap; text: "Tick the ones you like; they take turns in this order." }

    Column {
      width: parent.width; spacing: 4
      Repeater {
        model: sc.ordered
        delegate: Rectangle {
          id: row
          required property var modelData
          readonly property bool on: sc.enabled.indexOf(modelData.id) >= 0
          readonly property int pos: sc.enabled.indexOf(modelData.id)
          width: parent.width; height: 48; radius: 10
          color: on ? "#2a2f66d9" : (rm.containsMouse ? "#18ffffff" : "#0cffffff")
          border.width: 1; border.color: on ? "#804CC2FF" : "#14ffffff"
          MouseArea { id: rm; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: function(m) {
              if (m.button === Qt.RightButton) {
                sc.menuAt(rm, m.x, m.y, row.modelData.name, sc.saverEntries(row.modelData))
              } else sc.toggle(row.modelData.id)
            } }
          Rectangle { id: box; x: 10; anchors.verticalCenter: parent.verticalCenter; width: 22; height: 22; radius: 7
            color: row.on ? "#4CC2FF" : "#1affffff"; border.width: row.on ? 0 : 1; border.color: "#40ffffff"
            Text { anchors.centerIn: parent; visible: row.on; text: "✓"; color: "#0b0e14"; font.pixelSize: 13; font.bold: true } }
          Rectangle { visible: row.on && sc.enabled.length > 1; x: 38; anchors.verticalCenter: parent.verticalCenter; width: 18; height: 18; radius: 9; color: "#594CC2FF"
            Text { anchors.centerIn: parent; text: row.pos + 1; color: "#ffffff"; font.pixelSize: 10; font.bold: true } }
          Column { x: row.on && sc.enabled.length > 1 ? 64 : 42; anchors.verticalCenter: parent.verticalCenter; width: parent.width - x - 112; spacing: 1
            Text { textFormat: Text.PlainText; width: parent.width; elide: Text.ElideRight; text: row.modelData.name; color: "#ffffff"; font.pixelSize: 13; font.weight: row.on ? Font.DemiBold : Font.Normal }
            Text { width: parent.width; elide: Text.ElideRight; text: row.modelData.hint || ""; color: "#88ffffff"; font.pixelSize: 11 } }
          Row { anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; spacing: 4
            Repeater { model: [{ g: "▲", d: -1 }, { g: "▼", d: 1 }]
              delegate: Rectangle {
                required property var modelData
                visible: row.on && sc.enabled.length > 1
                readonly property bool can: modelData.d < 0 ? row.pos > 0 : row.pos < sc.enabled.length - 1
                width: 24; height: 24; radius: 12; color: om.containsMouse && can ? "#33ffffff" : "#14ffffff"; opacity: can ? 1 : 0.3
                Text { anchors.centerIn: parent; text: modelData.g; color: "#ffffff"; font.pixelSize: 9 }
                MouseArea { id: om; anchors.fill: parent; hoverEnabled: true; onClicked: if (parent.can) sc.move(row.modelData.id, modelData.d) } } }
            Rectangle { width: 28; height: 28; radius: 14; color: vm.containsMouse ? "#4CC2FF" : "#1affffff"
              Text { anchors.centerIn: parent; anchors.horizontalCenterOffset: 1; text: "▶"; color: vm.containsMouse ? "#0b0e14" : "#ffffff"; font.pixelSize: 10 }
              MouseArea { id: vm; anchors.fill: parent; hoverEnabled: true; onClicked: sc.preview(row.modelData.id) } }
          }
        }
      }
      Text { visible: sc.items.length === 0; width: parent.width; horizontalAlignment: Text.AlignHCenter; topPadding: 12; bottomPadding: 12
        text: lister.busy ? "Looking…" : "No screensaver found on this computer"; color: "#77ffffff"; font.pixelSize: 12 }
    }

    Rectangle { width: parent.width; height: 1; color: "#22ffffff" }

    Text { text: "Start after the computer sits idle for"; color: "#aaffffff"; font.pixelSize: 12 }
    Flow { width: parent.width; spacing: 4
      Repeater { model: [1, 2, 5, 10, 15, 30]
        delegate: Pill { required property int modelData; height: 24; label: modelData + " min"; accent: sc.idle === modelData; onClicked: sc.setIdle(modelData) } } }
    Text { text: "Change to the next one every"; color: "#aaffffff"; font.pixelSize: 12 }
    Flow { width: parent.width; spacing: 4
      Repeater { model: [{ m: 1, l: "1 min" }, { m: 5, l: "5 min" }, { m: 10, l: "10 min" }, { m: 30, l: "30 min" }, { m: 60, l: "1 hour" }]
        delegate: Pill { required property var modelData; height: 24; label: modelData.l; accent: sc.interval === modelData.m; onClicked: sc.setS("screensaver.interval", modelData.m) } } }

    Item { width: parent.width; height: 24
      Text { anchors.verticalCenter: parent.verticalCenter; text: "Take turns between the ticked ones"; color: "#ffffff"; font.pixelSize: 13 }
      Rectangle { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; width: 38; height: 22; radius: 11; color: sc.rotate ? "#4CC2FF" : "#38ffffff"
        Rectangle { width: 18; height: 18; radius: 9; y: 2; x: sc.rotate ? parent.width - width - 2 : 2; color: "#ffffff"; Behavior on x { NumberAnimation { duration: 120 } } }
        MouseArea { anchors.fill: parent; onClicked: sc.setS("screensaver.rotate", !sc.rotate) } } }
    Text { width: parent.width; wrapMode: Text.Wrap; color: "#88ffffff"; font.pixelSize: 11
      text: "Rotation runs from Omarchy's idle timer — SnapDock does not watch idle time. The idle wait is passed on to the Omarchy Store screensaver; automatic turn-taking between savers is not wired yet, so these choices are only saved." }
    Text { visible: sc.msg !== ""; width: parent.width; wrapMode: Text.Wrap; font.pixelSize: 11; color: sc.msgBad ? "#ff8080" : "#99ffffff"; text: sc.msg }
  }
}
