// Text button.
import QtQuick
Rectangle {
  id: b
  property string label: ""
  property bool accent: false
  signal clicked()
  height: 28; width: t.implicitWidth + 20; radius: 8
  color: ma.containsMouse ? "#2a3346" : (accent ? "#2F6BFF" : "#1c1f2b")
  border.color: "#33ffffff"; border.width: 1
  Text { id: t; anchors.centerIn: parent; text: b.label; color: "#ffffff"; font.pixelSize: 12 }
  MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; onClicked: b.clicked() }
}
