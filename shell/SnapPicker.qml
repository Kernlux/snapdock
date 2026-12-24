// Snap layouts + snap assist (Windows-11 style), user-level Quickshell only - no compositor plugin.
//   1. Hover the thin strip at the top-centre of a screen -> a layout picker drops down.
//   2. Click a spot in a layout -> the focused window snaps there.
//   3. Snap assist: the OTHER open windows on that workspace are offered for each remaining spot.
// Event-driven: nothing runs while the picker is closed (the trigger strip is a 4px MouseArea).
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "snaplib.js" as Snap

Scope {
  id: sp
  required property var root
  property bool open: false
  property var screenObj: Quickshell.screens.length ? Quickshell.screens[0] : null
  property var target: null          // HyprlandToplevel being placed
  property var layout: null          // chosen layout {name, z:[[x,y,w,h]...]}
  property int stage: 0              // 0 = choose layout, 1 = assist (choose windows for the remaining spots)
  property int nextZone: -1
  property var placed: []            // zone indexes already filled
  property var cands: []             // windows still offered
  property string notice: ""
  property alias face: card

  // The layouts depend on the monitor being placed on: a portrait screen offers stacked layouts and a bottom row of two,
  // a landscape one offers side-by-side. Zones are normalised x,y,w,h inside that monitor's usable area.
  readonly property var monInfo: screenObj ? root.hy.monitorByName(screenObj.name) : null
  readonly property var layouts: monInfo ? Snap.layouts(monInfo) : []
  readonly property string shapeName: monInfo ? Snap.shape(monInfo) : "landscape"

  function log(m) { root.log("picker: " + m) }

  function usable(s) { return root.hy.usable(s) }
  function place(t, z) {
    // (placeOn un-maximizes a maximized window itself, exactly once; doing it here too toggled it back)
    root.hy.snapNorm(t, z, screenObj ? screenObj.name : "")
  }
  function addrOf(t) { return "0x" + t.address }
  function findWin(addr) {
    var ts = Hyprland.toplevels.values
    for (var i = 0; i < ts.length; i++) if (addrOf(ts[i]) === addr) return ts[i]
    return null
  }
  function openFor(s, t) {   // s = QuickshellScreen, t = HyprlandToplevel (default: the focused one)
    Hyprland.refreshToplevels()          // lastIpcObject is a cache: refresh so maximized/fullscreen state is current
    screenObj = s || screenObj
    target = t || Hyprland.activeToplevel
    layout = null; stage = 0; placed = []; cands = []; nextZone = -1
    notice = target ? "" : "Click a window first, then choose a layout"
    open = true
  }
  function close() { open = false; stage = 0; layout = null; assistOnly = false }

  // Snap assist after a DRAG drop: the window is already placed in spot `spot` of layout `layoutId` on monitor `mon`. Show the
  // remaining spots of that layout lit on the screen itself, and offer the other windows (real thumbnails) for the next empty one.
  property bool assistOnly: false          // true = no layout grid, started from a drop
  function beginAssist(mon, layoutId, spot, t) {
    var m = root.hy.monitorByName(mon); if (!m) return "no monitor"
    var L = Snap.layouts(m), lay = null
    for (var i = 0; i < L.length; i++) if (L[i].id === layoutId) lay = L[i]
    if (!lay || lay.z.length < 2) return "single zone"
    for (var s = 0; s < Quickshell.screens.length; s++) if (Quickshell.screens[s].name === mon) screenObj = Quickshell.screens[s]
    Hyprland.refreshToplevels()
    target = t; layout = lay; placed = [spot]; usedWins = [addrOf(t)]; assistOnly = true; notice = ""
    var r = advance()
    if (stage === 1) open = true
    return r
  }
  // the next empty spot, in screen pixels, for the on-screen highlight
  readonly property var nextRect: (layout && nextZone >= 0 && monInfo) ? Snap.normRect(monInfo, layout.z[nextZone]) : null
  Timer { id: assistAway; interval: 12000; running: sp.open && sp.assistOnly && !cardHover.hovered; onTriggered: sp.close() }
  property alias cardHoverRef: cardHover

  // pick spot `zi` of layout `li` for the target window; then move on to assist for the remaining spots
  function pick(li, zi) {
    if (!target) { notice = "Click a window first, then choose a layout"; return "no target" }
    layout = layouts[li]
    place(target, layout.z[zi])
    placed = [zi]
    log("snapped " + addrOf(target) + " -> " + layout.name + " spot " + zi)
    return advance()
  }
  function advance() {
    var ws = target && target.lastIpcObject && target.lastIpcObject.workspace ? target.lastIpcObject.workspace.id : -1
    var nz = -1
    for (var k = 0; k < layout.z.length; k++) if (placed.indexOf(k) < 0) { nz = k; break }
    if (nz < 0) { close(); return "layout complete" }
    var out = [], ts = Hyprland.toplevels.values
    for (var i = 0; i < ts.length; i++) {
      var t = ts[i], o = t.lastIpcObject
      if (t === target || !o || !o.mapped || !o.workspace || o.workspace.id !== ws || root.hy.isMinimized(t)) continue
      if (usedWins.indexOf(addrOf(t)) >= 0) continue
      out.push(t)
    }
    if (out.length === 0) { close(); return "no other windows to offer" }
    cands = out; nextZone = nz; stage = 1
    return "assist: " + out.length + " window(s) for spot " + nz
  }
  property var usedWins: []
  onTargetChanged: usedWins = target ? [addrOf(target)] : []
  function assist(t) {
    place(t, layout.z[nextZone])
    usedWins = usedWins.concat([addrOf(t)]); placed = placed.concat([nextZone])
    log("assist " + addrOf(t) + " -> spot " + nextZone)
    return advance()
  }
  // double-click: focused window fills the screen (maximized); again = back to what it was
  function toggleMax() {
    var t = Hyprland.activeToplevel; if (!t) return "no window"
    if (root.hy.isMaximized(t)) { root.hy.unmaximizeWin(t); return "restored" }
    root.hy.maximizeWin(t); return "maximized"
  }
  function skipSpot() { placed = placed.concat([nextZone]); return advance() }

  // ---- trigger: a thin hover strip at the top-centre of every screen ----
  Variants {
    model: Quickshell.screens
    PanelWindow {
      required property var modelData
      screen: modelData
      anchors { top: true }
      implicitWidth: 260; implicitHeight: 4
      exclusionMode: ExclusionMode.Ignore
      color: "transparent"
      WlrLayershell.namespace: "snapdock-snap-trigger"
      WlrLayershell.layer: WlrLayer.Top
      Rectangle { anchors.fill: parent; radius: 2; color: hit.containsMouse ? "#884cc2ff" : "#14ffffff" }
      MouseArea {
        id: hit; anchors.fill: parent; hoverEnabled: true
        onEntered: hoverOpen.restart(); onExited: hoverOpen.stop()
        onDoubleClicked: { hoverOpen.stop(); sp.toggleMax() }   // double-click the top strip: focused window -> one big window / back
      }
      Timer { id: hoverOpen; interval: 150; onTriggered: sp.openFor(modelData, null) }
    }
  }

  // ---- the empty spot being filled, lit on the screen itself (assist) ----
  Variants {
    model: Quickshell.screens
    PanelWindow {
      id: hl
      required property var modelData
      screen: modelData
      visible: sp.open && sp.stage === 1 && !!sp.nextRect && !!sp.screenObj && sp.screenObj.name === modelData.name
      anchors { top: true; bottom: true; left: true; right: true }
      exclusionMode: ExclusionMode.Ignore
      color: "transparent"
      mask: Region {}
      WlrLayershell.namespace: "snapdock-snap-assist-spot"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
      Rectangle {
        x: sp.nextRect ? sp.nextRect.x - hl.modelData.x + 6 : 0; y: sp.nextRect ? sp.nextRect.y - hl.modelData.y + 6 : 0
        width: sp.nextRect ? sp.nextRect.w - 12 : 0; height: sp.nextRect ? sp.nextRect.h - 12 : 0
        radius: 14; color: "#224cc2ff"; border.color: "#cc4cc2ff"; border.width: 2
        Text { anchors.centerIn: parent; text: Tr.t("Pick a window for this spot"); color: "#cceef2fb"; font.pixelSize: 16; visible: parent.width > 260 }
      }
    }
  }

  // ---- the picker ----
  PanelWindow {
    id: win
    visible: sp.open
    screen: sp.screenObj
    anchors { top: true }
    margins.top: sp.assistOnly ? 70 : 8
    implicitWidth: card.width; implicitHeight: card.height
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "snapdock-snap"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Rectangle {
      id: card
      width: Math.max(grid.implicitWidth, 420) + 36
      height: head.height + (sp.stage === 0 ? grid.implicitHeight : assistCol.implicitHeight) + 44
      radius: 18; color: "#f012141c"; border.color: "#33ffffff"; border.width: 1
      HoverHandler { id: cardHover; onHoveredChanged: { if (!hovered) leaveTimer.restart(); else { leaveTimer.stop(); idleClose.stop() } } }
      // opened by the top-edge strip but never pointed at: put it away by itself (it used to stay and cover the window handles below it)
      Timer { id: idleClose; interval: 2800; onTriggered: if (!cardHover.hovered) sp.close() }
      Connections { target: sp; function onOpenChanged() { if (sp.open) idleClose.restart(); else idleClose.stop() } }
      Timer { id: leaveTimer; interval: 700; onTriggered: sp.close() }

      Column {
        id: head
        x: 18; y: 14; spacing: 2
        Text { text: sp.stage === 0 ? Tr.t("Snap layouts") : Tr.t("Snap assist"); color: "#eef2fb"; font.pixelSize: 15; font.bold: true
               MouseArea { anchors.fill: parent; onDoubleClicked: { sp.toggleMax(); sp.close() } } }
        Text {
          width: card.width - 36; wrapMode: Text.Wrap; font.pixelSize: 11
          color: sp.notice !== "" ? "#ffb4a8" : "#8d97ad"
          text: sp.notice !== "" ? sp.notice
              : sp.stage === 0 ? (sp.target ? "Where should \"" + (sp.target.title || "this window") + "\" go?" : "")
              : "Pick a window for the highlighted spot"
        }
      }

      // stage 0: layout thumbnails
      Grid {
        id: grid
        visible: sp.stage === 0
        x: Math.round((card.width - grid.implicitWidth) / 2); y: head.y + head.height + 12
        columns: 4; spacing: 12
        Repeater {
          model: sp.layouts
          delegate: Column {
            id: lay
            required property var modelData
            required property int index
            spacing: 4
            Rectangle {
              width: sp.shapeName === "portrait" ? 44 : 92; height: sp.shapeName === "portrait" ? 78 : 58; radius: 8; color: "#1d212d"; border.color: "#2b3142"
              Repeater {
                model: lay.modelData.z
                delegate: Rectangle {
                  required property var modelData
                  required property int index
                  x: 3 + modelData[0] * (parent.width - 6); y: 3 + modelData[1] * (parent.height - 6)
                  width: modelData[2] * (parent.width - 6) - 2; height: modelData[3] * (parent.height - 6) - 2; radius: 4
                  color: spot.containsMouse ? "#4cc2ff" : "#39435a"
                  MouseArea { id: spot; anchors.fill: parent; hoverEnabled: true; onClicked: sp.pick(lay.index, index) }
                }
              }
            }
            Text { textFormat: Text.PlainText; text: lay.modelData.name; color: "#a3adc4"; font.pixelSize: 10; anchors.horizontalCenter: parent.horizontalCenter }
          }
        }
      }

      // stage 1: offer the other windows for the next empty spot
      Column {
        id: assistCol
        visible: sp.stage === 1
        x: 18; y: head.y + head.height + 12; spacing: 8
        Rectangle {   // where it will go
          width: 120; height: 70; radius: 8; color: "#1d212d"; border.color: "#2b3142"
          Repeater {
            model: sp.layout ? sp.layout.z : []
            delegate: Rectangle {
              required property var modelData
              required property int index
              x: 3 + modelData[0] * 114; y: 3 + modelData[1] * 64
              width: modelData[2] * 114 - 2; height: modelData[3] * 64 - 2; radius: 4
              color: index === sp.nextZone ? "#4cc2ff" : (sp.placed.indexOf(index) >= 0 ? "#2f6bff" : "#39435a")
            }
          }
        }
        Row {
          spacing: 14
          Row { spacing: 5; Rectangle { width: 10; height: 10; radius: 2; color: "#2f6bff"; anchors.verticalCenter: parent.verticalCenter } Text { text: Tr.t("already placed"); color: "#8d97ad"; font.pixelSize: 11 } }
          Row { spacing: 5; Rectangle { width: 10; height: 10; radius: 2; color: "#4cc2ff"; anchors.verticalCenter: parent.verticalCenter } Text { text: Tr.t("this spot"); color: "#8d97ad"; font.pixelSize: 11 } }
        }
        Flow {
          width: card.width - 36; spacing: 8
          Repeater {
            model: sp.cands
            delegate: Rectangle {
              id: wcard
              required property var modelData
              width: 168; height: 128; radius: 10; color: wm.containsMouse ? "#2b3550" : "#1d212d"; border.color: wm.containsMouse ? "#4cc2ff" : "#2b3142"
              // a real picture of the window, taken once (live: false) while this panel is open; it stops when the panel closes
              ScreencopyView {
                id: shot
                x: 6; y: 6; width: parent.width - 12; height: 84
                captureSource: sp.open && sp.stage === 1 && !sp.root.lite && wcard.modelData.wayland ? wcard.modelData.wayland : null
                live: false
              }
              Rectangle { x: 6; y: 6; width: parent.width - 12; height: 84; radius: 6; color: "#12141b"; visible: !shot.hasContent
                Text { textFormat: Text.PlainText; anchors.centerIn: parent; text: (wcard.modelData.wayland ? wcard.modelData.wayland.appId : "") || Tr.t("window"); color: "#6b7691"; font.pixelSize: 11 } }
              Text { textFormat: Text.PlainText; x: 8; y: 94; width: parent.width - 16; elide: Text.ElideRight; text: wcard.modelData.title || Tr.t("(untitled)"); color: "#eef2fb"; font.pixelSize: 11 }
              Text { textFormat: Text.PlainText; x: 8; y: 110; width: parent.width - 16; elide: Text.ElideRight; text: wcard.modelData.wayland ? wcard.modelData.wayland.appId : ""; color: "#a3adc4"; font.pixelSize: 9 }
              MouseArea { id: wm; anchors.fill: parent; hoverEnabled: true; onClicked: sp.assist(wcard.modelData) }
            }
          }
          Rectangle {
            width: 70; height: 44; radius: 10; color: sk.containsMouse ? "#2b3550" : "transparent"; border.color: "#2b3142"
            Text { anchors.centerIn: parent; text: Tr.t("Skip"); color: "#c7cfe0"; font.pixelSize: 12 }
            MouseArea { id: sk; anchors.fill: parent; hoverEnabled: true; onClicked: sp.skipSpot() }
          }
        }
      }
    }
  }
}
