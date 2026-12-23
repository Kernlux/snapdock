// FuelDial — a car's fuel gauge as a 3D object (SnapDock 3.1.3): a chrome-rimmed dial with a dark
// face, E on the left and F on the right, a red needle with its own shadow that sweeps from F (full)
// to E (empty), a warning lamp (amber under a quarter, red under a tenth) and a tiny agent in the
// middle. Pure QML (Canvas + gradients + transforms) so it renders in Quickshell 0.3.1.
//   FuelDial { size: 48; level: 0.6 }        level 0..1; -1 = no data (NO needle at all, lamp off,
//   dimmed — a gauge with no wallet, no budget and no quota must never be able to read "full")
import QtQuick

Item {
  id: dial
  property real size: 48
  property real level: -1
  property bool big: size > 120            // the card's dial: thicker type, more ticks
  // 3.5.7: the dock-wide animation switch also stops this dial's warning-lamp blink and needle ease.
  property bool animate: true
  readonly property bool known: level >= 0
  readonly property real lv: known ? Math.max(0, Math.min(1, level)) : 0
  property real shown: lv                  // the needle eases to the new level
  Behavior on shown { enabled: dial.animate; NumberAnimation { duration: 900; easing.type: Easing.OutCubic } }
  // the sweep: E at -62° (left), F at +62° (right); pivot low on the face
  readonly property real sweep: 124
  readonly property real angle: -sweep / 2 + shown * sweep
  readonly property real px: size * 0.5
  readonly property real py: size * 0.60
  // a real boolean: comparing the colour to the string "transparent" is ALWAYS true in QML, which kept the glow
  // animation (and the render thread) running forever with the lamp off
  readonly property bool lampOn: known && lv < 0.25
  readonly property color lamp: !known ? "transparent" : lv < 0.10 ? "#ff3b3b" : lv < 0.25 ? "#ffb020" : "transparent"
  readonly property color needleRed: "#e8343a"

  implicitWidth: size; implicitHeight: size
  width: implicitWidth; height: implicitHeight
  opacity: known ? 1 : 0.78

  // ---- contact shadow + ground glow
  Rectangle { x: size * 0.16; y: size * 0.86; width: size * 0.68; height: size * 0.11; radius: height / 2; color: Qt.alpha("#000000", 0.45) }

  // ---- chrome rim (a thick ring with a brushed-metal gradient and a darker rim underneath)
  Rectangle {
    id: rimBack
    x: size * 0.05; y: size * 0.07; width: size * 0.9; height: width; radius: width / 2
    gradient: Gradient { orientation: Gradient.Vertical
      GradientStop { position: 0; color: "#2a2d33" } GradientStop { position: 1; color: "#0c0d10" } }
  }
  Rectangle {
    id: rim
    x: size * 0.05; y: size * 0.05; width: size * 0.9; height: width; radius: width / 2
    gradient: Gradient { orientation: Gradient.Vertical
      GradientStop { position: 0; color: "#f4f6fa" } GradientStop { position: 0.22; color: "#9aa1ad" }
      GradientStop { position: 0.5; color: "#dfe3ea" } GradientStop { position: 0.78; color: "#6e7684" } GradientStop { position: 1; color: "#c9ced8" } }
    border.width: Math.max(1, size * 0.012); border.color: Qt.alpha("#ffffff", 0.35)
  }
  // ---- the face (dark, slightly domed) with the scale
  Rectangle {
    id: face
    x: size * 0.12; y: size * 0.12; width: size * 0.76; height: width; radius: width / 2
    gradient: Gradient { orientation: Gradient.Vertical
      GradientStop { position: 0; color: "#2b2f3a" } GradientStop { position: 0.6; color: "#121419" } GradientStop { position: 1; color: "#0a0b0e" } }
    border.width: Math.max(1, size * 0.015); border.color: "#05060a"
  }
  Canvas {
    id: scale
    anchors.fill: parent
    onPaint: {
      var c = getContext("2d"); c.reset()
      var r = dial.size * 0.375, cx = dial.px, cy = dial.py
      var a0 = (-90 - dial.sweep / 2) * Math.PI / 180, a1 = (-90 + dial.sweep / 2) * Math.PI / 180
      // the arc
      c.lineWidth = Math.max(1, dial.size * 0.02); c.strokeStyle = "rgba(255,255,255,0.55)"
      c.beginPath(); c.arc(cx, cy, r, a0, a1); c.stroke()
      // the red reserve band (first eighth, on the E side)
      c.lineWidth = Math.max(1.5, dial.size * 0.045); c.strokeStyle = "rgba(232,52,58,0.9)"
      c.beginPath(); c.arc(cx, cy, r - c.lineWidth * 0.1, a0, a0 + (a1 - a0) * 0.125); c.stroke()
      // ticks: E, 1/4, 1/2, 3/4, F (+ minor ticks on the big dial)
      var n = dial.big ? 16 : 4
      for (var i = 0; i <= n; i++) {
        var majr = (i % (n / 4) === 0)
        var a = a0 + (a1 - a0) * i / n, len = majr ? dial.size * 0.07 : dial.size * 0.035
        c.lineWidth = Math.max(1, dial.size * (majr ? 0.022 : 0.012)); c.strokeStyle = majr ? "#ffffff" : "rgba(255,255,255,0.5)"
        c.beginPath(); c.moveTo(cx + Math.cos(a) * (r - len), cy + Math.sin(a) * (r - len)); c.lineTo(cx + Math.cos(a) * r, cy + Math.sin(a) * r); c.stroke()
      }
      // E and F — only for a gauge with a real level. A tokens-only provider (level -1) must never
      // read "E" (empty): its figure is a running total, not a tank.
      if (dial.level >= 0) {
        c.fillStyle = "#ffffff"; c.font = "bold " + Math.round(dial.size * (dial.big ? 0.085 : 0.13)) + "px sans-serif"; c.textAlign = "center"; c.textBaseline = "middle"
        c.fillText("E", cx + Math.cos(a0) * (r - dial.size * 0.16), cy + Math.sin(a0) * (r - dial.size * 0.16) + dial.size * 0.02)
        c.fillText("F", cx + Math.cos(a1) * (r - dial.size * 0.16), cy + Math.sin(a1) * (r - dial.size * 0.16) + dial.size * 0.02)
      }
      // the pump glyph (a small fuel can) under the arc
      if (dial.big) { c.font = Math.round(dial.size * 0.07) + "px sans-serif"; c.fillStyle = "rgba(255,255,255,0.7)"; c.fillText("⛽", cx, cy - dial.size * 0.12) }
    }
    Component.onCompleted: requestPaint()
    onWidthChanged: requestPaint()
  }
  Connections { target: dial; function onSizeChanged() { scale.requestPaint() } function onBigChanged() { scale.requestPaint() } }

  // ---- the warning lamp
  Rectangle {
    x: dial.px - width / 2; y: dial.py + size * 0.10; width: size * 0.11; height: width; radius: width / 2
    color: !dial.lampOn ? "#1a1c22" : dial.lamp
    border.width: 1; border.color: Qt.alpha("#000000", 0.6)
    Rectangle { visible: dial.lampOn; anchors.centerIn: parent; width: parent.width * 2.2; height: width; radius: width / 2; color: Qt.alpha(dial.lamp, 0.28); z: -1
      SequentialAnimation on opacity { running: dial.animate && dial.lampOn && dial.visible; loops: Animation.Infinite
        NumberAnimation { to: 0.35; duration: 700; easing.type: Easing.InOutSine } NumberAnimation { to: 1; duration: 700; easing.type: Easing.InOutSine } } }
  }

  // ---- the tiny agent in the middle (a little robot head)
  Item {
    x: dial.px - width / 2; y: dial.py - size * 0.255 - height / 2; width: size * 0.13; height: size * 0.105
    Rectangle { anchors.fill: parent; radius: width * 0.25; color: "#c7cdd8"; border.width: 1; border.color: "#2a2e36" }
    Rectangle { x: parent.width * 0.42; y: -parent.height * 0.3; width: parent.width * 0.16; height: parent.height * 0.35; color: "#c7cdd8" }
    Rectangle { x: parent.width * 0.22; y: parent.height * 0.3; width: parent.width * 0.2; height: parent.height * 0.3; radius: 1; color: "#1fb6ff" }
    Rectangle { x: parent.width * 0.58; y: parent.height * 0.3; width: parent.width * 0.2; height: parent.height * 0.3; radius: 1; color: "#1fb6ff" }
  }

  // ---- the needle (shadow first, then the red needle, then the hub)
  Item {
    id: needle
    visible: dial.known          // unknown = no needle: nothing to point at, so nothing points at F
    x: dial.px; y: dial.py
    transform: Rotation { origin.x: 0; origin.y: 0; angle: dial.angle }
    Rectangle { x: -size * 0.018 + size * 0.02; y: -size * 0.325 + size * 0.025; width: size * 0.036; height: size * 0.345; radius: width / 2; color: Qt.alpha("#000000", 0.5) }   // drop shadow
    Rectangle { x: -size * 0.018; y: -size * 0.325; width: size * 0.036; height: size * 0.345; radius: width / 2
      gradient: Gradient { GradientStop { position: 0; color: "#ff6b6f" } GradientStop { position: 0.5; color: dial.needleRed } GradientStop { position: 1; color: "#9c1d22" } } }
  }
  Rectangle { x: dial.px - width / 2; y: dial.py - height / 2; width: size * 0.1; height: width; radius: width / 2
    gradient: Gradient { GradientStop { position: 0; color: "#e9ecf2" } GradientStop { position: 1; color: "#5b616d" } } border.width: 1; border.color: "#0b0c10" }

  // ---- the glass dome: a soft highlight across the top half
  Rectangle {
    x: size * 0.16; y: size * 0.13; width: size * 0.68; height: size * 0.34; radius: height / 2
    gradient: Gradient { orientation: Gradient.Vertical
      GradientStop { position: 0; color: Qt.alpha("#ffffff", 0.30) } GradientStop { position: 1; color: Qt.alpha("#ffffff", 0.02) } }
  }
  Rectangle {   // a small specular spot on the rim
    x: size * 0.22; y: size * 0.09; width: size * 0.16; height: size * 0.06; radius: height / 2; rotation: -20; color: Qt.alpha("#ffffff", 0.7)
  }
}
