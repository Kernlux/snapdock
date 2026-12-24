import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui

// A small SnapDock clock face for the Omarchy bar, in the style chosen in SnapDock Settings > Clock (analog, digital, flip, ...). It shows only the face;
// Omarchy's own clock stays next to it. One click opens the SnapDock clock card (a fixed local call to the running dock). No timer of its own: the face
// re-binds once a minute from SystemClock. The style name comes from settings.json as DATA and is checked against the fixed list.
BarWidget {
  id: root
  moduleName: "kernlux.snapdock-face"
  implicitWidth: face.width
  implicitHeight: root.vertical ? face.height : root.barSize    // the bar aligns a widget to its top: be as tall as the bar and centre the face inside

  readonly property var styles: ["analog", "digital", "flip", "minimal", "neon", "crystal", "classic", "aqua", "ring"]
  property string faceStyle: "analog"
  property bool h24: false
  property bool on: true

  function readSettings(text) {
    var d = null
    try { d = JSON.parse(text) } catch (e) { return }
    if (!d || typeof d !== "object") return
    var s = String(d["clock.style"] || "analog")
    faceStyle = styles.indexOf(s) >= 0 ? s : "analog"
    h24 = d.clock24h === true
    on = d.barClockFace !== false
  }

  FileView {
    path: Quickshell.env("HOME") + "/.config/snapdock/settings.json"
    watchChanges: true
    onFileChanged: reload()
    onLoaded: root.readSettings(text())
  }
  SystemClock { id: clk; precision: SystemClock.Minutes }

  ClockFace {
    id: face
    visible: root.on
    size: Math.max(16, root.barSize - 6)
    style: root.faceStyle
    h24: root.h24
    now: clk.date
    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
  }
  MouseArea {
    anchors.fill: face; visible: root.on
    cursorShape: Qt.PointingHandCursor
    onClicked: Quickshell.execDetached(["quickshell", "ipc", "-p", "/usr/share/snapdock/shell", "call", "snapdock", "card", "clock"])
  }
}
