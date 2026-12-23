// LOOK C: Glass strip with a widget lane. One slim, see-through strip flush with the top edge of the screen, full width, 30 px tall in all: workspace chips on
// the left, the LANE in the middle (the title of the window you are in, or your scores and prices when the scroller is on), then tray, status, the clock and power.
// The lane only moves when its text is longer than the space, and then only ONCE per change, so an idle bar costs nothing.
import QtQuick
import Quickshell
import Quickshell.Hyprland

Item {
  id: c
  required property var bm
  required property var screenObj
  required property var host
  property bool compact: false
  readonly property int zone: 30
  readonly property Item m1: strip
  readonly property Item m2: strip
  readonly property Item m3: strip
  readonly property Item m4: strip
  readonly property color ink: "#ffffff"              // white text with a soft shadow: the strip is see-through, so the text has to read on any wallpaper
  readonly property color shade: Qt.rgba(0, 0, 0, 0.55)
  readonly property color acc: "#2f6bff"
  readonly property color popupPanel: Qt.rgba(0.07, 0.08, 0.14, 0.88)
  readonly property color popupTone: ink
  readonly property int up: 12          // the top 12 px of the strip is above the screen edge: flush with the top, only the bottom corners are rounded

  Rectangle {
    id: strip
    x: 0; y: -c.up; width: parent.width; height: c.zone + c.up; radius: 12
    // glass: almost clear, a faint white tint that is a little brighter at the top, a thin bright rim. The wallpaper and windows show through.
    gradient: Gradient {
      GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.20) }
      GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.07) }
    }
    border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.42)

    Item {   // the visible 30 px: everything sits in here, centred
      id: face
      y: c.up; width: parent.width; height: c.zone
      Row {
        id: lrow
        x: 12; anchors.verticalCenter: parent.verticalCenter; spacing: 10
        Glyph { name: "grid"; tint: c.ink; px: 15; anchors.verticalCenter: parent.verticalCenter
          MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: c.bm.openMenu() } }
        Ws { id: ws; screenObj: c.screenObj; style: "chip"; cs: 19; shade: c.shade; tone: c.ink; ink: c.ink; acc: c.acc; fs: 13; anchors.verticalCenter: parent.verticalCenter }
        BarApps { bm: c.bm; px: 16; visible: !c.compact && c.bm.apps.length > 0; tone: c.ink; acc: c.acc; anchors.verticalCenter: parent.verticalCenter }
        BarTools { bm: c.bm; px: 15; fs: 12; visible: !c.compact && c.bm.tools.length > 0; tone: c.ink; acc: c.acc; shade: c.shade; anchors.verticalCenter: parent.verticalCenter }
      }

      Row {   // right side
        id: rside
        anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; spacing: 12
        Text { textFormat: Text.PlainText; visible: !c.compact && c.bm.weatherText !== ""; text: c.bm.weatherText; color: c.ink; style: Text.Raised; styleColor: c.shade; font.pixelSize: 12; font.weight: Font.Medium; anchors.verticalCenter: parent.verticalCenter }
        TrayRow { px: 15; visible: !c.compact; win: c.host; anchors.verticalCenter: parent.verticalCenter }
        Status { bm: c.bm; tone: c.ink; acc: c.acc; px: 15; shade: c.shade; anchors.verticalCenter: parent.verticalCenter; visible: !c.compact }
        Text { textFormat: Text.PlainText; text: c.bm.timeText; color: c.ink; style: Text.Raised; styleColor: c.shade; font.pixelSize: 12; font.weight: Font.Bold; anchors.verticalCenter: parent.verticalCenter }
        Glyph { name: "power"; tint: c.ink; px: 15; anchors.verticalCenter: parent.verticalCenter
          MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: c.host.togglePower() } }
      }

      Item {   // the lane
        id: lane
        visible: !c.compact
        x: lrow.x + lrow.width + 24
        width: Math.max(0, rside.x - x - 24)
        height: parent.height
        clip: true
        readonly property string title: Hyprland.activeToplevel && Hyprland.activeToplevel.title ? Hyprland.activeToplevel.title : ""
        readonly property bool ticking: c.bm.laneItems.length > 0
        readonly property real over: ticking ? 0 : Math.max(0, laneT.implicitWidth - width)
        onTitleChanged: { scroller.stop(); laneT.x = 0; if (over > 0) scroller.restart() }
        onWidthChanged: { scroller.stop(); laneT.x = 0; if (over > 0) scroller.restart() }
        TickerLane { bm: c.bm; tone: c.ink; shade: c.shade; fs: 12; width: parent.width; anchors.verticalCenter: parent.verticalCenter; height: 20; visible: lane.ticking }
        Text { textFormat: Text.PlainText; id: laneT; visible: !lane.ticking; anchors.verticalCenter: parent.verticalCenter; text: lane.title; color: Qt.rgba(c.ink.r, c.ink.g, c.ink.b, 0.85); style: Text.Raised; styleColor: c.shade; font.pixelSize: 12; font.weight: Font.Medium; elide: Text.ElideNone }
        SequentialAnimation {
          id: scroller
          running: false
          PauseAnimation { duration: 1800 }
          NumberAnimation { target: laneT; property: "x"; to: -lane.over; duration: Math.max(900, lane.over * 28); easing.type: Easing.InOutSine }
        }
      }
    }
  }
}
