// FancyZones editor: drag to draw zones, click a zone to apply it to the active
// window, persist per monitor (normalized 0..1) via sd-settings.
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

PanelWindow {
  id: win
  required property var root
  property bool open: false
  property bool ready: false
  property bool drawMode: false
  property var screen: Where.screen()
  property var zoneList: []          // normalized [{x,y,w,h}]
  property rect draft: Qt.rect(0, 0, 0, 0)
  property var dragOrigin: null

  visible: open
  anchors { top: true; bottom: true; left: true; right: true }
  margins { top: 0; bottom: 0; left: 0; right: 0 }
  exclusionMode: ExclusionMode.Ignore
  color: "transparent"
  WlrLayershell.layer: WlrLayer.Top
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

  onOpenChanged: if (open) { screen = Where.screen(); loadZones(); drawMode = false; draft = Qt.rect(0,0,0,0); dragOrigin = null }

  function monName() { return screen ? screen.name : "" }
  function loadZones() { zoneList = root.zones[monName()] || [] }
  function saveZones() { root.settingsCmd(["zone", monName(), JSON.stringify(zoneList)]) }

  function norm(r) {
    var W = screen.width, H = screen.height
    var x = Math.max(0, Math.min(1, r.x / W)), y = Math.max(0, Math.min(1, r.y / H))
    var w = Math.min(1 - x, r.width / W), h = Math.min(1 - y, r.height / H)
    return { x: x, y: y, w: w, h: h }
  }
  function addDraft() {
    if (draft.width < 8 || draft.height < 8) return
    zoneList = zoneList.concat([norm(draft)])
    saveZones()
  }
  function applyZone(z) {
    var t = Hyprland.activeToplevel
    if (!t) { root.log("zones: no active window to apply"); return }
    root.hy.snapNorm(t, [z.x, z.y, z.w, z.h], screen ? screen.name : "")
    win.open = false
  }
  function clearZones() { zoneList = []; saveZones() }
  // ---- one-click layouts: N columns / rows / grid. "N per screen, however you want": draw your own with the pencil ----
  function preset(kind) {
    var z = []
    if (kind === "1") z = [{ x: 0, y: 0, w: 1, h: 1 }]
    else if (kind === "2") z = [{ x: 0, y: 0, w: .5, h: 1 }, { x: .5, y: 0, w: .5, h: 1 }]
    else if (kind === "3") z = [{ x: 0, y: 0, w: 1/3, h: 1 }, { x: 1/3, y: 0, w: 1/3, h: 1 }, { x: 2/3, y: 0, w: 1/3, h: 1 }]
    else if (kind === "4") z = [{ x: 0, y: 0, w: .25, h: 1 }, { x: .25, y: 0, w: .25, h: 1 }, { x: .5, y: 0, w: .25, h: 1 }, { x: .75, y: 0, w: .25, h: 1 }]
    else if (kind === "2x2") z = [{ x: 0, y: 0, w: .5, h: .5 }, { x: .5, y: 0, w: .5, h: .5 }, { x: 0, y: .5, w: .5, h: .5 }, { x: .5, y: .5, w: .5, h: .5 }]
    else if (kind === "rows2") z = [{ x: 0, y: 0, w: 1, h: .5 }, { x: 0, y: .5, w: 1, h: .5 }]
    else if (kind === "rows3") z = [{ x: 0, y: 0, w: 1, h: 1/3 }, { x: 0, y: 1/3, w: 1, h: 1/3 }, { x: 0, y: 2/3, w: 1, h: 1/3 }]
    else if (kind === "main") z = [{ x: 0, y: 0, w: .6, h: 1 }, { x: .6, y: 0, w: .4, h: .5 }, { x: .6, y: .5, w: .4, h: .5 }]
    zoneList = z; saveZones(); drawMode = false
  }
  // put the open windows of THIS screen into the zones, most recently used first; extra windows are left alone
  function fillAll() {
    var ts = Hyprland.toplevels.values, mine = []
    for (var i = 0; i < ts.length; i++) {
      var t = ts[i], o = t.lastIpcObject
      if (!o || !o.mapped || !o.workspace || o.workspace.id < 0 || root.isMinimized(t)) continue
      if (!t.monitor || t.monitor.name !== screen.name) continue
      mine.push(t)
    }
    mine.sort(function(a, b) { return (a.lastIpcObject.focusHistoryID || 0) - (b.lastIpcObject.focusHistoryID || 0) })
    var n = Math.min(mine.length, zoneList.length)
    for (var k = 0; k < n; k++) {
      var z = zoneList[k]
      root.hy.snapNorm(mine[k], [z.x, z.y, z.w, z.h], screen.name)
    }
    root.log("zones: filled " + n + " zone(s) on " + screen.name)
    win.open = false
  }

  Rectangle {
    anchors.fill: parent
    color: drawMode ? "#8810141c" : "#33000000"
    // draw / apply interaction
    MouseArea {
      anchors.fill: parent
      onPressed: function(m) {
        if (win.drawMode) { win.dragOrigin = Qt.point(m.x, m.y); win.draft = Qt.rect(m.x, m.y, 0, 0) }
        else win.open = false   // click empty space closes (apply via zone click)
      }
      onPositionChanged: function(m) {
        if (win.drawMode && win.dragOrigin) {
          var x = Math.min(win.dragOrigin.x, m.x), y = Math.min(win.dragOrigin.y, m.y)
          win.draft = Qt.rect(x, y, Math.abs(m.x - win.dragOrigin.x), Math.abs(m.y - win.dragOrigin.y))
        }
      }
      onReleased: function(m) { if (win.drawMode) { win.addDraft(); win.dragOrigin = null; win.draft = Qt.rect(0,0,0,0) } }
    }
    // existing zones (click to apply)
    Repeater {
      model: win.zoneList
      delegate: Rectangle {
        required property var modelData
        x: win.screen ? modelData.x * win.screen.width : 0
        y: win.screen ? modelData.y * win.screen.height : 0
        width: win.screen ? modelData.w * win.screen.width : 0
        height: win.screen ? modelData.h * win.screen.height : 0
        color: "#18222f42"; border.color: "#4CC2FF"; border.width: 2; radius: 6
        MouseArea { anchors.fill: parent; onClicked: win.applyZone(modelData) }
      }
    }
    // draft rectangle while drawing
    Rectangle {
      visible: win.drawMode && win.draft.width > 0
      x: win.draft.x; y: win.draft.y; width: win.draft.width; height: win.draft.height
      color: "#22ffffff"; border.color: "#4CC2FF"; border.width: 2
    }
    Column {
      anchors { top: parent.top; horizontalCenter: parent.horizontalCenter; topMargin: 28 }
      spacing: 8
      Row {
        spacing: 8
        MenuBtn { sym: "✎"; tip: Tr.t("draw zones"); width: 44; height: 40; onClicked: { win.drawMode = !win.drawMode; if (!win.drawMode) { win.draft = Qt.rect(0,0,0,0); win.dragOrigin = null } } }
        MenuBtn { sym: "⌫"; tip: Tr.t("clear zones"); width: 44; height: 40; onClicked: win.clearZones() }
        MenuBtn { sym: "▦"; tip: Tr.t("put my open windows into the zones"); width: 44; height: 40; onClicked: win.fillAll() }
        MenuBtn { sym: "✓"; tip: Tr.t("done"); width: 44; height: 40; onClicked: win.open = false }
      }
      Row {
        spacing: 6; anchors.horizontalCenter: parent.horizontalCenter
        Repeater {
          model: [ { k: "1", t: "1" }, { k: "2", t: "2" }, { k: "3", t: "3" }, { k: "4", t: "4" }, { k: "2x2", t: "2×2" }, { k: "rows2", t: "2 rows" }, { k: "rows3", t: "3 rows" }, { k: "main", t: "main+2" } ]
          delegate: Rectangle {
            required property var modelData
            width: 58; height: 30; radius: 8; color: pm.containsMouse ? "#2a3346" : "#1c1f2b"; border.color: "#33ffffff"
            Text { anchors.centerIn: parent; text: modelData.t; color: "#fff"; font.pixelSize: 12 }
            MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; onClicked: win.preset(modelData.k) }
          }
        }
      }
      Text {
        anchors.horizontalCenter: parent.horizontalCenter; color: "#ffffff"; font.pixelSize: 13
        text: (win.screen ? win.screen.name + ": " : "") + (win.drawMode ? Tr.t("Drag to draw a zone (release to add)") : (win.zoneList.length ? win.zoneList.length + " zone(s) — click a zone to snap the active window, ▦ fills them with your open windows" : Tr.t("Pick 1 / 2 / 3 / 4 above, or ✎ to draw your own")))
      }
    }
  }
}
