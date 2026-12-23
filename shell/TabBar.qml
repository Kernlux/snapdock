import QtQuick
Row {
  id: tb
  property var tabs: []
  property int index: 0
  spacing: 6
  Repeater {
    model: tb.tabs
    delegate: Rectangle {
      required property string modelData
      required property int index
      height: 26; width: lbl.implicitWidth + 18; radius: 13
      color: index === tb.index ? "#2F6BFF" : "#1c1f2b"; border.color: "#33ffffff"; border.width: 1
      Text { id: lbl; anchors.centerIn: parent; text: modelData; color: "#ffffff"; font.pixelSize: 12 }
      MouseArea { anchors.fill: parent; onClicked: tb.index = index }
    }
  }
}
