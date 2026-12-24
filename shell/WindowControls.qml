// Window controls + drag-to-edge, drawn by the dock (a Quickshell overlay). NO compositor plugin and no Hyprland config.
//
//  1. A small glass pill sits centred on the TOP edge of the focused floating or tiled window, on the screen it is on:
//        [ ⠿ grip ]  [ – minimize ]  [ ▢ maximize / restore ]  [ ▦ layouts ]
//     Hover ▢ or ▦ for a moment: a flyout shows the layouts for THAT screen's shape (landscape: halves, thirds, quarters...;
//     portrait: top/bottom, thirds, quarters, top + two below...). Click a spot: the window goes there, on that screen.
//  2. Drag the grip: the window follows the pointer; near a screen edge a preview of the target zone appears
//     (top = full, sides = half, corners = quarter, bottom edge of a portrait screen = bottom half). Rest at the top for a moment
//     and the layout choices open under the pointer. Let go over a spot (or the preview) and it snaps.
//  3. An ordinary drag (Super+drag, an app's own title bar) is watched too: when the window is being moved and the pointer
//     rests in an edge zone, the same preview shows and the window snaps after a short rest.
//
// Idle cost: nothing runs while no window is focused and nothing is dragged (no timers, no polling). Off in light mode for the
// watcher (the pill and the grip still work); animations are off with the animation switch.
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import "snaplib.js" as Snap

Scope {
  id: wc
  required property var root
  readonly property var hy: root.hy

  // ---- the window the pill belongs to ----
  property var qaTl: null             // QA only: point the pill at a chosen window (a locked test session grants no focus)
  // The pill belongs to the window whose slim handle the pointer is on (or that is being dragged / has its layouts open). Every window has such a
  // handle (see "the slim handle" below), focused or not; nothing floats over a window the pointer is not near.
  property var hoverTl: null
  property int hoverCount: 0
  property var tl: qaTl ? qaTl : hoverTl
  readonly property var o: tl && tl.lastIpcObject ? tl.lastIpcObject : null
  readonly property bool eligible: !!o && o.mapped === true && o.hidden !== true && !hy.isMinimized(tl) && o.class !== "" && wc.root.winControls
  property bool gripping: false       // the grip is being dragged
  onGrippingChanged: hy.holdRefresh = gripping
  property var spots: ({})            // QA only: where each layout zone of the open flyout is on screen
  property bool dragged: false        // a press on a pill button turned into a drag (so it must not also click)
  property bool flyoutOn: false
  property bool pillHover: false
  property string flyoutKind: ""      // "layouts"
  property string previewZone: ""     // zone name shown in the preview ("" = none)
  property string previewMon: ""
  property var previewRect: null
  property bool layoutsOpenByDwell: false     // (kept for older callers; the drag picker below replaces the dwell menu)
  property var picker: null                   // the SnapPicker (snap assist after a drop)
  // ---- the Windows-11 style drag picker: a panel drops from the top-centre of the monitor under the pointer ----
  property string pickerMon: ""               // monitor the panel is shown on ("" = hidden)
  property var pickerG: null                  // Snap.pickerGeom of that monitor
  property var pickerHit: null                // { li, id, spot, norm } of the zone under the pointer
  property var previewPick: null              // same + mon, while previewZone === "pick"
  property var drag: null             // { addr, offX, offY, startW, startH, mon }
  // ---- derived from the window's own screen (never from monitor order) ----
  readonly property var curMon: o ? hy.monitorOf(tl) : null
  readonly property string curShape: curMon ? Snap.shape(curMon) : "landscape"
  readonly property var curLayouts: curMon ? Snap.layouts(curMon) : []
  readonly property bool maximized: !!o && o.fullscreen === 1

  // ---- actions (the pill, the flyout and the QA hooks all use these) ----
  function doMinimize() { if (tl) hy.minimizeWin(tl) }
  function doToggleMax() { if (!tl) return; if (maximized || (o && o.fullscreen > 0)) hy.unmaximizeWin(tl); else hy.maximizeWin(tl) }
  // zone: one of the engine's names ("left", "br", "third2", "max"...) on monitor `mon` (default: the window's own screen)
  function applyZone(t, zone, mon) {
    if (!t) return
    if (zone === "max") { hy.maximizeWin(t); return }
    hy.snapZone(t, zone, mon)
  }
  // layout `id` of the current screen, window goes into spot `index`
  function pickLayout(id, index) {
    if (!tl || !curMon) return "no window"
    var L = curLayouts, lay = null
    for (var i = 0; i < L.length; i++) if (L[i].id === id) lay = L[i]
    if (!lay) return "no such layout"
    if (index < 0 || index >= lay.z.length) return "no such spot"
    hy.snapNorm(tl, lay.z[index], curMon.name)
    flyoutOn = false
    return "ok " + id + "#" + index + " on " + curMon.name
  }

  // ---- the workspace drop strip ----
  // While a window is being dragged (by its handle, or naturally with Super+drag / an app's own title bar) a strip of workspace numbers 1-10 shows
  // in the middle of EVERY screen. Letting go over a number sends the window to that workspace OF THAT SCREEN at once (each screen owns
  // its own 1-10; portrait screens too). Hold Shift while letting go and you follow the window there. The strip is only drawn; the drop is decided
  // here from the pointer position (the handle holds the pointer during the drag), so it needs no input of its own.
  property int wsSlot: 0                 // the number under the pointer (0 = none)
  property bool dropFollow: false
  property bool dragLive: false          // a handle drag is running and the compositor has answered (a plain property: `drag` is one object whose fields change without a signal)
  property int _moves: 0                  // pointer movements seen by the natural-drag watcher (a person dragging moves the pointer; a key or our own move does not)
  readonly property bool stripOn: gripping && dragLive      // ONLY while the dock itself is dragging a window by its handle (a drag started elsewhere is never guessed at: the strip stayed up for good and a floating window could be sent away)
  readonly property int stripPill: 42
  readonly property int stripGap: 6
  function stripGeom(m) {
    var u = Snap.usable(m), n = 10, w = n * stripPill + (n - 1) * stripGap + 24, h = stripPill + 16
    return { x: Math.round(u.x + (u.w - w) / 2), y: Math.round(u.y + (u.h - h) / 2), w: w, h: h }   // middle of the usable area: clear of the bars, the dock (any side) and every snap edge
  }
  // The same numbers also sit in the TOP CORNER of every screen, over the left end of the top bar (where the bar's own workspace numbers are), so a window can be
  // dropped on a number there like on the bar's own numbers. Shown only while a window is dragged by its handle, drawn over the bar, click-through.
  readonly property int cornerPill: 28
  readonly property int cornerGap: 2
  function cornerGeom(m) {
    var r = Snap.rectOf(m), top = (m.reserved && m.reserved[1] > 0) ? m.reserved[1] : 28
    var h = Math.max(24, Math.min(44, top)), w = 10 * cornerPill + 9 * cornerGap + 12
    return { x: Math.round(r.x + 6), y: Math.round(r.y), w: w, h: h }
  }
  function cornerHit(g, px, py) {
    if (px < g.x || px > g.x + g.w || py < g.y || py > g.y + g.h) return 0
    var i = Math.floor((px - g.x - 6) / (cornerPill + cornerGap)) + 1
    return (i >= 1 && i <= 10) ? i : 0
  }
  function stripHit(g, px, py) {
    if (px < g.x - 6 || px > g.x + g.w + 6 || py < g.y - 6 || py > g.y + g.h + 6) return 0
    var i = Math.floor((px - g.x - 12 + stripGap / 2) / (stripPill + stripGap)) + 1
    return (i >= 1 && i <= 10) ? i : 0
  }
  function sendDropped(t, mon, slot, follow) { var r = hy.sendToSlot(t, mon, slot, follow); root.log("winctl: workspace drop -> " + r + (follow ? " (following)" : "")); return r }

  // ---- preview of where a drop would land ----
  // Pointer at (px,py) in global coordinates. The monitor is the one UNDER THE POINTER. The panel shows when the pointer is within
  // 30 px of that monitor's top edge, and stays while the pointer is on it (plus a 40 px margin) so you can move down onto a zone.
  // A zone of the panel beats the screen-edge zones; the very top edge (outside the panel) is maximize.
  function setPreview(px, py) {
    var m = hy.pickMonitorAt(px, py)
    if (!m) { clearPreview(); return }
    var r = Snap.rectOf(m)
    var sh = (gripping && dragLive) ? (cornerHit(cornerGeom(m), px, py) || stripHit(stripGeom(m), px, py)) : 0
    wsSlot = sh
    if (sh) { pickerMon = ""; pickerG = null; pickerHit = null; previewPick = null; previewZone = "ws"; previewMon = m.name; previewRect = null; return }
    var g = (pickerMon === m.name && pickerG) ? pickerG : Snap.pickerGeom(m)
    var show = root.snapPickerOn && ((py - r.y) <= 30 || (pickerMon === m.name && Snap.pickerOver(g, px, py, 40)))
    if (show) { pickerMon = m.name; pickerG = g } else { pickerMon = ""; pickerG = null }
    var hit = show ? Snap.pickerHit(g, px, py) : null
    pickerHit = hit
    if (hit) {
      previewZone = "pick"; previewMon = m.name; previewRect = Snap.normRect(m, hit.norm)
      previewPick = { mon: m.name, li: hit.li, id: hit.id, spot: hit.spot, norm: hit.norm }
      return
    }
    previewPick = null
    var z = hy.edgeZoneAt(m, px, py)
    if (!z) { previewZone = ""; previewMon = ""; previewRect = null; return }
    previewZone = z; previewMon = m.name; previewRect = Snap.zoneRect(m, z)
  }
  function clearPreview() { wsSlot = 0; previewZone = ""; previewMon = ""; previewRect = null; previewPick = null; pickerMon = ""; pickerG = null; pickerHit = null; layoutsOpenByDwell = false; dwell.stop() }
  function pickerGeomJson(name) { var m = hy.monitorByName(name); return m ? JSON.stringify(Snap.pickerGeom(m)) : "{}" }

  // Drop whatever the preview shows. Returns a short description. A picker zone or a side/corner zone snaps the window and then
  // (if Snap assist is on) offers the other windows for the empty spots. The very top edge maximizes.
  readonly property var assistFor: ({ left: ["halves", 0], right: ["halves", 1], tl: ["quarters", 0], tr: ["quarters", 1], bl: ["quarters", 2], br: ["quarters", 3], bottom: ["rows", 1] })
  function dropAt(t, zone, mon, pick) {
    if (!t) return "no window"
    if (zone === "ws") { var sl = wsSlot, fo = dropFollow; dropFollow = false; return sendDropped(t, mon, sl, fo) }
    if (pick) {
      var full = pick.norm[2] >= .999 && pick.norm[3] >= .999
      if (full) hy.maximizeWin(t); else hy.snapNorm(t, pick.norm, pick.mon)
      if (!full) startAssist(t, pick.mon, pick.id, pick.spot)
      return "picked " + pick.id + "#" + pick.spot + " on " + pick.mon
    }
    applyZone(t, zone, mon)
    var a = assistFor[zone]
    if (a) startAssist(t, mon, a[0], a[1])
    return "snapped " + zone + " on " + mon
  }
  property var _assist: null
  function startAssist(t, mon, layoutId, spot) {
    if (!picker || !root.snapAssist) return
    _assist = { t: t, mon: mon, id: layoutId, spot: spot }
    assistWait.restart()
  }
  Timer {   // the snapped window needs a moment to be reported on its new place before the others are offered
    id: assistWait; interval: 450
    onTriggered: { var a = wc._assist; wc._assist = null; if (a && wc.picker) wc.picker.beginAssist(a.mon, a.id, a.spot, a.t) }
  }

  // ---- drag by the grip ----
  function dragBegin(gx, gy) {
    if (!tl || !o) return false
    var t = tl
    // The grab offset must come from where the window REALLY is right now (the cached copy can be a snap behind), so ask the
    // compositor first. The drag object exists at once (so a quick move is not lost); it becomes `ready` when the answer arrives.
    drag = { addr: hy.addr(t), offX: 0, offY: 0, w: o.size[0], h: o.size[1], ready: false, lastX: gx, lastY: gy }
    gripping = true; flyoutOn = false
    hy.withLive(function() {
      if (!drag || drag.addr !== hy.addr(t)) return
      var c = hy.liveClient(t)
      if (c && (c.fullscreen || 0) > 0) { hy.unmaximizeWin(t); c = hy.liveClient(t) }
      var at = c ? c.at : o.at, sz = c ? c.size : o.size
      if (c && c.floating === false) hy.disp('hl.dsp.window.float({ action = "enable", window = "address:' + hy.addr(t) + '" })')
      var d = drag; d.offX = d.lastX - at[0]; d.offY = d.lastY - at[1]; d.w = sz[0]; d.h = sz[1]; d.ready = true; drag = d; dragLive = true
      dragMove(d.lastX, d.lastY)
      if (d.endAt) { var e = d.endAt; d.endAt = null; dragEnd(e[0], e[1], e[2]) }       // the button was already let go while the compositor was answering: finish now
    })
    return true
  }
  function dragCancel() { dragLive = false; if (!drag) return; clearPreview(); gripping = false; drag = null }
  function dragMove(gx, gy) {
    if (!drag) return
    drag.lastX = gx; drag.lastY = gy
    if (!drag.ready) return
    hy.disp('hl.dsp.window.move({ x = ' + Math.round(gx - drag.offX) + ', y = ' + Math.round(gy - drag.offY) + ', relative = false, window = "address:' + drag.addr + '" })')
    setPreview(gx, gy)
  }
  function dragEnd(gx, gy, onSpot) {
    if (!drag) { gripping = false; return "no drag" }
    if (!drag.ready) { drag.endAt = [gx, gy, onSpot]; drag.lastX = gx; drag.lastY = gy; return "waiting" }
    var t = tl, zone = previewZone, mon = previewMon, pk = previewPick, res = "dropped"; var slot0 = wsSlot
    root.log("winctl: drop at " + gx + "," + gy + " zone=" + zone + " mon=" + mon)
    var m = hy.pickMonitorAt(gx, gy)
    clearPreview(); gripping = false; dragLive = false; var d = drag; drag = null
    Hyprland.refreshToplevels()
    if (onSpot) { res = "layout" }
    else if (zone === "ws" && t) { wsSlot = slot0; res = dropAt(t, zone, mon, pk) }
    else if (zone && t) { res = dropAt(t, zone, mon, pk) }
    else if (t && m) { var u = Snap.usable(m); hy.placeOn(t, m.name, Math.max(u.x, Math.min(u.x + u.w - 200, gx - d.offX)), Math.max(u.y, Math.min(u.y + u.h - 100, gy - d.offY)), Math.min(d.w, u.w), Math.min(d.h, u.h)); res = "rehomed to " + m.name }
    root.log("winctl: grip drag end -> " + res)
    return res
  }
  Timer { id: dwell; interval: 650; onTriggered: { if (wc.previewZone === "max") wc.layoutsOpenByDwell = true } }

  // ---- natural-drag watcher ----
  // A drag the dock did not start (Super+drag, an app's own title bar) still sends "movewindow" events. While they arrive,
  // poll the pointer ~14x a second (`hyprctl cursorpos`, a tiny local call). In an edge zone the preview shows; if the pointer then
  // rests there (about half a second, no movement) that is a drop and the window snaps. The poller stops by itself as soon as the
  // window stops moving or the pointer leaves every edge zone, so nothing runs at rest.
  property var _lastCursor: null
  property int _rest: 0
  property int _idle: 0
  Connections {
    target: Hyprland
    function onRawEvent(ev) {
      if ((ev.name === "movewindowv2" || ev.name === "movewindow") && !wc.gripping && !wc.root.lite && wc.root.winControls && Date.now() - wc.hy.lastDispAt > 1500) { wc._idle = 0; if (!watch.running) { wc._rest = 0; wc._moves = 0; wc._lastCursor = null; watch.start() } }
    }
  }
  Timer { id: watch; interval: 70; repeat: true; onTriggered: cursorQuery.running = true }
  Process {
    id: cursorQuery
    command: ["hyprctl", "cursorpos"]
    stdout: StdioCollector { onStreamFinished: { var p = text.trim().split(","); if (p.length === 2) wc.onCursor(parseInt(p[0]), parseInt(p[1])) } }
  }
  function onCursor(gx, gy) {
    if (gripping) { watch.stop(); return }
    var moved = !_lastCursor || Math.abs(gx - _lastCursor[0]) + Math.abs(gy - _lastCursor[1]) > 2
    _lastCursor = [gx, gy]
    if (moved) _moves++
    setPreview(gx, gy)
    if (previewZone === "ws") { clearPreview() }                      // the strip belongs to handle drags only
    if (!moved) { _idle++; if (previewZone !== "") _rest++ } else { _idle = 0; _rest = 0 }
    var t = Hyprland.activeToplevel, oo = t && t.lastIpcObject
    if (previewZone !== "" && _rest >= 7 && oo && oo.floating && previewZone !== "ws") {          // rested ~0.5 s in an edge zone = a drop
      var z = previewZone, mon = previewMon, pk = previewPick, sl0 = wsSlot
      clearPreview(); watch.stop(); _rest = 0
      if (z === "ws") wsSlot = sl0
      var res = dropAt(t, z, mon, pk); root.log("winctl: natural drag dropped -> " + res)
      return
    }
    if (_idle >= 14 && previewZone === "") { watch.stop(); clearPreview() }  // ~1 s without movement and no zone: the drag is over
  }
  onTlChanged: { flyoutOn = false; clearPreview() }
  Timer {   // the pointer left the handle and the pill: put the pill away (not while a drag or the layouts are open)
    id: idleClear; interval: 550
    onTriggered: { if (wc.hoverCount <= 0 && !wc.pillHover && !wc.gripping && !wc.flyoutOn && !wc.layoutsOpenByDwell) wc.hoverTl = null; else idleClear.restart() }
  }
  function handleEnter(t) { hoverCount++; hoverTl = t; idleClear.stop() }
  function handleLeave() { hoverCount = Math.max(0, hoverCount - 1); idleClear.restart() }
  function doClose() { if (tl) { hy.closeWin(tl); hoverTl = null; flyoutOn = false } }
  function doNextScreen() { if (!tl || !curMon) return; var ms = hy.monitors(), n = ""; for (var i = 0; i < ms.length; i++) if (ms[i].name === curMon.name) { n = ms[(i + 1) % ms.length].name; break } if (n !== "" && n !== curMon.name) { hy.sendToMonitor(tl, n); flyoutOn = false } }

  // keep every handle on its window's top edge: ask the compositor for the windows again shortly after one opens, closes, moves, changes state or screen
  Timer { id: refreshT; interval: 160; onTriggered: if (!wc.gripping && wc.root.winControls) Hyprland.refreshToplevels() }
  Connections {
    target: Hyprland
    function onRawEvent(ev) { if (wc.root.winControls && ["openwindow", "closewindow", "movewindowv2", "fullscreen", "changefloatingmode", "workspacev2", "activewindowv2", "monitoraddedv2", "monitorremovedv2", "configreloaded"].indexOf(ev.name) >= 0) refreshT.restart() }
  }

  // Windows that move or resize without any event (a floating window dragged with Super, an app resizing itself): a slow re-read keeps each handle on its window.
  // Two seconds apart, one small local request; stopped in Light mode, while a drag runs, and when window controls are off.
  Timer { id: slowT; interval: 2000; repeat: true; running: wc.root.winControls && !wc.root.lite && !wc.gripping; onTriggered: Hyprland.refreshToplevels() }

  // ---- the slim handle: EVERY window gets one, focused or not, with or without a title bar of its own ----
  // A small bar on the top edge of each window (foot, Chromium, Chrome, Files, Telegram, Hermes, the Store ... anything the compositor shows). Point at it and
  // it opens into the pill (grip, minimize, maximize, close, layouts); press and drag the handle itself to move the window like a Windows title bar
  // (the snap preview shows at the screen edges, let go to snap); double-click = maximize / restore; right-click = the window menu.
  Variants {
    id: stripV
    model: wc.root.winControls ? Hyprland.toplevels.values : []
    PanelWindow {
      id: strip
      required property var modelData
      readonly property var so: modelData.lastIpcObject
      readonly property bool okWin: !!so && so.mapped === true && so.hidden !== true && so.class !== "" && so.fullscreen !== 2 && so.size !== undefined && so.at !== undefined
                                    && so.size.length >= 2 && so.at.length >= 2 && !wc.hy.isMinimized(modelData)
      // Only a window you can SEE gets a handle: on the screen's shown workspace, and not hidden behind a maximized / fullscreen window of that workspace
      // the handle sits at the middle of the window's top edge; if a window in front covers that spot it slides to the nearest part of the edge you can still see
      readonly property var place: {
        var none = { ok: false, x: 0 }
        if (!okWin || !so.workspace) return none
        var ms = Hyprland.monitors.values, shown = false
        for (var i = 0; i < ms.length; i++) { var mo = ms[i].lastIpcObject; if (mo && mo.activeWorkspace && mo.activeWorkspace.id === so.workspace.id) shown = true; if (mo && mo.specialWorkspace && mo.specialWorkspace.id === so.workspace.id) shown = true }
        if (!shown) return none
        var ts = Hyprland.toplevels.values, me = wc.hy.addr(modelData), meActive = Hyprland.activeToplevel && wc.hy.addr(Hyprland.activeToplevel) === me
        var over = []
        for (var j = 0; j < ts.length; j++) {
          var oo = ts[j].lastIpcObject
          if (!oo || !oo.workspace || oo.workspace.id !== so.workspace.id || wc.hy.addr(ts[j]) === me || oo.hidden === true || oo.mapped === false || wc.hy.isMinimized(ts[j])) continue
          if ((oo.fullscreen || 0) > 0 && (so.fullscreen || 0) === 0) return none                 // another window is maximized over this one
          if ((oo.fullscreen || 0) > 0 && (so.fullscreen || 0) > 0 && !meActive) return none     // two maximized windows stacked: only the one in front
          if (oo.floating && (!so.floating || (oo.focusHistoryID !== undefined && so.focusHistoryID !== undefined && oo.focusHistoryID < so.focusHistoryID))) over.push(oo)
        }
        var cand = [so.at[0] + so.size[0] / 2, so.at[0] + so.size[0] * 0.75, so.at[0] + so.size[0] * 0.25, so.at[0] + so.size[0] - 50, so.at[0] + 50]
        for (var c = 0; c < cand.length; c++) {
          var covered = false
          for (var k = 0; k < over.length; k++) { var o2 = over[k]; if (cand[c] + 38 >= o2.at[0] && cand[c] - 38 <= o2.at[0] + o2.size[0] && so.at[1] + 6 >= o2.at[1] && so.at[1] + 6 <= o2.at[1] + o2.size[1]) covered = true }
          if (!covered) return { ok: true, x: cand[c] }
        }
        return none
      }
      readonly property bool seen: place.ok
      readonly property var mon: okWin ? wc.hy.monitorOf(modelData) : null
      readonly property var scr: { if (!mon) return null; for (var i = 0; i < Quickshell.screens.length; i++) if (Quickshell.screens[i].name === mon.name) return Quickshell.screens[i]; return null }
      property real gx: 0
      property real gy: 0
      property real gw: 0
      function sync() { if (wc.gripping || !so || !so.at || !so.size) return; gx = so.at[0]; gy = so.at[1]; gw = so.size[0] }   // frozen while a drag is running
      onSoChanged: sync()
      Component.onCompleted: sync()
      readonly property bool mine: wc.hoverTl && wc.hy.addr(wc.hoverTl) === wc.hy.addr(modelData)
      property var lastScr: null
      onScrChanged: if (scr) lastScr = scr
      screen: scr || lastScr
      property bool wasOk: false
      onOkWinChanged: if (okWin) wasOk = true
      readonly property bool dragging: wc.gripping && mine                      // the handle being dragged stays put and alive, whatever the window does underneath
      visible: ((okWin && seen) || dragging) && (!!scr || !!lastScr) && wc.root.winControls && gw >= 160
      anchors { top: true; left: true }
      implicitWidth: 76; implicitHeight: 12
      margins.left: scr ? Math.max(0, Math.min(scr.width - implicitWidth, Math.round((wc.gripping ? gx + gw / 2 : (place.ok ? place.x : gx + gw / 2)) - scr.x - implicitWidth / 2))) : 0
      margins.top: scr ? Math.max(0, Math.round(gy - scr.y)) : 0
      exclusionMode: ExclusionMode.Ignore
      color: "transparent"
      WlrLayershell.namespace: "snapdock-winhandle"
      WlrLayershell.layer: WlrLayer.Top
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
      Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter; y: 2; width: 52; height: 6; radius: 3
        color: Hyprland.activeToplevel && wc.hy.addr(Hyprland.activeToplevel) === wc.hy.addr(strip.modelData) ? "#e64cc2ff" : "#99dfe6f2"
        border.color: "#66000000"; border.width: 1
        Row { anchors.centerIn: parent; spacing: 5; Repeater { model: 3; Rectangle { width: 3; height: 3; radius: 1.5; color: "#cc12141c" } } }
      }
      property alias mouseArea: sm
      MouseArea {
        id: sm
        anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton; cursorShape: Qt.SizeAllCursor; preventStealing: true
        property bool inside: false
        function gpos(m) { var p = sm.mapToItem(null, m.x, m.y); return { x: strip.scr.x + strip.margins.left + p.x, y: strip.scr.y + strip.margins.top + p.y } }
        onEntered: { if (!inside) { inside = true; wc.handleEnter(strip.modelData) } }
        onExited: { if (inside && !pressed) { inside = false; wc.handleLeave() } }
        property real px: 0
        property real py: 0
        onPressed: function(m) { wc.hoverTl = strip.modelData; px = m.x; py = m.y; root.log("winctl: press on handle of " + (strip.so ? strip.so.class : "?") + " gripping=" + wc.gripping); if (m.button === Qt.RightButton) { wc.flyoutOn = true; return } }
        onPositionChanged: function(m) {       // a press only becomes a window drag once the pointer has really moved (so a click or a double-click never moves the window)
          if (!pressed || (pressedButtons & Qt.RightButton)) return
          if (!wc.drag) { if (Math.abs(m.x - px) + Math.abs(m.y - py) < 5) return; var q = gpos({ x: px, y: py }); wc.dragBegin(q.x, q.y) }
          var g = gpos(m); wc.dragMove(g.x, g.y)
        }
        onReleased: function(m) { if (wc.gripping) { var g = gpos(m); wc.dropFollow = !!(m.modifiers & Qt.ShiftModifier); wc.dragEnd(g.x, g.y, false) } if (inside && !containsMouse) { inside = false; wc.handleLeave() } }
        onDoubleClicked: function(m) { if (m.button === Qt.LeftButton) { wc.dragCancel(); wc.hoverTl = strip.modelData; wc.doToggleMax() } }
      }
      onVisibleChanged: if (!visible && sm.inside) { sm.inside = false; wc.handleLeave() }        // a handle that was hidden while the pointer was on it forgets that, so it reacts again when it comes back
      Component.onDestruction: if (sm.inside) wc.handleLeave()
    }
  }

  // ---- per-screen pill ----
  Variants {
    id: pillV
    model: Quickshell.screens
    PanelWindow {
      id: pill
      required property var modelData
      screen: modelData
      // visible only on the screen the focused window is on
      readonly property bool mine: wc.eligible && wc.curMon && wc.curMon.name === modelData.name && wc.o.fullscreen !== 2
      visible: mine
      anchors { top: true; left: true }
      readonly property var u: wc.curMon ? Snap.usable(wc.curMon) : ({ x: 0, y: 0, w: 0, h: 0 })
      // the window's box, from the compositor. `o` can be an empty object for a moment (a window just opened, or gone): never index into it blindly.
      readonly property bool haveBox: !!wc.o && wc.o.size !== undefined && wc.o.at !== undefined && wc.o.size.length >= 2 && wc.o.at.length >= 2
      readonly property real ww: haveBox ? wc.o.size[0] : 0
      readonly property real wx: haveBox ? wc.o.at[0] : 0
      readonly property real wy: haveBox ? wc.o.at[1] : 0
      readonly property real pillW: row.width + 12                       // the pill itself
      readonly property bool flyShown: wc.flyoutOn || wc.layoutsOpenByDwell
      // the pill straddles the window's top edge, clamped to the screen
      // the PILL stays centred on the window's top edge; the window around it grows to the right when the flyout is wider, and is kept on the screen
      margins.left: Math.max(0, Math.min(modelData.width - implicitWidth, Math.round(wx + ww / 2 - modelData.x - pillW / 2)))
      margins.top: Math.max(2, Math.round(wy - modelData.y + 14))      // the pill opens just UNDER the slim handle, so the handle stays free to drag and double-click
      implicitWidth: Math.max(pillW, flyShown ? fly.width + 12 : 0)
      implicitHeight: 30 + (flyShown ? fly.height + 6 : 0)
      exclusionMode: ExclusionMode.Ignore
      color: "transparent"
      mask: Region { regions: [ Region { item: bar }, Region { item: fly } ] }
      WlrLayershell.namespace: "snapdock-winctl"
      WlrLayershell.layer: WlrLayer.Top
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
      property alias row: row
      // a press on any button of the pill that moves more than a few pixels is a drag of the WINDOW (the whole pill is a title bar)
      function gp(area, mx, my) { var p = area.mapToItem(null, mx, my); return { x: pill.screen.x + pill.margins.left + p.x, y: pill.screen.y + pill.margins.top + p.y } }
      function btnMove(area, m, px, py) {
        if (!wc.drag) { if (Math.abs(m.x - px) + Math.abs(m.y - py) < 8) return; var q = gp(area, px, py); wc.dragBegin(q.x, q.y); wc.dragged = true }
        var g = gp(area, m.x, m.y); wc.dragMove(g.x, g.y)
      }
      function btnRelease(area, m) { if (wc.gripping) { var g = gp(area, m.x, m.y); wc.dropFollow = !!(m.modifiers & Qt.ShiftModifier); wc.dragEnd(g.x, g.y, false) } }
      property alias face: face
      property alias fly: fly

      Item {
        id: face
        anchors.fill: parent
        HoverHandler { id: pillH; onHoveredChanged: { wc.pillHover = hovered; if (!hovered) idleClear.restart(); if (!hovered && !wc.gripping) closeFly.restart(); else closeFly.stop() } }
        Timer { id: closeFly; interval: 600; onTriggered: if (!wc.gripping) wc.flyoutOn = false }

        Rectangle {
          id: bar
          x: 6; y: 0; width: row.width; height: 28; radius: 14
          color: "#e612141c"; border.color: pillH.hovered || wc.gripping ? "#884cc2ff" : "#33ffffff"; border.width: 1
          opacity: pillH.hovered || wc.gripping || wc.flyoutOn ? 1 : 0.55
          Behavior on opacity { enabled: wc.root.fx; NumberAnimation { duration: 120 } }
          // the whole bar is a title bar: drag it to move the window, double-click = maximize / restore, right-click = the window menu
          MouseArea {
            id: bgm; anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton; hoverEnabled: true; cursorShape: Qt.SizeAllCursor; preventStealing: true
            function gpos(m) { var p = bgm.mapToItem(null, m.x, m.y); return { x: pill.screen.x + pill.margins.left + p.x, y: pill.screen.y + pill.margins.top + p.y } }
            property real px: 0
            property real py: 0
            onPressed: function(m) { px = m.x; py = m.y; if (m.button === Qt.RightButton) { wc.flyoutOn = true } }
            onPositionChanged: function(m) {
              if (!pressed || (pressedButtons & Qt.RightButton)) return
              if (!wc.drag) { if (Math.abs(m.x - px) + Math.abs(m.y - py) < 5) return; var q = gpos({ x: px, y: py }); wc.dragBegin(q.x, q.y) }
              var g = gpos(m); wc.dragMove(g.x, g.y)
            }
            onReleased: function(m) { if (wc.gripping) { var g = gpos(m); wc.dropFollow = !!(m.modifiers & Qt.ShiftModifier); wc.dragEnd(g.x, g.y, false) } }
            onDoubleClicked: function(m) { if (m.button === Qt.LeftButton) { wc.dragCancel(); wc.doToggleMax() } }
          }
          Row {
            id: row
            anchors.verticalCenter: parent.verticalCenter; spacing: 2; leftPadding: 4; rightPadding: 4
            // grip: drag the window by it
            Rectangle {
              id: grip; width: 30; height: 22; radius: 11; color: gma.pressed ? "#4cc2ff" : (gma.containsMouse ? "#33ffffff" : "transparent")
              Text { anchors.centerIn: parent; text: "⠿"; color: "#eef2fb"; font.pixelSize: 15 }
              MouseArea {
                id: gma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.SizeAllCursor; preventStealing: true
                function gpos(m) { var p = gma.mapToItem(null, m.x, m.y); return { x: pill.screen.x + pill.margins.left + p.x, y: pill.screen.y + pill.margins.top + p.y } }
                onPressed: function(m) { var g = gpos(m); wc.dragBegin(g.x, g.y) }
                onPositionChanged: function(m) { if (pressed) { var g = gpos(m); wc.dragMove(g.x, g.y) } }
                onReleased: function(m) { var g = gpos(m); wc.dropFollow = !!(m.modifiers & Qt.ShiftModifier); wc.dragEnd(g.x, g.y, false) }
              }
            }
            Rectangle {
              width: 28; height: 22; radius: 11; color: mma.containsMouse ? "#33ffffff" : "transparent"
              Text { anchors.centerIn: parent; text: "–"; color: "#eef2fb"; font.pixelSize: 16; font.bold: true }
              MouseArea { id: mma; anchors.fill: parent; hoverEnabled: true; preventStealing: true; property real px: 0; property real py: 0; onPressed: function(m) { px = m.x; py = m.y; wc.dragged = false } onPositionChanged: function(m) { if (pressed) pill.btnMove(this, m, px, py) } onReleased: function(m) { pill.btnRelease(this, m) } onClicked: { if (!wc.dragged) wc.doMinimize() } }
            }
            Rectangle {
              width: 28; height: 22; radius: 11; color: xma.containsMouse ? "#33ffffff" : "transparent"
              Text { anchors.centerIn: parent; text: wc.maximized ? "❐" : "▢"; color: "#eef2fb"; font.pixelSize: 14 }
              MouseArea { id: xma; anchors.fill: parent; hoverEnabled: true; preventStealing: true; property real px: 0; property real py: 0; onPressed: function(m) { px = m.x; py = m.y; wc.dragged = false } onPositionChanged: function(m) { if (pressed) pill.btnMove(this, m, px, py) } onReleased: function(m) { pill.btnRelease(this, m) } onClicked: { if (!wc.dragged) wc.doToggleMax() }
                onEntered: openFly.restart(); onExited: openFly.stop() }
            }
            Rectangle {
              width: 28; height: 22; radius: 11; color: lma.containsMouse || wc.flyoutOn ? "#33ffffff" : "transparent"
              Text { anchors.centerIn: parent; text: "▦"; color: "#eef2fb"; font.pixelSize: 14 }
              MouseArea { id: lma; anchors.fill: parent; hoverEnabled: true; preventStealing: true; property real px: 0; property real py: 0; onPressed: function(m) { px = m.x; py = m.y; wc.dragged = false } onPositionChanged: function(m) { if (pressed) pill.btnMove(this, m, px, py) } onReleased: function(m) { pill.btnRelease(this, m) } onClicked: { if (!wc.dragged) wc.flyoutOn = !wc.flyoutOn }
                onEntered: openFly.restart(); onExited: openFly.stop() }
            }
            Rectangle {   // close
              width: 28; height: 22; radius: 11; color: cma.containsMouse ? "#d9e5484d" : "transparent"
              Text { anchors.centerIn: parent; text: "✕"; color: "#eef2fb"; font.pixelSize: 13 }
              MouseArea { id: cma; anchors.fill: parent; hoverEnabled: true; preventStealing: true; property real px: 0; property real py: 0; onPressed: function(m) { px = m.x; py = m.y; wc.dragged = false } onPositionChanged: function(m) { if (pressed) pill.btnMove(this, m, px, py) } onReleased: function(m) { pill.btnRelease(this, m) } onClicked: { if (!wc.dragged) wc.doClose() } }
            }
          }
          Timer { id: openFly; interval: 280; onTriggered: wc.flyoutOn = true }
        }

        // the layout flyout: this screen's layouts
        Rectangle {
          id: fly
          visible: wc.flyoutOn || wc.layoutsOpenByDwell
          x: 6; y: 34; width: Math.max(row.width, flow.width + 16, acts.width + 16); height: flow.y + flow.height + 10; radius: 14
          color: "#f212141c"; border.color: "#33ffffff"; border.width: 1
          Row {
            id: acts
            x: 8; y: 8; spacing: 6
            Repeater {
              model: [ { t: "Minimize", a: "min" }, { t: wc.maximized ? "Restore" : "Maximize", a: "max" }, { t: "Next screen", a: "mon" }, { t: "Close", a: "close" } ]
              delegate: Rectangle {
                required property var modelData
                width: at.implicitWidth + 16; height: 24; radius: 12; color: am.containsMouse ? (modelData.a === "close" ? "#d9e5484d" : "#4cc2ff") : "#262b3b"; border.color: "#33ffffff"
                Text { id: at; anchors.centerIn: parent; textFormat: Text.PlainText; text: modelData.t; color: am.containsMouse && modelData.a !== "close" ? "#0b0e14" : "#ffffff"; font.pixelSize: 11 }
                MouseArea { id: am; anchors.fill: parent; hoverEnabled: true
                  onClicked: { if (modelData.a === "min") wc.doMinimize(); else if (modelData.a === "max") wc.doToggleMax(); else if (modelData.a === "mon") wc.doNextScreen(); else wc.doClose(); wc.flyoutOn = false } }
              }
            }
          }
          Flow {
            id: flow
            x: 8; y: acts.y + acts.height + 8; width: Math.min(420, pill.modelData.width - 60); spacing: 10
            Repeater {
              model: wc.curLayouts
              delegate: Column {
                id: lay
                required property var modelData
                spacing: 3
                Rectangle {
                  width: wc.curShape === "portrait" ? 40 : 72; height: wc.curShape === "portrait" ? 70 : 46; radius: 7; color: "#1d212d"; border.color: "#2b3142"
                  Repeater {
                    model: lay.modelData.z
                    delegate: Rectangle {
                      id: zoneR
                      required property var modelData
                      required property int index
                      x: 3 + modelData[0] * (parent.width - 6); y: 3 + modelData[1] * (parent.height - 6)
                      width: modelData[2] * (parent.width - 6) - 2; height: modelData[3] * (parent.height - 6) - 2; radius: 3
                      color: sma.containsMouse ? "#4cc2ff" : "#39435a"
                      Component.onCompleted: wc.spots[pill.modelData.name + ":" + lay.modelData.id + ":" + index] = { item: zoneR, win: pill }
                      Component.onDestruction: delete wc.spots[pill.modelData.name + ":" + lay.modelData.id + ":" + index]
                      MouseArea { id: sma; anchors.fill: parent; hoverEnabled: true
                        onClicked: { if (wc.gripping) return; wc.pickLayout(lay.modelData.id, index) }
                        onReleased: { if (wc.gripping && containsMouse) { var r = wc.pickLayout(lay.modelData.id, index); wc.dragEnd(0, 0, true) } } }
                    }
                  }
                }
                Text { textFormat: Text.PlainText; text: lay.modelData.name; color: "#a3adc4"; font.pixelSize: 9; anchors.horizontalCenter: parent.horizontalCenter }
              }
            }
          }
        }
      }
    }
  }

  // ---- the drop preview + the layout panel: one click-through window per screen ----
  Variants {
    model: Quickshell.screens
    PanelWindow {
      id: pv
      required property var modelData
      screen: modelData
      readonly property bool panelHere: wc.pickerMon === modelData.name && !!wc.pickerG
      readonly property bool stripHere: wc.stripOn
      visible: (wc.previewZone !== "" && wc.previewMon === modelData.name) || panelHere || stripHere
      anchors { top: true; bottom: true; left: true; right: true }
      exclusionMode: ExclusionMode.Ignore
      color: "transparent"
      mask: Region {}                       // click-through: it never takes the pointer
      WlrLayershell.namespace: "snapdock-snap-preview"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
      Rectangle { anchors.fill: parent; visible: pv.panelHere && !wc.root.lite; color: "#30000000" }          // dims the screen behind the panel (not in Light mode: one less full-screen layer to draw)
      Rectangle {   // where the window will land
        visible: !!wc.previewRect && wc.previewMon === pv.modelData.name
        x: wc.previewRect ? wc.previewRect.x - pv.modelData.x + 6 : 0
        y: wc.previewRect ? wc.previewRect.y - pv.modelData.y + 6 : 0
        width: wc.previewRect ? wc.previewRect.w - 12 : 0
        height: wc.previewRect ? wc.previewRect.h - 12 : 0
        radius: 14; color: "#334cc2ff"; border.color: "#cc4cc2ff"; border.width: 2
      }
      Rectangle {   // the workspace strip: drop a window on a number to send it there
        id: wsStrip
        visible: pv.stripHere
        readonly property var g: pv.stripHere ? wc.stripGeom(wc.hy.monitorByName(pv.modelData.name) || { x: 0, y: 0, width: 0, height: 0, reserved: [0, 0, 0, 0] }) : ({ x: 0, y: 0, w: 0, h: 0 })
        readonly property var slots: pv.stripHere ? wc.hy.slotsOf(pv.modelData.name) : []
        x: g.x - pv.modelData.x; y: g.y - pv.modelData.y; width: g.w; height: g.h
        radius: 18; color: "#e6161922"; border.color: "#44ffffff"; border.width: 1
        Repeater {
          model: wsStrip.slots
          delegate: Rectangle {
            id: nb
            required property var modelData
            readonly property bool hot: wc.previewZone === "ws" && wc.previewMon === pv.modelData.name && wc.wsSlot === modelData.slot
            x: 12 + (modelData.slot - 1) * (wc.stripPill + wc.stripGap); y: 8; width: wc.stripPill; height: wc.stripPill; radius: 12
            color: hot ? "#2f84ff" : (modelData.n > 0 ? "#2b3142" : "#1d212d")
            border.width: modelData.active ? 2 : 1; border.color: hot ? "#ffffff" : (modelData.active ? "#4cc2ff" : "#33ffffff")
            Text { anchors.centerIn: parent; text: String(nb.modelData.slot); color: "#fff"; font.pixelSize: 16; font.bold: nb.hot }
            Rectangle { visible: nb.modelData.n > 0; width: 6; height: 6; radius: 3; color: nb.hot ? "#fff" : "#4cc2ff"; anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 4 } }
          }
        }
      }
      Rectangle {   // the same numbers in the top corner of the screen, over the left end of the top bar
        id: cornerStrip
        visible: pv.stripHere
        readonly property var g: pv.stripHere ? wc.cornerGeom(wc.hy.monitorByName(pv.modelData.name) || { x: 0, y: 0, width: 0, height: 0, reserved: [0, 0, 0, 0] }) : ({ x: 0, y: 0, w: 0, h: 0 })
        readonly property var slots: pv.stripHere ? wc.hy.slotsOf(pv.modelData.name) : []
        x: g.x - pv.modelData.x; y: g.y - pv.modelData.y; width: g.w; height: g.h
        radius: 8; color: "#f2161922"; border.color: "#664cc2ff"; border.width: 1
        Repeater {
          model: cornerStrip.slots
          delegate: Rectangle {
            id: cb
            required property var modelData
            readonly property bool hot: wc.previewZone === "ws" && wc.previewMon === pv.modelData.name && wc.wsSlot === modelData.slot
            x: 6 + (modelData.slot - 1) * (wc.cornerPill + wc.cornerGap); y: 2; width: wc.cornerPill; height: cornerStrip.height - 4; radius: 6
            color: hot ? "#2f84ff" : (modelData.n > 0 ? "#2b3142" : "#1d212d")
            border.width: modelData.active ? 2 : 1; border.color: hot ? "#ffffff" : (modelData.active ? "#4cc2ff" : "#33ffffff")
            Text { anchors.centerIn: parent; text: String(cb.modelData.slot); color: "#fff"; font.pixelSize: 14; font.bold: cb.hot }
          }
        }
      }
      Rectangle {   // the layout panel
        id: panel
        visible: pv.panelHere
        x: wc.pickerG ? wc.pickerG.x - pv.modelData.x : 0; y: wc.pickerG ? wc.pickerG.y - pv.modelData.y : 0
        width: wc.pickerG ? wc.pickerG.w : 0; height: wc.pickerG ? wc.pickerG.h : 0
        radius: 16; color: "#f2161922"; border.color: "#44ffffff"; border.width: 1
        Repeater {
          model: pv.panelHere ? wc.pickerG.items : []
          delegate: Item {
            id: th
            required property var modelData
            required property int index
            x: modelData.x - wc.pickerG.x; y: modelData.y - wc.pickerG.y; width: modelData.w; height: modelData.h
            Rectangle { anchors.fill: parent; radius: 7; color: "#1d212d"; border.color: "#2b3142" }
            Repeater {
              model: th.modelData.zones
              delegate: Rectangle {
                required property var modelData
                required property int index
                x: modelData.x - th.modelData.x; y: modelData.y - th.modelData.y; width: modelData.w - 2; height: modelData.h - 2; radius: 3
                readonly property bool lit: !!wc.pickerHit && wc.pickerHit.li === th.index && wc.pickerHit.spot === index
                color: lit ? "#4cc2ff" : "#39435a"
              }
            }
          }
        }
      }
    }
  }

  // ---- QA / scripting hooks (read-mostly; they call the very same functions the pointer does) ----
  property alias qa: qaObj
  QtObject {
    id: qaObj
    // the pill window's real size next to the pieces inside it: a flyout wider than its window is cut off (the bug this reports)
    function pillGeom() {
      var out = []
      var ins = pillV.instances
      for (var i = 0; i < ins.length; i++) {
        var w = ins[i]; if (!w || !w.visible) continue
        out.push({ mon: w.modelData.name, winW: w.width, winH: w.height, pillW: w.pillW, flyW: w.flyShown ? w.fly.width + 6 : 0, flyH: w.flyShown ? w.fly.height : 0, screenW: w.modelData.width })
      }
      return JSON.stringify(out)
    }
    function hover(addr) { var t = null, v = Hyprland.toplevels.values; for (var i = 0; i < v.length; i++) if (wc.hy.addr(v[i]) === addr) t = v[i]; if (!t) return "no such window"; wc.handleEnter(t); return "ok" }
    function spotKeys() { return Object.keys(wc.spots).join(",") }
    function spot(id, idx) {
      var e = null; for (var k in wc.spots) { var q = wc.spots[k]; if (k.indexOf(":" + id + ":" + idx) > 0 && q.win.visible) e = q }
      if (!e) return "{}"
      var p = e.item.mapToItem(null, e.item.width / 2, e.item.height / 2)
      return JSON.stringify({ x: Math.round(e.win.screen.x + e.win.margins.left + p.x), y: Math.round(e.win.screen.y + e.win.margins.top + p.y) })
    }
    function buttons() {
      var ins = pillV.instances, out = []
      for (var i = 0; i < ins.length; i++) { var w = ins[i]; if (!w || !w.visible) continue
        var r = w.row, q = []
        for (var k = 0; k < r.children.length; k++) { var c = r.children[k]; if (c.visible && c.width > 0 && c.height > 0) { var pp = c.mapToItem(null, c.width / 2, c.height / 2); q.push({ i: k, x: Math.round(w.screen.x + w.margins.left + pp.x), y: Math.round(w.screen.y + w.margins.top + pp.y) }) } }
        out.push({ mon: w.modelData.name, btns: q }) }
      return JSON.stringify(out)
    }
    function handles() {
      var out = [], ins = stripV.instances
      for (var i = 0; i < ins.length; i++) { var w = ins[i]; if (w && w.visible) out.push({ addr: wc.hy.addr(w.modelData), mon: w.scr ? w.scr.name : "", x: Math.round(w.scr.x + w.margins.left), y: Math.round(w.scr.y + w.margins.top), w: w.width, h: w.height, cls: w.so ? w.so.class : "", soAt: w.so ? w.so.at : null, gx: w.gx, gy: w.gy, cm: w.mouseArea.containsMouse, inside: w.mouseArea.inside, vis: w.visible, ww: w.width, wh: w.height }) }
      return JSON.stringify(out)
    }
    function wsStripAt(mon) {
      var m = wc.hy.monitorByName(mon); if (!m) return "{}"
      var g = wc.stripGeom(m), c = []
      for (var i = 1; i <= 10; i++) c.push({ slot: i, x: g.x + 12 + (i - 1) * (wc.stripPill + wc.stripGap) + wc.stripPill / 2, y: g.y + 8 + wc.stripPill / 2 })
      var cg = wc.cornerGeom(m), cc = []
      for (var k = 1; k <= 10; k++) cc.push({ slot: k, x: cg.x + 6 + (k - 1) * (wc.cornerPill + wc.cornerGap) + wc.cornerPill / 2, y: cg.y + cg.h / 2 })
      return JSON.stringify({ geom: g, centres: c, corner: { geom: cg, centres: cc }, block: wc.hy.monitorBlock(mon), on: wc.stripOn, hot: wc.wsSlot })
    }
    function info() {
      var p = null
      return JSON.stringify({ eligible: wc.eligible, mon: wc.curMon ? wc.curMon.name : "", shape: wc.curShape, maximized: wc.maximized,
        flyout: wc.flyoutOn, layouts: wc.curLayouts.map(function(l) { return l.id }), preview: wc.previewZone, previewMon: wc.previewMon,
        dwellLayouts: wc.layoutsOpenByDwell, gripping: wc.gripping, pickerMon: wc.pickerMon, pick: wc.previewPick })
    }
  }
}
