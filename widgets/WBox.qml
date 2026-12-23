// One desktop widget: a see-through box you can drag anywhere. It sits BEHIND your windows (the little arrow brings it forward).
// Hover it for the buttons: pick what it shows, smaller, bigger, layer, close.
// It lives inside a layer window (WLayer) that covers the screen but takes the mouse only where a box is, so the box
// moves inside a window that never moves: no jumping, and only ONE screen-sized surface per layer instead of one per widget.
import QtQuick

Item {
  id: w
  required property string kind
  required property var wm
  required property bool layerFront      // true = this is the in-front layer, false = the behind-windows layer
  property int order: 0

  readonly property var widths: [260, 360, 480, 640]
  readonly property var fonts: [12, 14, 16, 18]
  readonly property var titles: ({ crypto: "CRYPTO", stocks: "STOCKS", flights: "FLIGHTS", sports: "SPORTS", weather: "WEATHER", fuel: "AI FUEL", clock: "CLOCK" })
  readonly property bool isTicker: kind === "crypto" || kind === "stocks" || kind === "flights" || kind === "sports"
  readonly property var saved: wm.posOf(kind)
  readonly property bool wantFront: saved.front === true
  readonly property bool active: wm.kinds.indexOf(kind) >= 0 && wantFront === layerFront
  property int sizeStep: (typeof saved.size === "number") ? Math.max(0, Math.min(3, saved.size)) : 1
  readonly property int bw: widths[sizeStep]
  readonly property int fs: fonts[sizeStep]
  readonly property int bh: isTicker ? fs + 46 : (kind === "clock" ? fs * 3 + 36 : kind === "weather" ? fs * 3 + 24 : fs * 3 + 22)

  // an inactive slot has no size, so it takes no part in the mouse area
  width: active ? bw : 0
  height: active ? bh : 0
  visible: active
  property bool placed: false
  readonly property real maxX: Math.max(0, (parent ? parent.width : 1280) - bw)
  readonly property real maxY: Math.max(0, (parent ? parent.height : 800) - bh)
  function clampX(v) { return Math.max(0, Math.min(maxX, v)) }
  function clampY(v) { return Math.max(0, Math.min(maxY, v)) }
  onActiveChanged: { placed = false; if (active) placeTimer.restart() }
  Component.onCompleted: if (active) placeTimer.restart()
  Timer { id: placeTimer; interval: 150; onTriggered: {
    w.x = w.clampX((typeof w.saved.x === "number") ? w.saved.x : w.maxX - 24)
    w.y = w.clampY((typeof w.saved.y === "number") ? w.saved.y : 44 + w.order * 92)
    w.placed = true } }
  onMaxXChanged: if (placed) x = clampX(x)
  onMaxYChanged: if (placed) y = clampY(y)

  function commit(front) { if (placed) wm.setPos(kind, x, y, sizeStep, front === undefined ? wantFront : front, "") }

  Rectangle {
    id: box
    anchors.fill: parent
    radius: 14
    gradient: Gradient {
      GradientStop { position: 0.0; color: Qt.rgba(0.07, 0.08, 0.16, 0.72) }
      GradientStop { position: 1.0; color: Qt.rgba(0.05, 0.06, 0.12, 0.58) }
    }
    border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.26)

    Text { textFormat: Text.PlainText; id: title; x: 14; y: 8; text: w.titles[w.kind]; color: Qt.rgba(1, 1, 1, 0.62); font.pixelSize: 10; font.weight: Font.Bold; font.letterSpacing: 1.4 }

    // scrolling kinds
    Lane {
      visible: w.isTicker
      x: 14; y: 26; width: parent.width - 28; height: w.fs + 10
      fs: w.fs; items: w.isTicker && w.active ? w.wm.itemsFor(w.kind) : []
    }
    Text {
      visible: w.isTicker && w.wm.itemsFor(w.kind).length === 0
      x: 14; y: 26 + 4; width: parent.width - 28; elide: Text.ElideRight
      text: w.wm.wantTicker ? "Loading\u2026" : ""
      color: Qt.rgba(1, 1, 1, 0.55); font.pixelSize: w.fs
    }
    // weather / clock / fuel
    Text { visible: w.kind === "weather"; x: 14; y: 24; width: parent.width - 28; elide: Text.ElideRight
      text: w.wm.weatherText !== "" ? w.wm.weatherText : (w.wm.weatherOk ? "Loading\u2026" : "Tap \u2699 to pick a city");
      color: "#ffffff"; font.pixelSize: w.fs + 8; font.weight: Font.DemiBold; style: Text.Raised; styleColor: Qt.rgba(0, 0, 0, 0.5) }
    Text { textFormat: Text.PlainText; visible: w.kind === "clock"; x: 14; y: 20; text: w.wm.timeText; color: "#ffffff"; font.pixelSize: w.fs + 14; font.weight: Font.DemiBold; style: Text.Raised; styleColor: Qt.rgba(0, 0, 0, 0.5) }
    Text { textFormat: Text.PlainText; visible: w.kind === "clock"; x: 14; y: 20 + w.fs + 18; text: w.wm.dateText; color: Qt.rgba(1, 1, 1, 0.7); font.pixelSize: w.fs }
    Item {
      visible: w.kind === "fuel"; x: 14; y: 22; width: parent.width - 28; height: parent.height - 30
      Text { textFormat: Text.PlainText; id: fp; text: w.wm.fuelPct >= 0 ? w.wm.fuelPct + "%" : "\u2013"; color: "#ffffff"; font.pixelSize: w.fs + 12; font.weight: Font.DemiBold; style: Text.Raised; styleColor: Qt.rgba(0, 0, 0, 0.5) }
      Rectangle { x: fp.width + 12; anchors.verticalCenter: fp.verticalCenter; width: parent.width - fp.width - 12; height: 10; radius: 5; color: Qt.rgba(1, 1, 1, 0.18)
        Rectangle { width: parent.width * Math.max(0, w.wm.fuelPct) / 100; height: parent.height; radius: 5; color: w.wm.fuelPct < 20 ? "#ef5b5b" : (w.wm.fuelPct < 50 ? "#ffd166" : "#2fbf71") } }
    }

    // drag anywhere on the box (the engine's own drag handling; the layer window itself never moves)
    MouseArea {
      id: drag
      anchors.fill: parent
      cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
      drag.target: w; drag.axis: Drag.XAndYAxis
      drag.minimumX: 0; drag.maximumX: w.maxX
      drag.minimumY: 0; drag.maximumY: w.maxY
      onReleased: w.commit()
    }

    // the little buttons, only while the pointer is over the box
    HoverHandler { id: hov }
    Row {
      id: ctl
      visible: hov.hovered
      anchors { right: parent.right; top: parent.top; rightMargin: 8; topMargin: 5 }
      spacing: 4
      Repeater {
        model: [ { g: "\u2699", t: "pick" }, { g: "\u2212", t: "smaller" }, { g: "+", t: "bigger" }, { g: w.wantFront ? "\u25B2" : "\u25BC", t: "layer" }, { g: "\u2715", t: "close" } ]
        delegate: Rectangle {
          required property var modelData
          visible: modelData.t !== "pick" || w.kind === "weather" || w.isTicker
          width: visible ? 20 : 0; height: 18; radius: 6; color: bm.containsMouse ? Qt.rgba(1, 1, 1, 0.3) : Qt.rgba(1, 1, 1, 0.14)
          Text { textFormat: Text.PlainText; anchors.centerIn: parent; text: modelData.g; color: "#ffffff"; font.pixelSize: 11; font.weight: Font.Bold }
          MouseArea { id: bm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onClicked: {
              if (modelData.t === "pick") w.wm.openCard(w.kind === "weather" ? "weather" : "pick:" + w.kind)
              else if (modelData.t === "smaller") { w.sizeStep = Math.max(0, w.sizeStep - 1); w.commit() }
              else if (modelData.t === "bigger") { w.sizeStep = Math.min(3, w.sizeStep + 1); w.commit() }
              else if (modelData.t === "layer") w.commit(!w.wantFront)
              else w.wm.close(w.kind)
            } }
        }
      }
    }
  }
}
