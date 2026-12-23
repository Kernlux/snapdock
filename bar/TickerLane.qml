// The scroller: today's scores, prices and flights as one line of text. It moves ONLY when the line is longer than the room it has (and the bar is on
// screen); when it fits, it just sits there. Nothing here is clickable and nothing is ever run from what it shows.
import QtQuick

Item {
  id: ln
  required property var bm
  property color tone: "#ffffff"
  property int fs: 14
  property color shade: "transparent"
  property bool up: false
  clip: true
  readonly property var items: bm.laneItems
  readonly property bool scrolls: r1.width > ln.width
  readonly property real gap: 40
  implicitHeight: fs + 8

  Component {
    id: cell
    Row {
      required property var modelData
      spacing: 5
      Text { textFormat: Text.PlainText; text: modelData.text; color: ln.tone; style: Text.Raised; styleColor: ln.shade; font.pixelSize: ln.fs; font.weight: Font.Medium; anchors.verticalCenter: parent.verticalCenter }
      Text { visible: modelData.chg !== null && modelData.chg !== undefined; anchors.verticalCenter: parent.verticalCenter
        text: modelData.chg === null || modelData.chg === undefined ? "" : (modelData.chg >= 0 ? "\u25B2" : "\u25BC") + Math.abs(modelData.chg).toFixed(1) + "%"
        color: modelData.chg >= 0 ? "#2fbf71" : "#ef5b5b"; font.pixelSize: ln.fs - 2; font.weight: Font.DemiBold }
    }
  }
  Item {
    id: belt
    height: parent.height
    width: r1.width * 2 + ln.gap
    // (no layer: a 15,000 px wide picture is bigger than a graphics card likes)
    Row { id: r1; spacing: ln.gap; anchors.verticalCenter: parent.verticalCenter; Repeater { model: ln.items; delegate: cell } }
    Row { id: r2; x: r1.width + ln.gap; spacing: ln.gap; anchors.verticalCenter: parent.verticalCenter; visible: ln.scrolls; Repeater { model: ln.scrolls ? ln.items : []; delegate: cell } }
    // 20 steps a second, 2.5 px each (50 px/s): easy to read, and the bar's window is redrawn only 20 times a second while it moves (a smooth 60+ cost 6 % of a core)
    Timer { interval: 50; repeat: true; running: ln.scrolls && ln.bm.barVisible && ln.visible
      onTriggered: { belt.x -= 2.5; if (belt.x <= -(r1.width + ln.gap)) belt.x += (r1.width + ln.gap) } }
  }
  onScrollsChanged: if (!scrolls) belt.x = 0
}
