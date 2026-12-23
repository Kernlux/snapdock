// LOOK B: Edge-less. No panel: a soft dark fade at the top edge, workspace numbers on the left, tray / status / power on the right, and a black
// island in the middle that holds the time and GROWS (date, volume) when you hover or click it. The island grows inside this bar's own fixed-size
// layer: it never resizes a window and never moves anything you are working in. Nothing animates unless the island is actually opening or closing.
import QtQuick
import Quickshell

Item {
  id: b
  required property var bm
  required property var screenObj
  required property var host
  property bool compact: false
  readonly property int zone: 30
  readonly property int up: 12
  readonly property Item m1: island
  readonly property Item m2: leftHit
  readonly property Item m3: rightHit
  readonly property Item m4: laneHit
  readonly property color tone: "#f4f1ff"
  readonly property color acc: "#ff7a59"
  readonly property color popupPanel: Qt.rgba(0.02, 0.02, 0.04, 0.97)
  readonly property color popupTone: tone

  property bool pinned: false
  property bool hovered: false
  readonly property bool grown: !compact && (pinned || hovered)
  Timer { id: openT; interval: 200; onTriggered: b.hovered = true }
  Timer { id: closeT; interval: 380; onTriggered: b.hovered = false }

  Rectangle {   // the fade (look only, takes no clicks, not in the input mask)
    x: 0; y: 0; width: parent.width; height: 44
    gradient: Gradient { GradientStop { position: 0; color: Qt.rgba(0.02, 0.02, 0.06, 0.66) } GradientStop { position: 1; color: Qt.rgba(0.02, 0.02, 0.06, 0) } }
  }
  Item {
    id: leftHit
    x: 12; y: 0; height: b.zone; width: lrow.implicitWidth + 8
    Row {
      id: lrow
      anchors.verticalCenter: parent.verticalCenter; x: 4; spacing: 14
      Glyph { name: "grid"; tint: b.tone; px: 15; anchors.verticalCenter: parent.verticalCenter
        MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: b.bm.openMenu() } }
      Ws { id: ws; screenObj: b.screenObj; style: "num"; tone: b.tone; acc: b.acc; fs: 11; anchors.verticalCenter: parent.verticalCenter }
      BarApps { bm: b.bm; px: 16; visible: !b.compact && b.bm.apps.length > 0; tone: b.tone; acc: b.acc; anchors.verticalCenter: parent.verticalCenter }
      BarTools { bm: b.bm; px: 15; fs: 12; visible: !b.compact && b.bm.tools.length > 0; tone: b.tone; acc: b.acc; anchors.verticalCenter: parent.verticalCenter }
    }
  }
  Item {   // the scroller: plain text on the fade, between the left part and the island
    id: laneHit
    x: leftHit.x + leftHit.width + 20; y: 0; height: b.zone
    width: Math.max(0, island.x - 20 - x)
    visible: !b.compact && b.bm.laneItems.length > 0 && width > 160 && !b.grown
    TickerLane { bm: b.bm; tone: b.tone; fs: 12; width: parent.width; anchors.verticalCenter: parent.verticalCenter; height: 20; visible: parent.visible }
  }
  Item {
    id: rightHit
    anchors.right: parent.right; anchors.rightMargin: 12; y: 0; height: b.zone
    width: rrow.implicitWidth + 8
    Row {
      id: rrow
      anchors.verticalCenter: parent.verticalCenter; x: 4; spacing: 12
      Text { textFormat: Text.PlainText; visible: !b.compact && b.bm.weatherText !== ""; text: b.bm.weatherText; color: b.tone; font.pixelSize: 12; font.weight: Font.Medium; anchors.verticalCenter: parent.verticalCenter }
      TrayRow { px: 15; visible: !b.compact; win: b.host; anchors.verticalCenter: parent.verticalCenter }
      Status { bm: b.bm; tone: b.tone; acc: b.acc; px: 15; anchors.verticalCenter: parent.verticalCenter }
      Glyph { name: "power"; tint: b.tone; px: 15; anchors.verticalCenter: parent.verticalCenter
        MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: b.host.togglePower() } }
    }
  }

  Rectangle {
    id: island
    anchors.horizontalCenter: parent.horizontalCenter
    y: -b.up   // flush with the top edge: the top 12 px are above the screen, so only the bottom corners show
    width: b.grown ? 460 : Math.max(84, smallT.implicitWidth + 28)
    height: (b.grown ? 168 : 24) + b.up
    radius: b.grown ? 28 : 12
    color: "#000000"
    clip: true
    Behavior on width { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
    Behavior on height { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
    Behavior on radius { NumberAnimation { duration: 200 } }
    Text { textFormat: Text.PlainText; id: smallT; visible: !b.grown; x: (parent.width - width) / 2; y: b.up + (24 - height) / 2; text: b.bm.timeText; color: b.tone; font.pixelSize: 12; font.weight: Font.DemiBold }
    Column {
      visible: b.grown
      x: 28; y: b.up + 18; width: parent.width - 56; spacing: 10
      Text { textFormat: Text.PlainText; text: b.bm.timeShort; color: b.tone; font.pixelSize: 44; font.weight: Font.Light }
      Text { textFormat: Text.PlainText; text: ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"][b.bm.now.getDay()] + ", " + b.bm.now.getDate() + " " +
                   ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"][b.bm.now.getMonth()]
        color: Qt.rgba(b.tone.r, b.tone.g, b.tone.b, 0.65); font.pixelSize: 14 }
      Row {   // volume: click or drag the bar
        spacing: 12; visible: b.bm.hasAudio
        Glyph { px: 20; name: b.bm.muted ? "volmute" : "vol"; tint: b.tone; anchors.verticalCenter: parent.verticalCenter
          MouseArea { anchors.fill: parent; anchors.margins: -5; cursorShape: Qt.PointingHandCursor; onClicked: b.bm.toggleMute() } }
        Item {
          width: 320; height: 24; anchors.verticalCenter: parent.verticalCenter
          Rectangle { id: trk; anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 6; radius: 3; color: Qt.rgba(1, 1, 1, 0.16)
            Rectangle { width: parent.width * Math.min(1, b.bm.volume); height: parent.height; radius: 3; color: b.bm.muted ? Qt.rgba(1, 1, 1, 0.35) : b.acc } }
          MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
            function setV(mx) { if (b.bm.hasAudio) b.bm.sink.audio.volume = Math.max(0, Math.min(1, mx / width)) }
            onPressed: function(e) { setV(e.x) }
            onPositionChanged: function(e) { if (pressed) setV(e.x) }
            onWheel: function(w) { b.bm.bumpVolume(w.angleDelta.y > 0 ? 0.05 : -0.05) } }
        }
      }
    }
    MouseArea {   // hover grows it (after a short delay, so crossing the top edge never flickers it); a click keeps it open
      anchors.fill: parent; hoverEnabled: true; z: -1
      onEntered: { closeT.stop(); if (!b.hovered) openT.restart() }
      onExited: { openT.stop(); closeT.restart() }
      onClicked: b.pinned = !b.pinned
    }
  }
}
