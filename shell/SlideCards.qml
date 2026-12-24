// A sideways slider of big square cards (a picture, a name, a small line, an "In use" mark). Used by the Themes card and the Screensavers card.
// Every item is plain data: { id, title, sub, picture (a file path or ""), c1, c2 (fallback colours), marked (bool), ticked (bool, optional) }.
// Arrows, the mouse wheel and a drag all scroll it; a tap on a card emits tapped(item); the little button under a card emits extra(item); the round tick
// (only when `tickable`) emits ticked(item). Text is always drawn as plain text. Nothing here runs anything.
import QtQuick

Item {
  id: sl
  property var model: []
  property int cardW: 210
  property string extraLabel: ""
  property bool tickable: false
  property string emptyText: ""
  signal tapped(var item)
  signal extra(var item)
  signal ticked(var item)
  readonly property int cardH: cardW + 54 + (extraLabel !== "" ? 30 : 0)
  readonly property int count: model ? model.length : 0
  implicitHeight: cardH + 8
  height: implicitHeight
  clip: true

  function turn(dir) { var step = (cardW + 12) * 2; anim.stop(); anim.from = lv.contentX; anim.to = Math.max(0, Math.min(Math.max(0, lv.contentWidth - lv.width), lv.contentX + dir * step)); anim.start() }
  function reveal(i) { if (i >= 0 && i < count) lv.positionViewAtIndex(i, ListView.Contain) }
  NumberAnimation { id: anim; target: lv; property: "contentX"; duration: 220; easing.type: Easing.OutCubic }

  ListView {
    id: lv
    anchors.fill: parent
    orientation: ListView.Horizontal
    spacing: 12
    model: sl.model
    boundsBehavior: Flickable.StopAtBounds
    clip: true
    cacheBuffer: sl.cardW * 4
    flickDeceleration: 2600
    WheelHandler { acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad; onWheel: function(e) { var d = e.angleDelta.y !== 0 ? e.angleDelta.y : e.angleDelta.x; lv.contentX = Math.max(0, Math.min(Math.max(0, lv.contentWidth - lv.width), lv.contentX - d)) } }
    delegate: Item {
      id: cd
      required property int index
      required property var modelData
      width: sl.cardW; height: sl.cardH
      readonly property bool hot: tap.containsMouse
      Rectangle {
        id: plate
        width: parent.width; height: sl.cardW + 54; radius: 14
        color: cd.hot ? "#26ffffff" : "#14ffffff"
        border.width: cd.modelData.marked ? 2 : 1; border.color: cd.modelData.marked ? "#4CC2FF" : "#22ffffff"
        Item {
          id: pic
          x: 6; y: 6; width: parent.width - 12; height: width
          Rectangle { anchors.fill: parent; radius: 4
            gradient: Gradient { orientation: Gradient.Vertical
              GradientStop { position: 0; color: cd.modelData.c1 || "#1b1e2b" }
              GradientStop { position: 1; color: cd.modelData.c2 || cd.modelData.c1 || "#262b3b" } }
            Text { anchors.centerIn: parent; visible: img.status !== Image.Ready; textFormat: Text.PlainText; text: String(cd.modelData.title || "").slice(0, 2).toUpperCase(); color: "#66ffffff"; font.pixelSize: sl.cardW / 4; font.bold: true } }
          Image { id: img; anchors.fill: parent; asynchronous: true; cache: false; smooth: true
            source: cd.modelData.picture ? "file://" + cd.modelData.picture : ""
            fillMode: Image.PreserveAspectCrop; sourceSize.width: Math.round(sl.cardW * 1.6); sourceSize.height: Math.round(sl.cardW * 1.6)
          }
          // "In use" mark
          Rectangle { visible: cd.modelData.marked === true; x: 8; y: 8; width: mk.implicitWidth + 16; height: 22; radius: 11; color: "#4CC2FF"
            Text { id: mk; anchors.centerIn: parent; textFormat: Text.PlainText; text: Tr.t("\u2713 In use"); color: "#0b0e14"; font.pixelSize: 11; font.bold: true } }
        }
        Text { x: 10; y: sl.cardW + 2 - 0; width: parent.width - 20; height: 22; textFormat: Text.PlainText; elide: Text.ElideRight; text: cd.modelData.title || ""; color: "#ffffff"; font.pixelSize: 14; font.bold: true; verticalAlignment: Text.AlignVCenter }
        Text { x: 10; y: sl.cardW + 26; width: parent.width - 20; height: 18; textFormat: Text.PlainText; elide: Text.ElideRight; text: cd.modelData.sub || ""; color: "#99ffffff"; font.pixelSize: 11; verticalAlignment: Text.AlignVCenter }
        MouseArea { id: tap; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: sl.tapped(cd.modelData) }
        // the round tick (screensavers: tick the ones that take turns)
        Rectangle { visible: sl.tickable; x: parent.width - 36; y: 12; width: 26; height: 26; radius: 13; color: cd.modelData.ticked ? "#4CC2FF" : "#99000000"; border.width: 1; border.color: "#66ffffff"
          Text { anchors.centerIn: parent; textFormat: Text.PlainText; visible: cd.modelData.ticked === true; text: "\u2713"; color: "#0b0e14"; font.pixelSize: 15; font.bold: true }
          MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: sl.ticked(cd.modelData) } }
      }
      Rectangle { visible: sl.extraLabel !== ""; y: plate.height + 4; width: parent.width; height: 26; radius: 13; color: xm.containsMouse ? "#2a3346" : "#1c1f2b"; border.color: "#33ffffff"
        Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: sl.extraLabel; color: "#ffffff"; font.pixelSize: 12 }
        MouseArea { id: xm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: sl.extra(cd.modelData) } }
    }
  }
  Text { visible: sl.count === 0; anchors.centerIn: parent; textFormat: Text.PlainText; text: sl.emptyText; color: "#88ffffff"; font.pixelSize: 13 }
  // arrows
  Rectangle { visible: lv.contentX > 4; anchors { left: parent.left; leftMargin: 4; verticalCenter: parent.verticalCenter; verticalCenterOffset: -20 } width: 38; height: 38; radius: 19; color: "#cc12151f"; border.color: "#55ffffff"
    Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: "\u2039"; color: "#fff"; font.pixelSize: 26; anchors.verticalCenterOffset: -2 }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: sl.turn(-1) } }
  Rectangle { visible: lv.contentX < lv.contentWidth - lv.width - 4; anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter; verticalCenterOffset: -20 } width: 38; height: 38; radius: 19; color: "#cc12151f"; border.color: "#55ffffff"
    Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: "\u203a"; color: "#fff"; font.pixelSize: 26; anchors.verticalCenterOffset: -2 }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: sl.turn(1) } }
}
