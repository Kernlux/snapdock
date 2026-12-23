// LOOK A: Islands. Three dark glass islands (workspaces | scroller + clock | tray, status, power) hanging from the very top edge of the screen: flush against it
// (no gap), only the bottom corners rounded, 30 px tall in all. Windows start right under them. Blue accent.
import QtQuick
import Quickshell

Item {
  id: a
  required property var bm
  required property var screenObj
  required property var host
  property bool compact: false
  readonly property int zone: 30
  readonly property Item m1: isl1
  readonly property Item m2: isl2
  readonly property Item m3: isl3
  readonly property Item m4: laneIsl
  readonly property color tone: "#eef0ff"
  readonly property color acc: "#8ba7ff"
  readonly property color glass: Qt.rgba(0.07, 0.065, 0.17, 0.86)
  readonly property color edge: Qt.rgba(1, 1, 1, 0.13)
  readonly property color popupPanel: Qt.rgba(0.07, 0.065, 0.17, 0.96)
  readonly property color popupTone: tone
  readonly property int up: 14          // the top 14 px of every island is above the screen edge: that is what makes it flush with the top

  Rectangle {
    id: isl1
    x: 8; y: -a.up; height: a.zone + a.up; radius: 12; color: a.glass; border.width: 1; border.color: a.edge
    width: lrow.implicitWidth + 26
    Row {
      id: lrow
      x: 13; y: a.up + (a.zone - height) / 2; spacing: 11
      Glyph { name: "grid"; tint: a.tone; px: 15; anchors.verticalCenter: parent.verticalCenter
        MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: a.bm.openMenu() } }
      Ws { id: ws; screenObj: a.screenObj; style: "dots"; tone: a.tone; acc: a.acc; anchors.verticalCenter: parent.verticalCenter }
      BarApps { bm: a.bm; px: 16; visible: !a.compact && a.bm.apps.length > 0; tone: a.tone; acc: a.acc; anchors.verticalCenter: parent.verticalCenter }
      BarTools { bm: a.bm; px: 15; fs: 12; visible: !a.compact && a.bm.tools.length > 0; tone: a.tone; acc: a.acc; anchors.verticalCenter: parent.verticalCenter }
    }
  }
  Rectangle {
    id: isl2
    anchors.horizontalCenter: parent.horizontalCenter
    y: -a.up; height: a.zone + a.up; radius: 12; color: a.glass; border.width: 1; border.color: a.edge
    width: clockT.implicitWidth + 30
    Text { textFormat: Text.PlainText; id: clockT; x: 15; y: a.up + (a.zone - height) / 2; text: a.compact ? a.bm.timeShort : a.bm.dateText + "   " + a.bm.timeText
      color: a.tone; font.pixelSize: 12; font.weight: Font.DemiBold }
  }
  Rectangle {   // the scroller, in its own island between the workspaces and the clock; only there when there is something to show and room for it
    id: laneIsl
    x: isl1.x + isl1.width + 8
    y: -a.up; height: a.zone + a.up; radius: 12; color: a.glass; border.width: 1; border.color: a.edge
    width: Math.max(0, isl2.x - 8 - x)
    visible: !a.compact && a.bm.laneItems.length > 0 && width > 160
    clip: true
    TickerLane { bm: a.bm; tone: a.tone; fs: 12; x: 14; y: a.up + (a.zone - height) / 2; width: parent.width - 28; height: 20; visible: parent.visible }
  }
  Rectangle {
    id: isl3
    anchors.right: parent.right; anchors.rightMargin: 8
    y: -a.up; height: a.zone + a.up; radius: 12; color: a.glass; border.width: 1; border.color: a.edge
    width: right.implicitWidth + 28
    Row {
      id: right
      x: 14; y: a.up + (a.zone - height) / 2; spacing: 12
      Text { textFormat: Text.PlainText; visible: !a.compact && a.bm.weatherText !== ""; text: a.bm.weatherText; color: a.tone; font.pixelSize: 12; font.weight: Font.Medium; anchors.verticalCenter: parent.verticalCenter }
      TrayRow { id: tr; px: 15; visible: !a.compact; win: a.host; anchors.verticalCenter: parent.verticalCenter }
      Status { bm: a.bm; tone: a.tone; acc: a.acc; px: 15; anchors.verticalCenter: parent.verticalCenter }
      Glyph { name: "power"; tint: a.tone; px: 15; anchors.verticalCenter: parent.verticalCenter
        MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: a.host.togglePower() } }
    }
  }
}
