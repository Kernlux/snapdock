// Small glyph button used in the dock window menu and overlays.
import QtQuick

Item {
  id: btn
  property string sym: ""
  property string tip: ""
  signal clicked()
  property bool hover: false
  width: 30; height: 30
  Rectangle {
    anchors.fill: parent; radius: 7
    color: Where.glassMenus ? (btn.hover ? "#38ffffff" : "#12ffffff") : (btn.hover ? "#2a3346" : "#1c1f2b")
    border.color: Where.glassMenus ? "#2effffff" : "#33ffffff"; border.width: 1
  }
  Text { anchors.centerIn: parent; text: btn.sym; color: "#ffffff"; font.pixelSize: 13 }
  MouseArea {
    anchors.fill: parent; hoverEnabled: true
    onEntered: btn.hover = true
    onExited: btn.hover = false
    onClicked: btn.clicked()
  }
}
