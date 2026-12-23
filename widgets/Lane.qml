// A scrolling line of text (scores, prices, flights), like a stock ticker. It moves only while the line is longer than the room it has and the widget
// is on screen; when it fits it sits still. Nothing here is clickable and nothing shown is ever run.
import QtQuick

Item {
  id: ln
  property var items: []
  property color tone: "#ffffff"
  property int fs: 14
  property bool active: true
  clip: true
  readonly property bool scrolls: r1.width > ln.width
  readonly property real gap: 36
  implicitHeight: fs + 10

  Component {
    id: cell
    Row {
      required property var modelData
      spacing: 5
      Text { textFormat: Text.PlainText; text: modelData.text; color: modelData.fav === true ? "#ffd166" : (modelData.kind === "hint" ? Qt.rgba(1, 1, 1, 0.7) : ln.tone)
        style: Text.Raised; styleColor: Qt.rgba(0, 0, 0, 0.6); font.pixelSize: ln.fs; font.weight: modelData.state === "in_progress" ? Font.Bold : Font.Medium; anchors.verticalCenter: parent.verticalCenter }
      Text { visible: modelData.chg !== null && modelData.chg !== undefined; anchors.verticalCenter: parent.verticalCenter
        text: modelData.chg === null || modelData.chg === undefined ? "" : (modelData.chg >= 0 ? "\u25B2" : "\u25BC") + Math.abs(modelData.chg).toFixed(1) + "%"
        color: modelData.chg >= 0 ? "#2fbf71" : "#ef5b5b"; font.pixelSize: ln.fs - 2; font.weight: Font.DemiBold }
    }
  }
  Item {
    id: belt
    height: parent.height
    width: r1.width * 2 + ln.gap
    Row { id: r1; spacing: ln.gap; anchors.verticalCenter: parent.verticalCenter; Repeater { model: ln.items; delegate: cell } }
    Row { id: r2; x: r1.width + ln.gap; spacing: ln.gap; anchors.verticalCenter: parent.verticalCenter; visible: ln.scrolls; Repeater { model: ln.scrolls ? ln.items : []; delegate: cell } }
    // 20 steps a second, 2.5 px each (50 px/s)
    Timer { interval: 50; repeat: true; running: ln.scrolls && ln.active && ln.visible
      onTriggered: { belt.x -= 2.5; if (belt.x <= -(r1.width + ln.gap)) belt.x += (r1.width + ln.gap) } }
  }
  onScrollsChanged: if (!scrolls) belt.x = 0
  onItemsChanged: if (!scrolls) belt.x = 0
}
