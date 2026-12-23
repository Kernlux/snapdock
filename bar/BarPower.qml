// The power menu, drawn INSIDE the bar's own fixed-size layer (so it never resizes anything). Restart / shut down / log out need a second click.
import QtQuick
import Quickshell
import Quickshell.Io

Rectangle {
  id: pm
  property bool open: false
  property string armed: ""
  property color panel: Qt.rgba(0.07, 0.06, 0.16, 0.94)
  property color tone: "#ffffff"
  signal closeRequested()
  // Slide out of the bar (Settings > Menus slide out): the panel grows downward from the top edge with a spring, the rows then fade in 20 ms apart.
  // Off = it simply appears, as before. The bar only reads the setting; the spring runs only while the menu moves.
  property bool motion: false
  property real p: 0
  property real revealMs: 0
  function rowAmt(i) { return motion ? Math.max(0, Math.min(1, (revealMs - 20 * i) / 150)) : 1 }
  visible: open || (motion && p > 0.02)
  opacity: motion ? Math.min(1, p * 4) : 1
  transform: Scale { origin.x: pm.width; origin.y: 0; xScale: pm.motion ? 0.55 + 0.45 * Math.min(Math.max(pm.p, 0.02), 1.1) : 1; yScale: pm.motion ? Math.max(0.02, pm.p) : 1 }
  onOpenChanged: {
    armed = ""
    openA.stop(); closeA.stop(); revealA.stop()
    if (!motion) { p = open ? 1 : 0; revealMs = open ? 1000 : 0; return }
    revealMs = 0
    if (open) { p = 0; openA.start() } else closeA.start()
  }
  onPChanged: if (open && motion && p >= 0.85 && !revealA.running && revealMs === 0) revealA.start()
  SpringAnimation { id: openA; target: pm; property: "p"; to: 1; spring: 1.7; damping: 0.28; mass: 1; epsilon: 0.002 }
  NumberAnimation { id: closeA; target: pm; property: "p"; to: 0; duration: 160; easing.type: Easing.InCubic }
  NumberAnimation { id: revealA; target: pm; property: "revealMs"; from: 1; to: 20 * 6 + 160; duration: 20 * 6 + 160 }
  width: 220; height: col.implicitHeight + 20
  radius: 18; color: panel
  border.width: 1; border.color: Qt.rgba(tone.r, tone.g, tone.b, 0.14)
  readonly property var actions: [
    { id: "lock",     label: "Lock",      glyph: "lock",    ask: false, cmd: ["omarchy", "system", "lock"] },
    { id: "sleep",    label: "Sleep",     glyph: "moon",    ask: false, cmd: ["systemctl", "suspend"] },
    { id: "restart",  label: "Restart",   glyph: "restart", ask: true,  cmd: ["systemctl", "reboot"] },
    { id: "shutdown", label: "Shut down", glyph: "power",   ask: true,  cmd: ["systemctl", "poweroff"] },
    { id: "logout",   label: "Log out",   glyph: "exit",    ask: true,  cmd: ["hyprctl", "dispatch", "exit"] }
  ]
  function fire(a) { runner.command = a.cmd; runner.running = true; pm.closeRequested() }
  Column {
    id: col
    x: 10; y: 10; width: parent.width - 20; spacing: 4
    Repeater {
      model: pm.actions
      delegate: Rectangle {
        id: row
        required property var modelData
        width: col.width; height: 38; radius: 11
        opacity: pm.rowAmt(index)
        required property int index
        color: pm.armed === modelData.id ? "#8a2f3a" : (ma.containsMouse ? Qt.rgba(1, 1, 1, 0.10) : "transparent")
        Glyph { x: 12; anchors.verticalCenter: parent.verticalCenter; px: 18; name: row.modelData.glyph; tint: pm.tone }
        Text { x: 40; anchors.verticalCenter: parent.verticalCenter; color: pm.tone; font.pixelSize: 14; font.weight: Font.Medium
          text: pm.armed === row.modelData.id ? "Click again: " + row.modelData.label.toLowerCase() : row.modelData.label }
        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
          onClicked: { if (!row.modelData.ask || pm.armed === row.modelData.id) pm.fire(row.modelData); else pm.armed = row.modelData.id } }
      }
    }
  }
  Process { id: runner }
}
