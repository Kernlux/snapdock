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
  property var tl: qaTl ? qaTl : Hyprland.activeToplevel
  readonly property var o: tl && tl.lastIpcObject ? tl.lastIpcObject : null
  readonly property bool eligible: !!o && o.mapped === true && o.hidden !== true && !hy.isMinimized(tl) && o.class !== "" && wc.root.winControls
  property bool gripping: false       // the grip is being dragged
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

  // ---- preview of where a drop would land ----
  // Pointer at (px,py) in global coordinates. The monitor is the one UNDER THE POINTER. The panel shows when the pointer is within
  // 30 px of that monitor's top edge, and stays while the pointer is on it (plus a 40 px margin) so you can move down onto a zone.
  // A zone of the panel beats the screen-edge zones; the very top edge (outside the panel) is maximize.
  function setPreview(px, py) {
    var m = hy.pickMonitorAt(px, py)
    if (!m) { clearPreview(); return }
    var r = Snap.rectOf(m)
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
  function clearPreview() { previewZone = ""; previewMon = ""; previewRect = null; previewPick = null; pickerMon = ""; pickerG = null; pickerHit = null; layoutsOpenByDwell = false; dwell.stop() }
  function pickerGeomJson(name) { var m = hy.monitorByName(name); return m ? JSON.stringify(Snap.pickerGeom(m)) : "{}" }

  // Drop whatever the preview shows. Returns a short description. A picker zone or a side/corner zone snaps the window and then
  // (if Snap assist is on) offers the other windows for the empty spots. The very top edge maximizes.
  readonly property var assistFor: ({ left: ["halves", 0], right: ["halves", 1], tl: ["quarters", 0], tr: ["quarters", 1], bl: ["quarters", 2], br: ["quarters", 3], bottom: ["rows", 1] })
  function dropAt(t, zone, mon, pick) {
    if (!t) return "no window"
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
      var d = drag; d.offX = d.lastX - at[0]; d.offY = d.lastY - at[1]; d.w = sz[0]; d.h = sz[1]; d.ready = true; drag = d
      dragMove(d.lastX, d.lastY)
    })
    return true
  }
  function dragMove(gx, gy) {
    if (!drag) return
    drag.lastX = gx; drag.lastY = gy
    if (!drag.ready) return
    hy.disp('hl.dsp.window.move({ x = ' + Math.round(gx - drag.offX) + ', y = ' + Math.round(gy - drag.offY) + ', relative = false, window = "address:' + drag.addr + '" })')
    setPreview(gx, gy)
  }
  function dragEnd(gx, gy, onSpot) {
    if (!drag) return "no drag"
    var t = tl, zone = previewZone, mon = previewMon, pk = previewPick, res = "dropped"
    var m = hy.pickMonitorAt(gx, gy)
    clearPreview(); gripping = false; var d = drag; drag = null
    Hyprland.refreshToplevels()
    if (onSpot) { res = "layout" }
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
      if ((ev.name === "movewindowv2" || ev.name === "movewindow") && !wc.gripping && !wc.root.lite && wc.root.winControls) { wc._idle = 0; if (!watch.running) { wc._rest = 0; wc._lastCursor = null; watch.start() } }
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
    setPreview(gx, gy)
    if (!moved) { _idle++; if (previewZone !== "") _rest++ } else { _idle = 0; _rest = 0 }
    var t = Hyprland.activeToplevel, oo = t && t.lastIpcObject
    if (previewZone !== "" && _rest >= 7 && oo && oo.floating) {          // rested ~0.5 s in an edge zone = a drop
      var z = previewZone, mon = previewMon, pk = previewPick
      clearPreview(); watch.stop(); _rest = 0
      var res = dropAt(t, z, mon, pk); root.log("winctl: natural drag dropped -> " + res)
      return
    }
    if (_idle >= 14 && previewZone === "") { watch.stop(); clearPreview() }  // ~1 s without movement and no zone: the drag is over
  }
  onTlChanged: { flyoutOn = false; clearPreview() }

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
      margins.top: Math.max(2, Math.round(wy - modelData.y - 2))
      implicitWidth: Math.max(pillW, flyShown ? fly.width + 12 : 0)
      implicitHeight: 30 + (flyShown ? fly.height + 6 : 0)
      exclusionMode: ExclusionMode.Ignore
      color: "transparent"
      mask: Region { regions: [ Region { item: bar }, Region { item: fly } ] }
      WlrLayershell.namespace: "snapdock-winctl"
      WlrLayershell.layer: WlrLayer.Top
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
      property alias row: row
      property alias face: face
      property alias fly: fly

      Item {
        id: face
        anchors.fill: parent
        HoverHandler { id: pillH; onHoveredChanged: { wc.pillHover = hovered; if (!hovered && !wc.gripping) closeFly.restart(); else closeFly.stop() } }
        Timer { id: closeFly; interval: 600; onTriggered: if (!wc.gripping) wc.flyoutOn = false }

        Rectangle {
          id: bar
          x: 6; y: 0; width: row.width; height: 28; radius: 14
          color: "#e612141c"; border.color: pillH.hovered || wc.gripping ? "#884cc2ff" : "#33ffffff"; border.width: 1
          opacity: pillH.hovered || wc.gripping || wc.flyoutOn ? 1 : 0.55
          Behavior on opacity { enabled: wc.root.fx; NumberAnimation { duration: 120 } }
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
                onReleased: function(m) { var g = gpos(m); wc.dragEnd(g.x, g.y, false) }
              }
            }
            Rectangle {
              width: 28; height: 22; radius: 11; color: mma.containsMouse ? "#33ffffff" : "transparent"
              Text { anchors.centerIn: parent; text: "–"; color: "#eef2fb"; font.pixelSize: 16; font.bold: true }
              MouseArea { id: mma; anchors.fill: parent; hoverEnabled: true; onClicked: wc.doMinimize() }
            }
            Rectangle {
              width: 28; height: 22; radius: 11; color: xma.containsMouse ? "#33ffffff" : "transparent"
              Text { anchors.centerIn: parent; text: wc.maximized ? "❐" : "▢"; color: "#eef2fb"; font.pixelSize: 14 }
              MouseArea { id: xma; anchors.fill: parent; hoverEnabled: true; onClicked: wc.doToggleMax()
                onEntered: openFly.restart(); onExited: openFly.stop() }
            }
            Rectangle {
              width: 28; height: 22; radius: 11; color: lma.containsMouse || wc.flyoutOn ? "#33ffffff" : "transparent"
              Text { anchors.centerIn: parent; text: "▦"; color: "#eef2fb"; font.pixelSize: 14 }
              MouseArea { id: lma; anchors.fill: parent; hoverEnabled: true; onClicked: wc.flyoutOn = !wc.flyoutOn
                onEntered: openFly.restart(); onExited: openFly.stop() }
            }
          }
          Timer { id: openFly; interval: 280; onTriggered: wc.flyoutOn = true }
        }

        // the layout flyout: this screen's layouts
        Rectangle {
          id: fly
          visible: wc.flyoutOn || wc.layoutsOpenByDwell
          x: 6; y: 34; width: Math.max(row.width, flow.width + 16); height: flow.height + 16; radius: 14
          color: "#f212141c"; border.color: "#33ffffff"; border.width: 1
          Flow {
            id: flow
            x: 8; y: 8; width: Math.min(420, pill.modelData.width - 60); spacing: 10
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
                      required property var modelData
                      required property int index
                      x: 3 + modelData[0] * (parent.width - 6); y: 3 + modelData[1] * (parent.height - 6)
                      width: modelData[2] * (parent.width - 6) - 2; height: modelData[3] * (parent.height - 6) - 2; radius: 3
                      color: sma.containsMouse ? "#4cc2ff" : "#39435a"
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
      visible: (wc.previewZone !== "" && wc.previewMon === modelData.name) || panelHere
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
    function info() {
      var p = null
      return JSON.stringify({ eligible: wc.eligible, mon: wc.curMon ? wc.curMon.name : "", shape: wc.curShape, maximized: wc.maximized,
        flyout: wc.flyoutOn, layouts: wc.curLayouts.map(function(l) { return l.id }), preview: wc.previewZone, previewMon: wc.previewMon,
        dwellLayouts: wc.layoutsOpenByDwell, gripping: wc.gripping, pickerMon: wc.pickerMon, pick: wc.previewPick })
    }
  }
}
