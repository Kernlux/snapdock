// "Identify screens": a big number and the screen's name on every screen for a couple of seconds (opened from Settings > Displays).
// Draws nothing and takes no input at any other time. Mouse and keyboard pass straight through it.
import QtQuick
import Quickshell
import Quickshell.Wayland

Scope {
  id: idf
  required property var root
  Variants {
    model: idf.root.identifyOn ? Quickshell.screens : []
    PanelWindow {
      required property var modelData
      readonly property int num: { var sc = Quickshell.screens; for (var i = 0; i < sc.length; i++) if (sc[i] === modelData) return i + 1; return 0 }
      screen: modelData
      visible: true
      implicitWidth: 300; implicitHeight: 220
      exclusionMode: ExclusionMode.Ignore
      color: "transparent"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
      WlrLayershell.namespace: "snapdock-identify"
      mask: Region { }
      Rectangle { anchors.fill: parent; radius: 28; color: "#ee10131c"; border.color: "#cc4CC2FF"; border.width: 3
        Text { anchors.centerIn: parent; anchors.verticalCenterOffset: -14; text: String(num); color: "#ffffff"; font.pixelSize: 110; font.bold: true }
        Text { textFormat: Text.PlainText; anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 14 } text: modelData.name; color: "#b0ffffff"; font.pixelSize: 16 } }
    }
  }
}
