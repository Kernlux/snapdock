// Dock tools you chose to keep in the bar (Settings > Top bar > Dock tools in the bar): the AI fuel gauge, calendar, calculator, notes, radio, ...
// A click opens the SAME card the dock opens (a local call to the dock, nothing else). The AI fuel gauge also shows its live percentage.
import QtQuick

Row {
  id: bt
  required property var bm
  property int px: 18
  property color tone: "#ffffff"
  property color acc: "#8ba7ff"
  property color shade: "transparent"
  property int fs: 12
  spacing: 12
  visible: bm.tools.length > 0
  Repeater {
    model: bt.bm.tools
    delegate: Item {
      id: ti
      required property string modelData
      readonly property bool isFuel: modelData === "fuel"
      width: chip.implicitWidth; height: bt.px + 4
      anchors.verticalCenter: parent ? parent.verticalCenter : undefined
      Row {
        id: chip
        spacing: 5
        anchors.verticalCenter: parent.verticalCenter
        Glyph { name: ti.modelData === "saver" ? "moon" : ti.modelData === "launchpad" ? "search" : ti.modelData === "lanmouse" ? "mouse" : ti.modelData
          tint: ti.isFuel && bt.bm.fuelPct >= 0 && bt.bm.fuelPct < 15 ? "#ef5b5b" : bt.tone; px: bt.px; anchors.verticalCenter: parent.verticalCenter }
        Text { textFormat: Text.PlainText; visible: ti.isFuel && bt.bm.fuelPct >= 0; text: bt.bm.fuelPct + "%"; color: bt.tone; style: Text.Raised; styleColor: bt.shade
          font.pixelSize: bt.fs; font.weight: Font.DemiBold; anchors.verticalCenter: parent.verticalCenter }
      }
      MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: bt.bm.openCard(ti.modelData) }
    }
  }
}
