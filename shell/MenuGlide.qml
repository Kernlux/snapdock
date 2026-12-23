// The indicator of the glass menus. Three looks of our own, inspired by the three teal bars of a glass-nav reel (look and motion only):
//   A  "arch":  a glowing teal rail runs down the menu's leading edge and rises into a smooth arch around the hovered row; a dot marks it.
//   B  "lamp":  a short bright cap sits on the leading edge of the menu and a soft cone of light fans out over the hovered row.
//   C  "ring":  a teal puck with a light ring and glow sits behind the row's icon; in transit it stretches into a blob (squash and stretch).
// All three GLIDE from row to row (never teleport) and STRETCH while travelling, then settle: the edge it moves toward runs on a stiff spring,
// the edge it leaves trails on a soft one. When it first appears the shape widens FIRST; the row's label brightens only after (`arrive`, 0..1).
// Costs nothing while idle: the springs run only while it moves. With motion off (Animations off, Light mode, Menus: off) it sits on the row.
// Rows tell it where the pointer is with enter(row) / leave(row). The leading edge is the left (right in right-to-left layouts).
import QtQuick
import QtQuick.Shapes

Item {
  id: g
  property Item hot: null             // the row the pointer is on
  property bool motion: Where.motion
  property string variant: Where.glassVariant     // "a" | "b" | "c"
  property bool warn: false           // the row under the pointer is a dangerous one (red instead of teal)
  property bool rtl: false
  property real topE: 0               // the indicator's two edges along the menu, in this item's coordinates
  property real botE: 0
  property real tTop: 0
  property real tBot: 0
  property real leadX: 0              // the hot row's leading edge, and its width
  property real rowW: 0
  property real dir: 1                // +1 moving down (bottom edge leads), -1 moving up
  property bool jumping: false
  property real wf: 1                 // 0.5 .. 1: how developed the shape is (it grows from narrow when it first appears)
  property real shown: 0              // 0 .. 1 fade
  readonly property real dist: Math.abs(topE - tTop) + Math.abs(botE - tBot)
  readonly property real arrive: hot ? Math.max(0, Math.min(1, 1 - dist / 28)) * (wf >= 0.97 ? 1 : 0) : 0
  readonly property real s: rtl ? -1 : 1
  readonly property real ac: (topE + botE) / 2
  readonly property real len: Math.max(8, botE - topE)
  readonly property real grow: Math.max(0, Math.min(1, (wf - 0.5) * 2))
  readonly property color c1: warn ? "#ff8a8a" : "#5eead4"      // bright teal
  anchors.fill: parent
  z: 0
  visible: variant !== ""

  function enter(row, danger) { leaveT.stop(); warn = danger === true; if (hot !== row) { hot = row } }
  function leave(row) { if (hot === row) leaveT.restart() }
  Timer { id: leaveT; interval: 90; onTriggered: g.hot = null }

  function aim() {
    if (!hot) return
    var p = hot.mapToItem(g, 0, 0)
    var t = p.y, b = p.y + hot.height
    leadX = rtl ? p.x + hot.width : p.x; rowW = hot.width
    var appearing = shown < 0.05
    if (appearing) {
      jumping = true; topE = t; botE = b; tTop = t; tBot = b; jumping = false
      if (motion) { wf = 0.5; widen.restart() } else wf = 1
    } else {
      dir = (t + b) >= (tTop + tBot) ? 1 : -1     // set the direction BEFORE the new targets: the springs read it when the value changes
      tTop = t; tBot = b; topE = t; botE = b
    }
  }
  onHotChanged: { if (hot) { aim(); fadeA.to = 1; fadeA.restart() } else { fadeA.to = 0; fadeA.restart() } }
  Connections { target: g.hot; ignoreUnknownSignals: true
    function onYChanged() { g.aim() }
    function onHeightChanged() { g.aim() }
    function onWidthChanged() { g.aim() }
  }

  Behavior on topE { enabled: g.motion && !g.jumping
    SpringAnimation { spring: g.dir > 0 ? 2.2 : 5.2; damping: 0.30; mass: 1; epsilon: 0.3 } }
  Behavior on botE { enabled: g.motion && !g.jumping
    SpringAnimation { spring: g.dir > 0 ? 5.2 : 2.2; damping: 0.30; mass: 1; epsilon: 0.3 } }
  NumberAnimation { id: widen; target: g; property: "wf"; to: 1; duration: 170; easing.type: Easing.OutCubic }
  NumberAnimation { id: fadeA; target: g; property: "shown"; duration: g.motion ? 130 : 0; easing.type: Easing.OutQuad }

  // ---- A: the arch on the rail ----
  readonly property real railX: leadX - s * 3
  readonly property real archD: 17 * grow                               // how far the arch rises from the rail
  readonly property string archPath: {
    var x = railX, d = s * archD, hw = len / 2 + 7
    var A = ac - hw - 15, B = ac - hw * 0.45, C = ac + hw * 0.45, D = ac + hw + 15
    var k = (B - A) * 0.55, k2 = (D - C) * 0.55, y0 = 12, y1 = Math.max(y0 + 20, g.height - 12)
    return "M " + x + " " + y0 + " L " + x + " " + A + " C " + x + " " + (A + k) + " " + (x + d) + " " + (B - k) + " " + (x + d) + " " + B +
           " L " + (x + d) + " " + C + " C " + (x + d) + " " + (C + k2) + " " + x + " " + (D - k2) + " " + x + " " + D + " L " + x + " " + y1
  }
  Item {
    visible: g.variant === "a" && g.shown > 0.01
    opacity: g.shown
    anchors.fill: parent
    Rectangle {   // the misty light behind the lit row, strongest at the rail
      x: g.rtl ? g.railX - width : g.railX
      y: g.topE; width: Math.max(10, g.rowW * 0.62 * g.grow); height: g.len; radius: 8
      gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: 0.0; color: g.rtl ? "#00000000" : (g.warn ? "#52ff5a5a" : "#522dd4bf") }
        GradientStop { position: 1.0; color: g.rtl ? (g.warn ? "#52ff5a5a" : "#522dd4bf") : "#00000000" }
      }
    }
    Shape {
      anchors.fill: parent
      ShapePath { strokeColor: g.warn ? "#33ff5a5a" : "#332dd4bf"; strokeWidth: 9; fillColor: "transparent"; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
        PathSvg { path: g.archPath } }
      ShapePath { strokeColor: g.warn ? "#ccff8a8a" : "#e05eead4"; strokeWidth: 2.2; fillColor: "transparent"; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
        PathSvg { path: g.archPath } }
    }
    Rectangle {   // the dot that marks the row, with a small halo
      x: g.railX + g.s * g.archD - 4; y: g.ac - 4; width: 8; height: 8; radius: 4
      color: g.warn ? "#66ff8a8a" : "#665eead4"; opacity: g.grow
      Rectangle { anchors.centerIn: parent; width: 5; height: 5; radius: 2.5; color: g.warn ? "#ffffe0e0" : "#ffeafffb" }
    }
  }

  // ---- B: the lamp: a cap on the edge and a cone of light over the row ----
  readonly property real capH: Math.max(12, len * 0.5) * (0.4 + 0.6 * grow)
  readonly property real coneW: Math.max(40, rowW * 0.92)
  Item {
    visible: g.variant === "b" && g.shown > 0.01
    opacity: g.shown
    anchors.fill: parent
    Shape {
      anchors.fill: parent
      ShapePath {
        fillGradient: LinearGradient {
          x1: g.railX; y1: 0; x2: g.railX + g.s * g.coneW; y2: 0
          GradientStop { position: 0.0; color: g.warn ? "#70ff5a5a" : "#662dd4bf" }
          GradientStop { position: 0.55; color: g.warn ? "#1cff5a5a" : "#1c2dd4bf" }
          GradientStop { position: 1.0; color: "#002dd4bf" }
        }
        strokeColor: "transparent"
        startX: g.railX; startY: g.ac - g.capH / 2
        PathLine { x: g.railX + g.s * g.coneW * g.grow; y: g.topE - 2 }
        PathLine { x: g.railX + g.s * g.coneW * g.grow; y: g.botE + 2 }
        PathLine { x: g.railX; y: g.ac + g.capH / 2 }
      }
    }
    Rectangle {   // glow of the cap
      x: (g.rtl ? g.railX - 3 : g.railX) - 4; y: g.ac - g.capH / 2 - 4; width: 11; height: g.capH + 8; radius: 6
      color: g.warn ? "#26ff5a5a" : "#262dd4bf"
    }
    Rectangle {   // the cap: short, bright, pinned to the edge
      x: g.rtl ? g.railX - 4 : g.railX; y: g.ac - g.capH / 2; width: 4; height: g.capH; radius: 2
      color: g.c1
    }
  }

  // ---- C: the puck behind the row's icon; a blob while it travels ----
  readonly property real puckD: 28
  readonly property real puckH: Math.max(puckD, len - 2)
  readonly property real puckW: puckD * (1 - 0.30 * Math.max(0, Math.min(1, (puckH - puckD) / 70))) * (0.55 + 0.45 * grow)
  Item {
    visible: g.variant === "c" && g.shown > 0.01
    opacity: g.shown
    anchors.fill: parent
    readonly property real cxp: g.leadX + g.s * Where.slotCX
    Rectangle {   // a faint tint along the whole row, so the row itself reads as lit
      x: g.rtl ? g.leadX - g.rowW : g.leadX; y: g.topE; width: g.rowW * g.grow; height: g.len; radius: 10
      gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: 0.0; color: g.rtl ? "#00000000" : (g.warn ? "#26ff5a5a" : "#262dd4bf") }
        GradientStop { position: 1.0; color: g.rtl ? (g.warn ? "#26ff5a5a" : "#262dd4bf") : "#00000000" }
      }
    }
    Rectangle {   // soft glow
      x: parent.cxp - g.puckW / 2 - 5; y: g.ac - g.puckH / 2 - 5; width: g.puckW + 10; height: g.puckH + 10; radius: Math.min(width, height) / 2
      color: g.warn ? "#26ff5a5a" : "#262dd4bf"
    }
    Rectangle {   // the puck: dark teal glass with a lighter ring
      x: parent.cxp - g.puckW / 2; y: g.ac - g.puckH / 2; width: g.puckW; height: g.puckH; radius: Math.min(width, height) / 2
      gradient: Gradient {
        GradientStop { position: 0.0; color: g.warn ? "#59a63a3a" : "#59239e92" }
        GradientStop { position: 1.0; color: g.warn ? "#59631f1f" : "#590e5754" }
      }
      border.width: 1.5; border.color: g.warn ? "#b3ffb0b0" : "#b3a6fff0"
      Rectangle { x: parent.width * 0.2; y: 2; width: parent.width * 0.6; height: 1; radius: 0.5; color: "#66ffffff" }
    }
  }
}
