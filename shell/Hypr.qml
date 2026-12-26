// Shared Hyprland window-control helpers. Production code path — used by the
// dock AND by the integration test harness (tests/snap.qml), so a snap/minimize/
// close/maximize is verified by running the exact code the dock runs.
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import "snaplib.js" as Snap

QtObject {
  id: hy
  property double lastDispAt: 0   // when this dock last asked the compositor to do something (window events right after that are ours, not a person dragging)
  property var minSrc: ({})   // address -> source workspace (restore-from-minimize)

  function log(m) { console.log("[snapdock] " + m) }
  function addr(t) { var a = safeAddr("0x" + (t ? t.address : "")); return a }
  // SECURITY: Hyprland's dispatcher takes Lua source. Every value placed inside such a string must be a plain token, never free text: an address is
  // hex, a monitor name is a connector name (letters, digits, - _ . : only). Anything else is refused here, so a hostile monitor/window name
  // (a virtual output can be named anything by whoever creates it) can never close a quote and add code of its own.
  function safeAddr(a) { return /^0x[0-9a-fA-F]{1,16}$/.test(String(a)) ? String(a) : "" }
  function safeWs(w) { return /^[A-Za-z0-9][A-Za-z0-9._:-]{0,63}$/.test(String(w)) ? String(w) : "" }          // a workspace name (numbers, or special:<name>)
  function safeMon(m) { return /^[A-Za-z0-9][A-Za-z0-9._:-]{0,63}$/.test(String(m)) ? String(m) : "" }
  function disp(req) {
    // belt and braces: the finished request may contain only the function call shapes this dock uses and no statement separators or other calls
    if (typeof req !== "string" || req.length > 400 || !/^hl\.dsp\.[a-z_.]+\(\{[^;\n\r`\\]*\}\)$/.test(req) || /hl\.(exec|dispatch|plugin|eval|bind|config)|exec_cmd|exec_raw|os\.|io\.|require|load|dofile/.test(req.replace(/^hl\.dsp\./, ""))) {
      log("hypr: REFUSED a dispatch that did not look like one of ours: " + String(req).substring(0, 80)); return
    }
    lastDispAt = Date.now(); Hyprland.dispatch(req); log("hypr: " + req); refreshSoon.restart()
  }
  // anything the dock moves, snaps or closes: read the windows again a moment later, so every window handle follows
  property bool holdRefresh: false     // set while a window is being dragged: nothing may re-read the window list under the pointer
  property Timer refreshSoon: Timer { interval: 220; onTriggered: { if (!hy.holdRefresh) Hyprland.refreshToplevels() } }
  function wsName() { return Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.name : "1" }

  function closeWin(t) {
    disp('hl.dsp.window.close({ window = "address:' + addr(t) + '" })')
  }
  function minimizeWin(t) {
    minSrc[t.address] = t.workspace ? t.workspace.name : wsName()
    disp('hl.dsp.window.move({ workspace = "special:sd4-minimized", follow = false, window = "address:' + addr(t) + '" })')
  }
  function restoreWin(t) {
    disp('hl.dsp.window.move({ workspace = "' + (safeWs(minSrc[t.address] || wsName()) || "1") + '", follow = false, window = "address:' + addr(t) + '" })')
    disp('hl.dsp.focus({ window = "address:' + addr(t) + '" })')
  }
  function focusWin(t) { disp('hl.dsp.focus({ window = "address:' + addr(t) + '" })') }
  function isMinimized(t) { return t.workspace && t.workspace.name === "special:sd4-minimized" }
  function isMaximized(t) { var g = geomOf(t); return !!g && g.fullscreen === 1 }
  // ---- every snap reads the LIVE state first ----
  // Quickshell's Hyprland objects are caches that refresh a moment AFTER things change (measured on the Dell: a reserved area
  // 3 px off, a fullscreen window not yet seen as fullscreen, a second snap aimed at the old monitor). So a snap never decides
  // from the cache: it asks the compositor (`hyprctl -j monitors` + `clients`, local, ~10 ms), then computes and dispatches in the
  // same step. Callbacks queued together run in order against the same fresh data; placements are remembered for 1.5 s so the
  // second of two quick snaps already knows where the first put the window.
  property var _live: null                      // { t, mons: [...], byAddr: { "0x..": clientObject } }
  property var _waiting: []                     // callbacks waiting for the next fresh snapshot
  function liveFresh() { return _live && Date.now() - _live.t < 400 }
  function withLive(cb) { _waiting = _waiting.concat([cb]); liveProc.running = true }
  function normMonitor(o) { return { name: o.name, id: o.id, x: o.x, y: o.y, width: o.width, height: o.height, scale: o.scale, transform: o.transform, reserved: o.reserved || [0, 0, 0, 0], disabled: o.disabled } }
  property var _liveProc: Process {
    id: liveProc
    command: ["sh", "-c", "hyprctl -j monitors; printf '\\n@@@\\n'; hyprctl -j clients"]
    stdout: StdioCollector { onStreamFinished: {
      var parts = text.split("\n@@@\n"), mons = [], by = {}
      try {
        var m = JSON.parse(parts[0]); for (var i = 0; i < m.length; i++) if (!m[i].disabled) mons.push(hy.normMonitor(m[i]))
        var c = JSON.parse(parts[1]); for (var k = 0; k < c.length; k++) by["0x" + c[k].address.replace(/^0x/, "")] = c[k]
      } catch (e) { hy.log("live: unreadable compositor state (" + e + ") - using the cache"); mons = [] }
      if (mons.length) hy._live = { t: Date.now(), mons: mons, byAddr: by }
      var todo = hy._waiting; hy._waiting = []
      for (var n = 0; n < todo.length; n++) { try { todo[n]() } catch (e2) { hy.log("snap step failed: " + e2) } }
    } }
  }
  function liveClient(t) { return _live && _live.byAddr[addr(t)] ? _live.byAddr[addr(t)] : null }
  function forget(t) { var p = placed; delete p[addr(t)]; placed = p }
  // Hyprland's fullscreen{maximized} is a TOGGLE (0 <-> 1): decide from the live state, never from the cache
  // Callbacks queued together share ONE snapshot, so every toggle writes the new state back into it (`c.fullscreen`): the next step
  // in the same batch then sees the window as it now is and does not toggle it back (a picker snap used to un-maximize twice).
  function maximizeWin(t) {   forget(t); withLive(function() { var c = liveClient(t); var cur = c ? (c.fullscreen || 0) : 0
      if (cur === 1) return
      if (cur === 2) disp('hl.dsp.window.fullscreen({ mode = "fullscreen", window = "address:' + addr(t) + '" })')
      disp('hl.dsp.window.fullscreen({ mode = "maximized", window = "address:' + addr(t) + '" })'); if (c) c.fullscreen = 1; Hyprland.refreshToplevels() }) }
  function unmaximizeWin(t) { forget(t); withLive(function() { var c = liveClient(t); var cur = c ? (c.fullscreen || 0) : 0
      if (cur === 0) return
      disp('hl.dsp.window.fullscreen({ mode = "' + (cur === 2 ? "fullscreen" : "maximized") + '", window = "address:' + addr(t) + '" })'); if (c) c.fullscreen = 0; Hyprland.refreshToplevels() }) }

  // show desktop: every window of the CURRENT workspace goes to the special workspace; again = they return where they came from
  property var deskHidden: []
  function showDesktop() {
    if (deskHidden.length > 0) {
      for (var i = 0; i < deskHidden.length; i++) {
        var d = deskHidden[i]
        disp('hl.dsp.window.move({ workspace = "' + (safeWs(d.ws) || "1") + '", follow = false, window = "address:' + safeAddr(d.addr) + '" })')
      }
      deskHidden = []; log("showDesktop: restored"); return "restored"
    }
    var ts = Hyprland.toplevels.values, out = [], ws = Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : -1
    for (var k = 0; k < ts.length; k++) {
      var t = ts[k], o = t.lastIpcObject
      if (!o || !o.mapped || !o.workspace || o.workspace.id !== ws || isMinimized(t)) continue
      out.push({ addr: addr(t), ws: safeWs(o.workspace.name) || "1" })
    }
    for (var j = 0; j < out.length; j++) disp('hl.dsp.window.move({ workspace = "special:sd4-desktop", follow = false, window = "address:' + safeAddr(out[j].addr) + '" })')
    deskHidden = out; log("showDesktop: hid " + out.length); return "hid " + out.length
  }

  // ---- monitors: the geometry the snap engine works from (Hyprland's own numbers, per monitor) ----
  // Hyprland reports each monitor's mode, scale, rotation (transform) and the space bars/docks reserve. The engine (snaplib.js)
  // turns that into logical rectangles; nothing here guesses from the screen's index or from "the first monitor".
  // ROOT CAUSE of "a snapped window goes under the bar / the dock": this list came only from Quickshell's cache (lastIpcObject), and the
  // cache does NOT refresh when a bar or dock changes the space it reserves (no monitor event, no layer open/close). The reserved area
  // was whatever it was when the cache was last filled, often 0 (before the bar or the dock existed). The compositor's own answer,
  // read a moment ago by withLive(), always wins; the cache is only the fallback for readers that never asked.
  function monitors() {
    if (liveFresh() && _live.mons.length) return _live.mons
    var ms = Hyprland.monitors.values, out = []
    for (var i = 0; i < ms.length; i++) {
      var o = ms[i].lastIpcObject
      if (!o || o.disabled) continue
      out.push({ name: o.name, id: o.id, x: o.x, y: o.y, width: o.width, height: o.height, scale: o.scale, transform: o.transform, reserved: o.reserved || [0, 0, 0, 0] })
    }
    return out
  }
  // ---- workspaces per screen ----
  // Omarchy gives every screen its OWN workspaces 1-10 (a block of ten: first screen 1-10, next 11-20, ...). Which block a screen owns is in Omarchy's
  // own state file; "workspace 2 on this screen" is block * 10 + 2. Read-only here: the file is data (a number, a connector name, an identity).
  property var wsBlocks: ({})
  readonly property string wsBlocksPath: (Quickshell.env("XDG_STATE_HOME") || ((Quickshell.env("HOME") || "") + "/.local/state")) + "/omarchy/monitors/workspaces"
  property FileView _wsFile: FileView {
    path: hy.wsBlocksPath
    watchChanges: true
    onFileChanged: reload()
    onLoaded: {
      var out = {}, ls = text().split("\n")
      for (var i = 0; i < ls.length && i < 64; i++) {
        var f = ls[i].split("\t")
        if (f.length >= 2 && /^\d{1,3}$/.test(f[0]) && f[1] !== "" && safeMon(f[1]) !== "") out[f[1]] = parseInt(f[0])
      }
      hy.wsBlocks = out
    }
  }
  function monitorBlock(name) {
    if (wsBlocks[name] !== undefined) return wsBlocks[name]
    var ms = Hyprland.monitors.values       // no entry in Omarchy's file (another desktop, a new screen): the block of the workspace the screen shows now
    for (var i = 0; i < ms.length; i++) {
      var o = ms[i].lastIpcObject
      if (o && o.name === name && o.activeWorkspace && o.activeWorkspace.id > 0) return Math.floor((o.activeWorkspace.id - 1) / 10)
    }
    return 0
  }
  function slotId(monName, slot) { var n = parseInt(slot); return (n >= 1 && n <= 10) ? monitorBlock(monName) * 10 + n : -1 }
  // the slot (1-10) the screen shows now, and how many windows each slot holds: what the drop strip draws
  function slotsOf(monName) {
    var b = monitorBlock(monName), out = [], ms = Hyprland.monitors.values, act = -1
    for (var i = 0; i < ms.length; i++) { var o = ms[i].lastIpcObject; if (o && o.name === monName && o.activeWorkspace) act = o.activeWorkspace.id }
    var ts = Hyprland.toplevels.values, cnt = {}
    for (var j = 0; j < ts.length; j++) { var w = ts[j].lastIpcObject; if (w && w.mapped && w.workspace && w.workspace.id > 0) cnt[w.workspace.id] = (cnt[w.workspace.id] || 0) + 1 }
    for (var k = 1; k <= 10; k++) { var id = b * 10 + k; out.push({ slot: k, id: id, n: cnt[id] || 0, active: id === act }) }
    return out
  }
  // send a window to slot N of screen `monName` (the window's own screen when empty). follow = go there too.
  function sendToSlot(t, monName, slot, follow) {
    if (!t) return "no window"
    var m = monName || (monitorOf(t) ? monitorOf(t).name : "")
    var id = slotId(m, slot)
    if (id < 1) return "bad workspace"
    var a = addr(t); if (a === "") return "no window"
    // like Omarchy's own "move window to workspace": a workspace of this screen's block that is sitting on ANOTHER screen is brought home first
    var sm = safeMon(m)
    var wsl = Hyprland.workspaces.values
    for (var i = 0; i < wsl.length; i++) {
      var wo = wsl[i].lastIpcObject
      if (wo && wo.id === id && wo.monitor && wo.monitor !== m && sm !== "") { disp('hl.dsp.workspace.move({ workspace = "' + Math.round(id) + '", monitor = "' + sm + '" })'); break }
    }
    disp('hl.dsp.window.move({ workspace = "' + Math.round(id) + '", follow = ' + (follow ? "true" : "false") + ', window = "address:' + a + '" })')
    return "sent to workspace " + slot + " (" + id + ") of " + m
  }
  function monitorByName(name) { var m = monitors(); for (var i = 0; i < m.length; i++) if (m[i].name === name) return m[i]; return null }
  // the monitor a window is on = the one holding its CENTRE (not the one Hyprland last assigned: that can be stale)
  // lastIpcObject is a CACHE that refreshes asynchronously: right after a window was moved it still describes the old place, and a
  // second snap then targeted the old monitor (the "window is thrown to the other screen" bug, reproduced on the Dell). So every
  // placement is remembered for 1.5 s as the window's truth (address -> {mon, x, y, w, h, t}); readers prefer it while it is fresh.
  property var placed: ({})
  function remember(t, mon, x, y, w, h) { var p = placed; p[addr(t)] = { mon: mon, x: x, y: y, w: w, h: h, t: Date.now(), pid: t.lastIpcObject ? t.lastIpcObject.pid : undefined }; placed = p }
  function fresh(t) {
    var p = placed[addr(t)]
    if (!p || Date.now() - p.t >= 1500) return null
    // Hyprland window addresses are POINTERS and are reused once a window closes: never trust a memory that belongs to another
    // window. A memory also carries the window's pid; if that differs, it is somebody else's.
    var o = t.lastIpcObject
    if (o && p.pid !== undefined && o.pid !== p.pid) return null
    return p
  }
  function dropMemory(hexNoPrefix) { var k = "0x" + hexNoPrefix, p = placed; if (p[k] !== undefined) { delete p[k]; placed = p } }
  function geomOf(t) {      // { at:[x,y], size:[w,h], monitor: id, fullscreen, floating } as best known right now
    var f = fresh(t)
    var o = (liveFresh() && liveClient(t)) || (t && t.lastIpcObject)
    if (!o) return null
    if (!f) return o
    // The memory knows where WE put the window; it must never hide a change the compositor made since (the user pressed
    // F11, an app went fullscreen): fullscreen always comes from the live/cached object, only position and size from memory.
    if ((o.fullscreen || 0) > 0) return o
    var m = monitorByName(f.mon)
    return { at: [f.x, f.y], size: [f.w, f.h], monitor: m ? m.id : o.monitor, fullscreen: 0, floating: true, workspace: o.workspace, class: o.class, mapped: o.mapped, pid: o.pid }
  }
  function monitorOf(t) {
    var g = geomOf(t)
    return g ? Snap.monitorOfWindow(monitors(), g) : null
  }
  function screenFor(t) {   // kept for older callers: the Quickshell screen of the window's monitor
    var m = monitorOf(t), sc = Quickshell.screens
    if (m) for (var i = 0; i < sc.length; i++) if (sc[i].name === m.name) return sc[i]
    return sc.length ? sc[0] : null
  }
  function usable(s) {      // a Quickshell screen (or monitor name) -> the area a window may use
    if (!s) return null
    var m = monitorByName(s.name || s)
    return m ? Snap.usable(m) : null
  }
  function usableRect(t) { var m = monitorOf(t); return m ? Snap.usable(m) : null }
  function zoneOf(t, zone) { var m = monitorOf(t); return m ? Snap.zoneRect(m, zone) : null }

  // Put window t at (x,y,w,h) on monitor `mon` (name). The order matters and was measured on the Dell:
  //   writing coordinates alone leaves Hyprland thinking the window still belongs to its OLD monitor/workspace, so the
  //   next snap threw it to the wrong screen. So: assign it to the target monitor FIRST (only if it is not there), then
  //   float, resize and move, then ask Hyprland where it really is.
  function placeOn(t, mon, x, y, w, h) {
    var a = addr(t), o = geomOf(t)
    if (o && (o.fullscreen || 0) > 0) { disp('hl.dsp.window.fullscreen({ mode = "' + (o.fullscreen === 1 ? "maximized" : "fullscreen") + '", window = "address:' + a + '" })'); var lc = liveClient(t); if (lc) lc.fullscreen = 0 }
    var cur = o && o.monitor !== undefined ? o.monitor : -1, target = monitorByName(mon)
    if (!target) return false
    if (cur !== target.id) { var sm = safeMon(mon); if (sm !== "") disp('hl.dsp.window.move({ monitor = "' + sm + '", window = "address:' + a + '" })') }
    disp('hl.dsp.window.float({ action = "enable", window = "address:' + a + '" })')
    disp('hl.dsp.window.resize({ x = ' + Math.round(w) + ', y = ' + Math.round(h) + ', relative = false, window = "address:' + a + '" })')
    disp('hl.dsp.window.move({ x = ' + Math.round(x) + ', y = ' + Math.round(y) + ', relative = false, window = "address:' + a + '" })')
    remember(t, mon, Math.round(x), Math.round(y), Math.round(w), Math.round(h))
    Hyprland.refreshToplevels()
    return true
  }
  // snap to a rectangle on the window's OWN monitor (centre rule). Used by older callers with absolute coordinates.
  function snapWin(t, x, y, w, h) {
    var m = Snap.pickMonitor(monitors(), x + w / 2, y + h / 2)
    if (!m) return false
    return placeOn(t, m.name, x, y, w, h)
  }
  // snap to a named zone of a chosen monitor (default: the window's own). zone = left|right|top|bottom|tl|tr|bl|br|third1..3|twothirdsA/B|max|restore
  function snapZone(t, zone, monName) {
    if (zone === "maximize" || zone === "max") { maximizeWin(t); return }
    if (zone === "restore")  { unmaximizeWin(t); return }
    withLive(function() {
      var m = monName ? monitorByName(monName) : monitorOf(t)
      if (!m) return
      var r = Snap.zoneRect(m, zone); if (!r) return
      placeOn(t, m.name, r.x, r.y, r.w, r.h)
    })
  }
  function shapeOf(m) { return Snap.shape(m) }
  function usableOf(m) { return Snap.usable(m) }
  function layoutsFor(m) { return Snap.layouts(m) }
  function edgeZoneAt(m, px, py) { return Snap.edgeZone(m, px, py, 8, 80) }
  function pickMonitorAt(px, py) { return Snap.pickMonitor(monitors(), px, py) }
  // a normalised zone [x,y,w,h] of a layout on monitor `monName`
  function snapNorm(t, z, monName) {
    if (z[2] >= .999 && z[3] >= .999) { maximizeWin(t); return }
    withLive(function() {
      var m = monName ? monitorByName(monName) : monitorOf(t)
      if (!m) return
      var r = Snap.normRect(m, z)
      placeOn(t, m.name, r.x, r.y, r.w, r.h)
    })
  }
  function sendToMonitor(t, monName) { withLive(function() { _sendNow(t, monName) }); return true }
  function _sendNow(t, monName) {
    var from = monitorOf(t), to = monitorByName(monName), o = geomOf(t)
    if (!from || !to || !o) return false
    var fr = Snap.usable(from), tu = Snap.usable(to)
    if ((o.fullscreen || 0) > 0) { { var sn = safeMon(to.name); if (sn !== "") disp('hl.dsp.window.move({ monitor = "' + sn + '", window = "address:' + addr(t) + '" })') }; return true }
    var rx = (o.at[0] - fr.x) / fr.w, ry = (o.at[1] - fr.y) / fr.h, rw = o.size[0] / fr.w, rh = o.size[1] / fr.h
    var w = Math.min(tu.w, Math.max(200, Math.round(rw * tu.w))), h = Math.min(tu.h, Math.max(150, Math.round(rh * tu.h)))
    var x = Math.max(tu.x, Math.min(tu.x + tu.w - w, Math.round(tu.x + rx * tu.w))), y = Math.max(tu.y, Math.min(tu.y + tu.h - h, Math.round(tu.y + ry * tu.h)))
    return placeOn(t, to.name, x, y, w, h)
  }

  // ---- auto-halves: a window that opens on top of ONE big window pairs with it, left | right ----
  // The case: Hermes is floating ~full-screen (or maximized/fullscreen); a new app opens tiled UNDER it
  // and the user never sees it. With exactly one other covering window on that workspace, put the old
  // one on the left half and the new one on the right (usable area: bar/dock reserved space excluded).
  // 0 other windows -> nothing to pair; 2+ others -> already a layout the user built, leave it (snap
  // assist's job); a new window that is itself floating (dialog / rule-floated) is never moved.
  function coversScreen(t, u) {
    var o = t.lastIpcObject; if (!o || !o.size || !u) return false
    return (o.fullscreen || 0) > 0 || (o.size[0] * o.size[1]) >= 0.8 * u.w * u.h
  }
  // ---- two or more windows already open: a new TILED window opens under the floating / maximized ones and is never seen ----
  // Acts only when the new window is really hidden (floating or fullscreen/maximized windows together cover >= 60% of it).
  // Exactly two big windows are already there -> the three of them take the three zones of the screen (columns on a landscape screen,
  // rows on a portrait one), in the order they sit on the screen, the new one last. More than two -> a layout the user built:
  // the new window just comes up on top, centred, and takes focus. Never touches a window that is itself floating (a dialog).
  function rectArea(o) { return (o && o.size) ? o.size[0] * o.size[1] : 0 }
  function coveredFrac(a, list) {       // share of window a's area covered by the union of the windows in list (12 x 8 sample grid)
    if (!a || !a.at || !a.size || a.size[0] <= 0 || a.size[1] <= 0) return 0
    var n = 0, hit = 0, gx, gy, k
    for (gx = 0; gx < 12; gx++) for (gy = 0; gy < 8; gy++) {
      var px = a.at[0] + (gx + 0.5) * a.size[0] / 12, py = a.at[1] + (gy + 0.5) * a.size[1] / 8
      n++
      for (k = 0; k < list.length; k++) {
        var b = list[k]
        if (b && b.at && b.size && px >= b.at[0] && px < b.at[0] + b.size[0] && py >= b.at[1] && py < b.at[1] + b.size[1]) { hit++; break }
      }
    }
    return n > 0 ? hit / n : 0
  }
  function autoThird(nt, others) {
    var no = nt.lastIpcObject, u = usableRect(nt), mon = monitorOf(nt)
    if (!u || !mon) return "no screen"
    var big = [], over = [], i
    for (i = 0; i < others.length; i++) {
      var o = others[i].lastIpcObject
      if (rectArea(o) >= 0.25 * u.w * u.h || (o.fullscreen || 0) > 0) big.push(others[i])
      if (o.floating || (o.fullscreen || 0) > 0) over.push(o)
    }
    if (coveredFrac(no, over) < 0.6) return "new window is visible"
    var portrait = Snap.shape(mon) === "portrait"
    if (big.length === 2) {
      big.sort(function(x, y) { var p = x.lastIpcObject.at, q = y.lastIpcObject.at; return portrait ? (p[1] - q[1]) : (p[0] - q[0]) })
      for (i = 0; i < 2; i++) {
        var fs = (big[i].lastIpcObject.fullscreen || 0)
        if (fs === 1) disp('hl.dsp.window.fullscreen({ mode = "maximized", window = "address:' + addr(big[i]) + '" })')
        else if (fs === 2) disp('hl.dsp.window.fullscreen({ mode = "fullscreen", window = "address:' + addr(big[i]) + '" })')
      }
      snapZone(big[0], "third1", mon.name); snapZone(big[1], "third2", mon.name); snapZone(nt, "third3", mon.name)
      disp('hl.dsp.focus({ window = "address:' + addr(nt) + '" })')
      return "three-zone"
    }
    // a bigger pile: do not rearrange it, only make sure the new window is seen
    var w = Math.round(Math.min(u.w * 0.7, 1200)), h = Math.round(Math.min(u.h * 0.7, 900))
    disp('hl.dsp.window.float({ action = "enable", window = "address:' + addr(nt) + '" })')
    placeOn(nt, mon.name, Math.round(u.x + (u.w - w) / 2), Math.round(u.y + (u.h - h) / 2), w, h)
    disp('hl.dsp.window.bring_to_top({ window = "address:' + addr(nt) + '" })')
    disp('hl.dsp.focus({ window = "address:' + addr(nt) + '" })')
    return "raised"
  }
  // returns a short reason string (for logs/tests); acts only when it returns "paired"
  function autoHalve(newAddr, toplevels) {
    var nt = null, i
    for (i = 0; i < toplevels.length; i++) if (addr(toplevels[i]) === newAddr) { nt = toplevels[i]; break }
    if (!nt || !nt.lastIpcObject) return "new window not found"
    var no = nt.lastIpcObject
    if (no.floating) return "new window is floating (dialog/rule)"
    if (!no.workspace || no.workspace.id < 0) return "new window on special workspace"
    if (!no.class) return "no class"
    var others = []
    for (i = 0; i < toplevels.length; i++) {
      var t = toplevels[i], o = t.lastIpcObject
      if (t === nt || !o || !o.mapped || o.hidden || !o.workspace) continue
      if (o.workspace.id !== no.workspace.id || isMinimized(t)) continue
      others.push(t)
    }
    if (others.length >= 2) return autoThird(nt, others)
    if (others.length !== 1) return "others=" + others.length
    var old = others[0], u = usableRect(nt)
    if (!u) return "no screen"
    // Hyprland can already have swapped them by now (new_window_takes_over_fullscreen): the old window dropped out of
    // maximize into a tile and the NEW one came up maximized over it. Pair those too, but only for plain maximize
    // (never a real fullscreen app) and only when the old window still takes up a large part of the screen.
    var swapped = !coversScreen(old, u) && (no.fullscreen || 0) === 1 && old.lastIpcObject.size
                  && (old.lastIpcObject.size[0] * old.lastIpcObject.size[1]) >= 0.3 * u.w * u.h
    if (swapped) disp('hl.dsp.window.fullscreen({ mode = "maximized", window = "address:' + addr(nt) + '" })')
    else if (!coversScreen(old, u)) return "other window does not cover the screen"
    var fs = (old.lastIpcObject.fullscreen || 0)
    if (fs === 1) disp('hl.dsp.window.fullscreen({ mode = "maximized", window = "address:' + addr(old) + '" })')
    else if (fs === 2) disp('hl.dsp.window.fullscreen({ mode = "fullscreen", window = "address:' + addr(old) + '" })')
    var mon = monitorOf(nt); if (!mon) return "no screen"
    var portrait = Snap.shape(mon) === "portrait"
    snapZone(old, portrait ? "top" : "left", mon.name)
    snapZone(nt, portrait ? "bottom" : "right", mon.name)
    disp('hl.dsp.focus({ window = "address:' + addr(nt) + '" })')
    return "paired"
  }
}
