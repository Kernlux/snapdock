// Displays: the Windows/Mac-style display panel. One tab per screen: resolution, refresh rate, rotation, scale, mirror, and a LAYOUT MAP where every
// screen can be put anywhere, up/down as well as left/right (portrait + landscape + portrait lines up the way you want).
// Identify flashes a big number on every screen. "Remember this layout" keeps it by screen identity so it comes back after a wake or a re-plug.
// Everything goes through bin/sd-displays, which checks every value against what the compositor reports and reads the result back.
// SAFETY: after any change a 15-second "Keep these settings?" bar appears. No answer = the old settings are put back, so a bad change cannot strand you.
// Positions are edited as a DRAFT first (drag, arrow keys, the +/- buttons, align buttons): nothing touches the screens until "Apply layout".
// Nothing here edits any file under ~/.config/hypr.
import QtQuick
import Quickshell

Card {
  id: dc
  required property var root
  title: Tr.t("Displays"); cw: 580; ch: Math.min(860, (Where.screen() ? Where.screen().height : 800) - 100)

  property var mons: []
  property string sel: ""                    // the screen whose tab is open
  property string msg: ""
  property bool msgBad: false
  property var pend: null                    // [{ name, previous }] while "Keep these settings?" is showing
  property int keepLeft: 0
  property bool remembered: false
  property var draft: ({})                   // name -> { x, y }: positions being edited, not applied yet
  property string refName: ""                // the screen the align buttons line up with ("" = the nearest one)
  property var queue: []                     // screens still to apply, one after the other
  property var done: []                      // what was applied in this round (for undo)
  property var undoQ: []
  readonly property bool identifying: root.identifyOn
  readonly property var cur: { for (var i = 0; i < mons.length; i++) if (mons[i].name === sel) return mons[i]; return mons.length ? mons[0] : null }
  // plain values for the bindings below (a delegate can be built while no screen is chosen yet, so nothing may read cur.* directly)
  readonly property int curW: cur ? cur.w : 0
  readonly property int curH: cur ? cur.h : 0
  readonly property real curHz: cur ? cur.hz : 0
  readonly property int curRot: cur ? cur.transform : -1
  readonly property real curScale: cur ? cur.scale : 0
  readonly property string curMirror: cur ? cur.mirror : "none"
  readonly property bool busy: ap.busy || queue.length > 0 || undoQ.length > 0
  readonly property bool lock: !!pend || busy || (cur ? cur.custom === true : true)
  readonly property var rotations: [ { v: 0, t: "0°" }, { v: 1, t: "90°" }, { v: 2, t: "180°" }, { v: 3, t: "270°" } ]
  readonly property var scales: [ 1, 1.25, 1.5, 1.75, 2, 2.5, 3 ]
  readonly property bool dirty: { for (var i = 0; i < mons.length; i++) { var d = draft[mons[i].name]; if (d && (d.x !== mons[i].x || d.y !== mons[i].y)) return true } return false }
  readonly property var curPos: cur ? posOf(cur) : ({ x: 0, y: 0 })

  onOpenChanged: { if (open) { msg = ""; pend = null; draft = ({}); keepT.stop(); lst.run(["sd-displays", "list"]) } else { keepT.stop(); if (pend) undo() } }

  function say(m, bad) { msg = m; msgBad = bad === true }
  function fmtHz(h) { return (Math.round(h * 100) / 100) + " Hz" }
  function modeStr(w, h, hz) { return w + "x" + h + "@" + (Math.round(hz * 100) / 100) }
  function ratesFor(m, w, h) { for (var i = 0; i < m.modes.length; i++) if (m.modes[i].w === w && m.modes[i].h === h) return m.modes[i].rates; return [] }
  function logical(m) { var sw = (m.transform % 2 === 1) ? m.h : m.w, sh = (m.transform % 2 === 1) ? m.w : m.h; return { w: Math.round(sw / m.scale), h: Math.round(sh / m.scale) } }
  function numOf(n) { for (var i = 0; i < mons.length; i++) if (mons[i].name === n) return i + 1; return 0 }      // the number Identify shows on that screen
  function byName(n) { for (var i = 0; i < mons.length; i++) if (mons[i].name === n) return mons[i]; return null }
  function posOf(m) { var d = draft[m.name]; return d ? d : { x: m.x, y: m.y } }
  function setDraft(name, x, y) { var d = {}; for (var k in draft) d[k] = draft[k]; d[name] = { x: Math.round(x), y: Math.round(y) }; draft = d }

  // ---- one screen's size, rotation, scale, mirror: applied at once, then "Keep these settings?" ----
  function change(args) {
    if (!cur || lock) return
    say("Applying…", false); ap.kind = "single"; ap.target = cur.name
    ap.run(["sd-displays", "apply", cur.name].concat(args))
  }
  function pickRes(w, h) {
    var r = ratesFor(cur, w, h); if (!r.length) return
    var hz = r.indexOf(cur.hz) >= 0 ? cur.hz : r[0]
    for (var i = 0; i < r.length; i++) if (Math.abs(r[i] - cur.hz) < 0.06) hz = r[i]
    change(["mode=" + modeStr(w, h, hz)])
  }

  // ---- the layout: edit a draft, then apply it ----
  function refScreen() {                     // the screen the align buttons use: the one chosen, else the nearest one by centre
    var r = refName !== "" ? byName(refName) : null
    if (r && cur && r.name !== cur.name) return r
    if (!cur) return null
    var a = logical(cur), p = curPos, best = null, bd = 1e12
    for (var i = 0; i < mons.length; i++) {
      var o = mons[i]; if (o.name === cur.name) continue
      var b = logical(o), q = posOf(o), dx = (q.x + b.w / 2) - (p.x + a.w / 2), dy = (q.y + b.h / 2) - (p.y + a.h / 2), dd = dx * dx + dy * dy
      if (dd < bd) { bd = dd; best = o }
    }
    return best
  }
  function nudge(dx, dy) { if (!cur || lock) return; var p = curPos; setDraft(cur.name, p.x + dx, p.y + dy) }
  function setCoord(axis, v) { if (!cur || lock) return; var p = curPos; setDraft(cur.name, axis === "x" ? v : p.x, axis === "y" ? v : p.y) }
  function align(kind) {                     // line the open screen up with the reference screen: tops / middles / bottoms / lefts / centres / rights
    var r = refScreen(); if (!r || !cur || lock) return
    var a = logical(cur), b = logical(r), p = curPos, q = posOf(r), x = p.x, y = p.y
    if (kind === "tops") y = q.y; else if (kind === "middles") y = q.y + (b.h - a.h) / 2; else if (kind === "bottoms") y = q.y + b.h - a.h
    else if (kind === "lefts") x = q.x; else if (kind === "centres") x = q.x + (b.w - a.w) / 2; else if (kind === "rights") x = q.x + b.w - a.w
    setDraft(cur.name, x, y)
  }
  function arrange(rel, other) {             // put the open screen left of / right of / above / below another one (keeps the other axis)
    var o = byName(other); if (!o || !cur || lock) return
    var a = logical(cur), b = logical(o), q = posOf(o), p = curPos, x = p.x, y = p.y
    if (rel === "right") x = q.x + b.w; else if (rel === "left") x = q.x - a.w; else if (rel === "above") y = q.y - a.h; else y = q.y + b.h
    setDraft(cur.name, x, y)
  }
  function relTo(other) {
    var o = byName(other); if (!o || !cur) return ""
    var a = logical(cur), b = logical(o), p = curPos, q = posOf(o)
    if (p.x + a.w === q.x) return "left"
    if (q.x + b.w === p.x) return "right"
    if (p.y + a.h === q.y) return "above"
    if (q.y + b.h === p.y) return "below"
    return ""
  }
  // snap a dragged screen to the edges and centres of the others (threshold in layout pixels)
  function snapped(name, x, y, thr) {
    var m = byName(name); if (!m) return { x: x, y: y }
    var a = logical(m), bx = x, by = y, dxm = thr + 1, dym = thr + 1
    for (var i = 0; i < mons.length; i++) {
      var o = mons[i]; if (o.name === name) continue
      var b = logical(o), q = posOf(o)
      var xs = [q.x, q.x + b.w, q.x + b.w - a.w, q.x - a.w, q.x + (b.w - a.w) / 2]
      var ys = [q.y, q.y + b.h, q.y + b.h - a.h, q.y - a.h, q.y + (b.h - a.h) / 2]
      for (var j = 0; j < xs.length; j++) if (Math.abs(xs[j] - x) < dxm && Math.abs(xs[j] - x) <= thr) { dxm = Math.abs(xs[j] - x); bx = xs[j] }
      for (var k = 0; k < ys.length; k++) if (Math.abs(ys[k] - y) < dym && Math.abs(ys[k] - y) <= thr) { dym = Math.abs(ys[k] - y); by = ys[k] }
    }
    return { x: Math.round(bx), y: Math.round(by) }
  }
  // ---- one click for the common case: portrait + landscape + portrait. The MIDDLE screen is the one in the middle left-to-right (with two screens, the bigger
  // one); the others line up with it. Only the draft changes (the map shows it at once); nothing touches the screens until "Apply layout". ----
  function middleScreen() {
    if (mons.length < 2) return null
    var arr = mons.slice().sort(function(a, b) { return posOf(a).x - posOf(b).x })
    if (arr.length === 2) { var a0 = logical(arr[0]), b0 = logical(arr[1]); return (a0.w * a0.h >= b0.w * b0.h) ? arr[0] : arr[1] }
    return arr[Math.floor((arr.length - 1) / 2)]
  }
  function alignSides(kind) {                // kind: "middles" | "tops" | "bottoms"
    var mid = middleScreen(); if (!mid || pend || busy) return      // not tied to the picked screen: only the side screens move
    var b = logical(mid), q = posOf(mid), d = {}
    for (var k in draft) d[k] = draft[k]
    for (var i = 0; i < mons.length; i++) {
      var o = mons[i]; if (o.name === mid.name) continue
      var a = logical(o), p = posOf(o), y = kind === "middles" ? q.y + (b.h - a.h) / 2 : (kind === "tops" ? q.y : q.y + b.h - a.h)
      d[o.name] = { x: p.x, y: Math.round(y) }
    }
    draft = d
    say(kind === "middles" ? "Preview: the side screens are centred on " + mid.name + ". Press Apply layout to use it."
         : kind === "tops" ? "Preview: all tops line up with " + mid.name + ". Press Apply layout to use it." : "Preview: all bottoms line up with " + mid.name + ". Press Apply layout to use it.", false)
  }
  function applyLayout() {
    if (pend || busy || !dirty) return        // a screen with a custom mode from your own config is refused by sd-displays one by one; the others still move
    var q = []
    for (var i = 0; i < mons.length; i++) { var d = draft[mons[i].name]; if (d && (d.x !== mons[i].x || d.y !== mons[i].y)) q.push({ name: mons[i].name, x: d.x, y: d.y }) }
    queue = q; done = []; say("Applying the layout…", false); stepQueue()
  }
  function stepQueue() {
    if (queue.length === 0) return
    var n = queue[0]; ap.kind = "queue"; ap.target = n.name
    if (!ap.run(["sd-displays", "apply", n.name, "pos=" + n.x + "x" + n.y])) nextT.restart()   // still busy: try again in a moment
  }
  function resetDraft() { draft = ({}); say("", false) }

  function undo() {
    if (!pend) return
    var items = pend; pend = null; keepT.stop()
    var q = []; for (var i = items.length - 1; i >= 0; i--) q.push(items[i])
    undoQ = q; stepUndo()
  }
  function stepUndo() {
    if (undoQ.length === 0) return
    var it = undoQ[0], p = it.previous; ap.kind = "undo"; ap.target = it.name
    if (!ap.run(["sd-displays", "apply", it.name, "mode=" + p.mode, "pos=" + p.pos, "scale=" + p.scale, "transform=" + p.transform, "mirror=" + p.mirror])) nextT.restart()
  }
  function keep() { pend = null; keepT.stop(); draft = ({}); say("Kept.", false); lst.run(["sd-displays", "list"]); sv.run(["sd-displays", "save"]) }   // Keep also remembers it, for exactly this set of screens
  Timer { id: nextT; interval: 150; onTriggered: { if (dc.undoQ.length) dc.stepUndo(); else dc.stepQueue() } }

  Cmd { id: lst; root: dc.root; tag: "displays-list"
    onDone: function(d, ok) {
      if (!ok || !d || d.ok !== true) { dc.mons = []; dc.say((d && d.error) || "Could not read the screens (see the dock log)", true); return }
      dc.mons = d.monitors.filter(function(m) { return !m.disabled })
      var found = false; for (var i = 0; i < dc.mons.length; i++) if (dc.mons[i].name === dc.sel) found = true
      if (!found) dc.sel = dc.mons.length ? dc.mons[0].name : ""
    } }
  Cmd { id: ap; root: dc.root; tag: "displays-apply"
    property string kind: "single"
    property string target: ""
    onDone: function(d, ok) {
      var k = kind
      lst.run(["sd-displays", "list"])
      if (k === "undo") {
        dc.undoQ = dc.undoQ.slice(1)
        if (dc.undoQ.length) { nextT.restart(); return }
        dc.say(ok && d && d.ok ? "Put back the way it was." : "Could not put it all back: " + ((d && (d.error || d.why)) || ""), !(ok && d && d.ok)); return
      }
      if (k === "queue") {
        if (ok && d && d.ok === true) {
          dc.done = dc.done.concat([{ name: target, previous: d.previous }]); dc.queue = dc.queue.slice(1)
          if (dc.queue.length) { nextT.restart(); return }
          dc.pend = dc.done; dc.keepLeft = 15; keepT.restart(); dc.say("", false); return
        }
        // one screen refused: undo the ones that were already moved and stop
        dc.queue = []
        dc.say((d && d.reverted ? "The screen did not keep that, so it was put back. " : "") + ((d && (d.why || d.error)) || "That did not work.") + (dc.done.length ? " Earlier moves are being put back." : ""), true)
        if (dc.done.length) { var q = []; for (var i = dc.done.length - 1; i >= 0; i--) q.push(dc.done[i]); dc.done = []; dc.undoQ = q; nextT.restart() }
        return
      }
      if (!ok || !d) { dc.say("That did not work (see the dock log)", true); return }
      if (d.ok === true) { dc.pend = [{ name: target, previous: d.previous }]; dc.keepLeft = 15; keepT.restart(); dc.say("", false) }
      else dc.say(d.reverted ? "The screen did not keep that, so it was put back. " + (d.why || "") : (d.error || "Refused."), true)
    } }
  Cmd { id: sv; root: dc.root; tag: "displays-save"
    onDone: function(d, ok) { dc.say(ok && d && d.ok ? "Remembered this layout for " + d.saved.length + " screen(s). It comes back if they drift." : "Could not save (see the dock log)", !(ok && d && d.ok)); dc.remembered = ok && d && d.ok } }
  Timer { id: keepT; interval: 1000; repeat: true
    onTriggered: { dc.keepLeft -= 1; if (dc.keepLeft <= 0) { stop(); dc.undo() } } }
  Timer { id: idT; interval: 2500; onTriggered: dc.root.identifyOn = false }

  component Chip: Rectangle {
    id: chip
    property string label: ""
    property bool on: false
    property bool dim: false
    property int maxW: 9999
    signal clicked()
    width: Math.min(maxW, lbl.implicitWidth + 22); height: 28; radius: 14
    color: on ? "#2f84ff" : (cm.containsMouse && !dim ? "#3a4258" : "#2b3142"); border.color: "#33ffffff"; opacity: dim ? 0.45 : 1
    Text { id: lbl; anchors.centerIn: parent; width: Math.min(implicitWidth, chip.width - 16); elide: Text.ElideRight; text: chip.label; color: "#fff"; font.pixelSize: 12 }
    MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; enabled: !chip.dim; onClicked: chip.clicked() }
  }
  component Head: Text { color: "#ffffff"; font.pixelSize: 13; font.bold: true; topPadding: 2 }

  Flickable {
    id: fl
    anchors { fill: parent; bottomMargin: (dc.pend ? 64 : 0) }
    contentHeight: col.implicitHeight + 8; clip: true; boundsBehavior: Flickable.StopAtBounds
    Column {
      id: col
      width: parent.width - 8; spacing: 8
      Text { visible: dc.mons.length === 0; width: parent.width; wrapMode: Text.Wrap; color: dc.msgBad ? "#ffb4a8" : "#99ffffff"; font.pixelSize: 12
        text: dc.msg !== "" ? dc.msg : Tr.t("Looking for your screens…") }

      // one tab per screen + Identify
      Flow { width: parent.width; spacing: 6; visible: dc.mons.length > 0
        Repeater { model: dc.mons
          delegate: Chip { required property var modelData; dim: !!dc.pend; maxW: 250; label: modelData.name + (modelData.desc && modelData.desc !== modelData.name ? "  ·  " + modelData.desc : ""); on: dc.cur && dc.cur.name === modelData.name; onClicked: dc.sel = modelData.name } }
        Chip { label: Tr.t("◎  Identify"); onClicked: { dc.root.identifyOn = true; idT.restart() } }
      }

      // ---------------- the layout map ----------------
      Head { visible: dc.mons.length > 0; text: Tr.t("Layout: drag a screen anywhere, up or down as well as sideways") }
      Item {
        id: map
        visible: dc.mons.length > 0
        width: parent.width; height: 210
        focus: true
        // the map's own scale: fixed from where the screens are NOW (not from the draft), so nothing jumps while you drag
        readonly property var box: {
          var minx = 1e9, miny = 1e9, maxx = -1e9, maxy = -1e9, big = 0
          for (var i = 0; i < dc.mons.length; i++) { var m = dc.mons[i], l = dc.logical(m); minx = Math.min(minx, m.x); miny = Math.min(miny, m.y); maxx = Math.max(maxx, m.x + l.w); maxy = Math.max(maxy, m.y + l.h); big = Math.max(big, l.w, l.h) }
          if (dc.mons.length === 0) return { x: 0, y: 0, w: 1, h: 1 }
          var pad = big * 0.45
          return { x: minx - pad, y: miny - pad, w: (maxx - minx) + pad * 2, h: (maxy - miny) + pad * 2 }
        }
        readonly property real sc: Math.min(width / box.w, height / box.h)
        property string dragName: ""
        property real startMX: 0
        property real startMY: 0
        property real startX: 0
        property real startY: 0
        Rectangle { anchors.fill: parent; radius: 12; color: "#0f1118"; border.color: "#22ffffff" }
        Repeater {
          model: dc.mons
          delegate: Rectangle {
            id: tile
            required property var modelData
            readonly property var l: dc.logical(modelData)
            readonly property var p: dc.posOf(modelData)
            readonly property bool isSel: dc.cur && dc.cur.name === modelData.name
            x: (p.x - map.box.x) * map.sc; y: (p.y - map.box.y) * map.sc
            width: Math.max(18, l.w * map.sc); height: Math.max(18, l.h * map.sc); radius: 6
            color: isSel ? "#552f84ff" : "#33ffffff"; border.width: isSel ? 2 : 1; border.color: isSel ? "#4CC2FF" : "#66ffffff"
            z: isSel ? 2 : 1
            // big number always; name, size and place only where the rectangle is big enough to hold them (the selected screen's details are in the line under the map)
            Text { textFormat: Text.PlainText; anchors.centerIn: parent; visible: tile.width < 120 || tile.height < 60; text: String(dc.numOf(tile.modelData.name)); color: "#fff"; font.pixelSize: Math.max(11, Math.min(26, tile.width * 0.5)); font.bold: true }
            Column { anchors.centerIn: parent; spacing: 1; visible: tile.width >= 120 && tile.height >= 60
              Text { textFormat: Text.PlainText; anchors.horizontalCenter: parent.horizontalCenter; text: String(dc.numOf(tile.modelData.name)) + " · " + tile.modelData.name; color: "#fff"; font.pixelSize: 11; font.bold: true }
              Text { anchors.horizontalCenter: parent.horizontalCenter; text: tile.l.w + " × " + tile.l.h + (tile.l.h > tile.l.w ? " portrait" : ""); color: "#b0ffffff"; font.pixelSize: 10 }
              Text { anchors.horizontalCenter: parent.horizontalCenter; text: "x " + tile.p.x + "  y " + tile.p.y; color: "#cc9be7ff"; font.pixelSize: 10 } }
          }
        }
        MouseArea {
          anchors.fill: parent; enabled: !dc.lock; cursorShape: map.dragName !== "" ? Qt.ClosedHandCursor : Qt.OpenHandCursor
          onPressed: function(m) {
            map.forceActiveFocus()
            var hit = ""; var best = -1
            for (var i = 0; i < dc.mons.length; i++) {
              var o = dc.mons[i], l = dc.logical(o), p = dc.posOf(o)
              var rx = (p.x - map.box.x) * map.sc, ry = (p.y - map.box.y) * map.sc, rw = Math.max(18, l.w * map.sc), rh = Math.max(18, l.h * map.sc)
              if (m.x >= rx && m.x <= rx + rw && m.y >= ry && m.y <= ry + rh) { var z = (dc.cur && dc.cur.name === o.name) ? 2 : 1; if (z > best) { best = z; hit = o.name } }
            }
            map.dragName = hit
            if (hit !== "") { dc.sel = hit; var q = dc.posOf(dc.byName(hit)); map.startX = q.x; map.startY = q.y; map.startMX = m.x; map.startMY = m.y }
          }
          onPositionChanged: function(m) {
            if (!pressed || map.dragName === "") return
            var nx = map.startX + (m.x - map.startMX) / map.sc, ny = map.startY + (m.y - map.startMY) / map.sc
            var s = (m.modifiers & Qt.AltModifier) ? { x: Math.round(nx), y: Math.round(ny) } : dc.snapped(map.dragName, nx, ny, 14 / map.sc)
            dc.setDraft(map.dragName, s.x, s.y)
          }
          onReleased: map.dragName = ""
        }
        Keys.onPressed: function(e) {
          var st = (e.modifiers & Qt.AltModifier) ? 1 : ((e.modifiers & Qt.ShiftModifier) ? 100 : 10)    // Alt = 1 pixel, plain = 10, Shift = 100
          if (e.key === Qt.Key_Up) { dc.nudge(0, -st); e.accepted = true }
          else if (e.key === Qt.Key_Down) { dc.nudge(0, st); e.accepted = true }
          else if (e.key === Qt.Key_Left) { dc.nudge(-st, 0); e.accepted = true }
          else if (e.key === Qt.Key_Right) { dc.nudge(st, 0); e.accepted = true }
          else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { dc.applyLayout(); e.accepted = true }
          else if (e.key === Qt.Key_Escape && dc.dirty) { dc.resetDraft(); e.accepted = true }
        }
      }
      Text { visible: !!dc.cur; width: parent.width; wrapMode: Text.Wrap; color: "#9be7ff"; font.pixelSize: 12
        text: dc.cur ? ("Picked: " + dc.numOf(dc.cur.name) + " · " + dc.cur.name + " · " + dc.logical(dc.cur).w + " × " + dc.logical(dc.cur).h + (dc.logical(dc.cur).h > dc.logical(dc.cur).w ? " (portrait)" : " (landscape)") + " · at x " + dc.curPos.x + ", y " + dc.curPos.y + (dc.dirty ? "   (not applied yet)" : "")) : "" }
      Text { visible: dc.mons.length > 1; width: parent.width; wrapMode: Text.Wrap; color: "#88ffffff"; font.pixelSize: 11
        text: Tr.t("Click a screen to pick it, drag it (it snaps to the edges and middles of the others), or use the arrow keys (Alt = one pixel, Shift = bigger steps; holding Alt while dragging turns the edge snapping off). Nothing changes on your screens until you press Apply layout.") }

      // one click: line the other screens up with the middle one (a preview first, then Apply layout)
      Column { width: parent.width; spacing: 6; visible: dc.mons.length > 1
        Head { text: Tr.t("Quick align (shows a preview first)") }
        Flow { width: parent.width; spacing: 6
          Chip { label: Tr.t("↕ Centre the side screens on the middle screen"); dim: !!dc.pend || dc.busy; onClicked: dc.alignSides("middles") }
          Chip { label: Tr.t("⤒ Line up all tops"); dim: !!dc.pend || dc.busy; onClicked: dc.alignSides("tops") }
          Chip { label: Tr.t("⤓ Line up all bottoms"); dim: !!dc.pend || dc.busy; onClicked: dc.alignSides("bottoms") } }
        Row { spacing: 8; topPadding: 4; visible: dc.dirty
          Chip { label: Tr.t("Apply layout"); on: true; dim: !!dc.pend || dc.busy; onClicked: dc.applyLayout() }
          Chip { label: Tr.t("Reset"); dim: !!dc.pend || dc.busy; onClicked: dc.resetDraft() }
          Text { height: 28; verticalAlignment: Text.AlignVCenter; color: "#ffcf8a"; font.pixelSize: 12; text: Tr.t("Not applied yet") } }
        Text { width: parent.width; wrapMode: Text.Wrap; color: "#88ffffff"; font.pixelSize: 11; text: Tr.t("To make the mouse cross on one line, centre them, then pick the screen that sits a little too high and press its +10 under Up–down (y) until it feels right.") }
      }

      // exact numbers + nudge
      Column { width: parent.width; spacing: 6; visible: !!dc.cur
        Row { spacing: 5
          Text { height: 28; width: 74; verticalAlignment: Text.AlignVCenter; color: "#fff"; font.pixelSize: 12; font.bold: true; text: Tr.t("Left–right (x)") }
          Chip { label: "−100"; dim: dc.lock; onClicked: dc.nudge(-100, 0) }
          Chip { label: "−10"; dim: dc.lock; onClicked: dc.nudge(-10, 0) }
          Chip { label: "−1"; dim: dc.lock; onClicked: dc.nudge(-1, 0) }
          Rectangle { width: 76; height: 28; radius: 8; color: "#0f1118"; border.color: xin.activeFocus ? "#4CC2FF" : "#33ffffff"
            TextInput { id: xin; anchors { fill: parent; leftMargin: 6; rightMargin: 6 } verticalAlignment: TextInput.AlignVCenter; horizontalAlignment: TextInput.AlignHCenter; color: "#fff"; font.pixelSize: 12
              inputMethodHints: Qt.ImhFormattedNumbersOnly; selectByMouse: true; readOnly: dc.lock
              text: String(dc.curPos.x); onEditingFinished: { var v = parseInt(text); if (!isNaN(v)) dc.setCoord("x", Math.max(-32000, Math.min(32000, v))); else text = String(dc.curPos.x) } } }
          Chip { label: "+1"; dim: dc.lock; onClicked: dc.nudge(1, 0) }
          Chip { label: "+10"; dim: dc.lock; onClicked: dc.nudge(10, 0) }
          Chip { label: "+100"; dim: dc.lock; onClicked: dc.nudge(100, 0) } }
        Row { spacing: 5
          Text { height: 28; width: 74; verticalAlignment: Text.AlignVCenter; color: "#fff"; font.pixelSize: 12; font.bold: true; text: Tr.t("Up–down (y)") }
          Chip { label: "−100"; dim: dc.lock; onClicked: dc.nudge(0, -100) }
          Chip { label: "−10"; dim: dc.lock; onClicked: dc.nudge(0, -10) }
          Chip { label: "−1"; dim: dc.lock; onClicked: dc.nudge(0, -1) }
          Rectangle { width: 76; height: 28; radius: 8; color: "#0f1118"; border.color: yin.activeFocus ? "#4CC2FF" : "#33ffffff"
            TextInput { id: yin; anchors { fill: parent; leftMargin: 6; rightMargin: 6 } verticalAlignment: TextInput.AlignVCenter; horizontalAlignment: TextInput.AlignHCenter; color: "#fff"; font.pixelSize: 12
              inputMethodHints: Qt.ImhFormattedNumbersOnly; selectByMouse: true; readOnly: dc.lock
              text: String(dc.curPos.y); onEditingFinished: { var v = parseInt(text); if (!isNaN(v)) dc.setCoord("y", Math.max(-32000, Math.min(32000, v))); else text = String(dc.curPos.y) } } }
          Chip { label: "+1"; dim: dc.lock; onClicked: dc.nudge(0, 1) }
          Chip { label: "+10"; dim: dc.lock; onClicked: dc.nudge(0, 10) }
          Chip { label: "+100"; dim: dc.lock; onClicked: dc.nudge(0, 100) } }
        Text { color: "#88ffffff"; font.pixelSize: 11; text: Tr.t("Up is smaller y. A screen can sit above or below the top line of its neighbours (negative numbers are fine).") }

        // line up with a neighbour
        Row { spacing: 6; visible: dc.mons.length > 1
          Text { height: 28; verticalAlignment: Text.AlignVCenter; color: "#fff"; font.pixelSize: 12; font.bold: true; text: Tr.t("Line up with") }
          Repeater { model: dc.mons.filter(function(m) { return dc.cur && m.name !== dc.cur.name })
            delegate: Chip { required property var modelData; label: modelData.name; on: dc.refScreen() && dc.refScreen().name === modelData.name; dim: dc.lock; onClicked: dc.refName = modelData.name } } }
        Flow { width: parent.width; spacing: 6; visible: dc.mons.length > 1
          Chip { label: Tr.t("⤒ tops");    dim: dc.lock; onClicked: dc.align("tops") }
          Chip { label: Tr.t("↕ middles"); dim: dc.lock; onClicked: dc.align("middles") }
          Chip { label: Tr.t("⤓ bottoms"); dim: dc.lock; onClicked: dc.align("bottoms") }
          Chip { label: Tr.t("⇤ left edges"); dim: dc.lock; onClicked: dc.align("lefts") }
          Chip { label: Tr.t("↔ centres");   dim: dc.lock; onClicked: dc.align("centres") }
          Chip { label: Tr.t("⇥ right edges"); dim: dc.lock; onClicked: dc.align("rights") } }
        Repeater { model: dc.mons.filter(function(m) { return dc.cur && m.name !== dc.cur.name })
          delegate: Column { required property var modelData; width: col.width; spacing: 4; visible: dc.curMirror === "none"
            property string other: modelData.name
            Text { textFormat: Text.PlainText; color: "#b0ffffff"; font.pixelSize: 12; text: Tr.t("Next to ") + modelData.name }
            Flow { width: parent.width; spacing: 6
              Repeater { model: [ { v: "left", t: "◀ left of it" }, { v: "right", t: "right of it ▶" }, { v: "above", t: "▲ above it" }, { v: "below", t: "▼ below it" } ]
                delegate: Chip { required property var modelData; property string o2: parent.parent.parent.other
                  label: modelData.t; on: dc.relTo(o2) === modelData.v; dim: dc.lock; onClicked: dc.arrange(modelData.v, o2) } } } } }

      }

      Item { width: 1; height: 1; visible: !!dc.cur && dc.cur.custom === true }
      Text { visible: !!dc.cur && dc.cur.custom === true; width: parent.width; wrapMode: Text.Wrap; color: "#ffcf8a"; font.pixelSize: 12
        text: Tr.t("This screen runs a custom mode that is set in your own Hyprland config. SnapDock leaves it exactly as it is, so nothing here is switchable. (Changing it means editing that config yourself.)") }

      Column { width: parent.width; spacing: 6; visible: !!dc.cur
        Text { color: "#b0ffffff"; font.pixelSize: 12; width: parent.width; wrapMode: Text.Wrap
          text: dc.cur ? ("Now: " + dc.cur.w + " × " + dc.cur.h + " at " + dc.fmtHz(dc.cur.hz) + "   ·   scale " + dc.cur.scale + "   ·   rotated " + (dc.cur.transform % 4) * 90 + "°" + (dc.cur.mirror !== "none" ? "   ·   mirrors " + dc.cur.mirror : "") + "   ·   at " + dc.cur.x + ", " + dc.cur.y) : "" }

        Head { text: Tr.t("Resolution") }
        Text { visible: dc.cur && dc.cur.modes.length === 0; width: parent.width; wrapMode: Text.Wrap; color: "#99ffffff"; font.pixelSize: 11; text: Tr.t("This screen does not list other sizes (a virtual screen), so only its current size is available.") }
        Flow { width: parent.width; spacing: 6
          Repeater { model: dc.cur ? dc.cur.modes : []
            delegate: Chip { required property var modelData; label: modelData.w + " × " + modelData.h; on: dc.curW === modelData.w && dc.curH === modelData.h
              dim: dc.lock; onClicked: dc.pickRes(modelData.w, modelData.h) } } }

        Head { text: Tr.t("Refresh rate") }
        Flow { width: parent.width; spacing: 6
          Repeater { model: dc.cur ? dc.ratesFor(dc.cur, dc.cur.w, dc.cur.h) : []
            delegate: Chip { required property var modelData; label: dc.fmtHz(modelData); on: Math.abs(dc.curHz - modelData) < 0.06
              dim: dc.lock; onClicked: dc.change(["mode=" + dc.modeStr(dc.cur.w, dc.cur.h, modelData)]) } } }

        Head { text: Tr.t("Rotation") }
        Flow { width: parent.width; spacing: 6
          Repeater { model: dc.rotations
            delegate: Chip { required property var modelData; label: modelData.t; on: dc.curRot === modelData.v
              dim: dc.lock; onClicked: dc.change(["transform=" + modelData.v]) } } }

        Head { text: Tr.t("Scale") }
        Flow { width: parent.width; spacing: 6
          Repeater { model: dc.scales
            delegate: Chip { required property var modelData; label: Math.round(modelData * 100) + "%"; on: Math.abs(dc.curScale - modelData) < 0.06
              dim: dc.lock; onClicked: dc.change(["scale=" + modelData]) } } }

        Head { visible: dc.mons.length > 1; text: Tr.t("Mirror") }
        Flow { visible: dc.mons.length > 1; width: parent.width; spacing: 6
          Chip { label: Tr.t("Not mirrored"); on: dc.cur && dc.cur.mirror === "none"; dim: dc.lock; onClicked: dc.change(["mirror=none"]) }
          Repeater { model: dc.mons.filter(function(m) { return dc.cur && m.name !== dc.cur.name })
            delegate: Chip { required property var modelData; label: Tr.t("Show ") + modelData.name; on: dc.curMirror === modelData.name
              dim: dc.lock; onClicked: dc.change(["mirror=" + modelData.name]) } } }

        Row { spacing: 6; topPadding: 8
          Chip { label: Tr.t("Remember this layout"); on: dc.remembered; dim: dc.dirty; onClicked: { sv.run(["sd-displays", "save"]) } }
        }
        Text { width: parent.width; wrapMode: Text.Wrap; color: "#88ffffff"; font.pixelSize: 11
          text: Tr.t("Remembering keeps every screen's size, rotation, scale and place (including its up-down offset) by the screen itself, not by the order they were plugged in, and puts them back if they drift. Apply your layout first, then remember it.") }
      }
      Text { visible: dc.mons.length > 0 && dc.msg !== ""; width: parent.width; wrapMode: Text.Wrap; color: dc.msgBad ? "#ffb4a8" : "#9be7a8"; font.pixelSize: 12; text: dc.msg }
    }
  }
  // a thin scroll marker on the right edge, so it is obvious when there is more below
  Rectangle { visible: fl.contentHeight > fl.height + 2; x: parent.width - 3; y: fl.visibleArea.yPosition * fl.height; width: 3; height: Math.max(24, fl.visibleArea.heightRatio * fl.height); radius: 2; color: "#66ffffff" }

  // "Keep these settings?" — no answer in 15 seconds puts the old ones back
  Rectangle {
    visible: !!dc.pend
    anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
    height: 56; radius: 12; color: "#262b3b"; border.color: "#cc4CC2FF"
    Text { x: 14; anchors.verticalCenter: parent.verticalCenter; color: "#fff"; font.pixelSize: 13; text: Tr.t("Keep these settings?  Going back in ") + dc.keepLeft + " s" }
    Row { anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter } spacing: 6
      Chip { label: Tr.t("Undo"); onClicked: dc.undo() }
      Chip { label: Tr.t("Keep"); on: true; onClicked: dc.keep() } }
  }

  // QA hooks (the test suite drives the card without a mouse). The picture hook writes only /tmp/snapdock-qa-<name>.png (the dev PC's session is locked,
  // so a screen capture shows the lock screen; the card draws itself into the file instead).
  function qaShot(path: string): string {
    if (!/^\/tmp\/snapdock-qa-[A-Za-z0-9._-]{1,40}\.png$/.test(path)) return "refused"
    face.grabToImage(function(r) { r.saveToFile(path) }); return "ok"
  }
  function qaInfo() {
    var dr = {}; for (var k in draft) dr[k] = draft[k]
    return JSON.stringify({ open: open, sel: sel, mons: mons.length, pend: !!pend, pendN: pend ? pend.length : 0, keepLeft: keepLeft, msg: msg, dirty: dirty, draft: dr, busy: busy,
      all: mons.map(function(m) { return { name: m.name, x: m.x, y: m.y, w: m.w, h: m.h, transform: m.transform, scale: m.scale } }),
      cur: cur ? { name: cur.name, w: cur.w, h: cur.h, hz: cur.hz, scale: cur.scale, transform: cur.transform, mirror: cur.mirror, x: cur.x, y: cur.y, custom: cur.custom === true } : null })
  }
  function qaDo(what: string, a: string, b: string): string {
    if (what === "select") { sel = a; return "ok" }
    if (what === "change") { change(a.split(",").filter(function(s) { return s.length })); return "ok" }
    if (what === "keep") { keep(); return "ok" }
    if (what === "undo") { undo(); return "ok" }
    if (what === "expire") { keepLeft = 1; return "ok" }
    if (what === "identify") { root.identifyOn = true; idT.restart(); return "ok" }
    if (what === "nudge") { nudge(parseInt(a), parseInt(b)); return "ok" }
    if (what === "setx") { setCoord("x", parseInt(a)); return "ok" }
    if (what === "sety") { setCoord("y", parseInt(a)); return "ok" }
    if (what === "align") { if (b) refName = b; align(a); return "ok" }
    if (what === "drag") {                       // a: screen name, b: "dx,dy" in layout pixels: moves like the mouse does, with snapping
      var m = byName(a); if (!m) return "no screen"
      var d = b.split(","), p = posOf(m), s = snapped(a, p.x + parseInt(d[0]), p.y + parseInt(d[1]), 14 / Math.max(0.05, map.sc))
      sel = a; setDraft(a, s.x, s.y); return "ok" }
    if (what === "alignsides") { alignSides(a); return "ok" }
    if (what === "apply") { applyLayout(); return "ok" }
    if (what === "reset") { resetDraft(); return "ok" }
    return "?"
  }
}
