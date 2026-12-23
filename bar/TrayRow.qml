// The system tray (StatusNotifier items). Left click = the app's own action, right click = its menu (drawn by the app's menu service).
import QtQuick
import Quickshell
import Quickshell.Services.SystemTray

Row {
  id: tray
  required property var win          // the bar window the menus belong to
  property int px: 18
  spacing: 10
  readonly property var shown: {
    var a = [], v = SystemTray.items.values
    for (var i = 0; i < v.length && a.length < 12; i++) if (v[i].status !== Status.Passive) a.push(v[i])
    return a
  }
  Repeater {
    model: tray.shown
    delegate: Item {
      id: it
      required property var modelData
      width: tray.px; height: tray.px
      anchors.verticalCenter: parent ? parent.verticalCenter : undefined
      Image {
        anchors.fill: parent
        source: it.modelData.icon
        sourceSize: Qt.size(tray.px * 2, tray.px * 2)
        smooth: true; asynchronous: true; cache: true
      }
      MouseArea {
        anchors.fill: parent; anchors.margins: -3
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        onClicked: function(ev) {
          var p = it.mapToItem(null, ev.x, it.height)
          if (ev.button === Qt.RightButton || it.modelData.onlyMenu) { if (it.modelData.hasMenu) it.modelData.display(tray.win, p.x, p.y) }
          else if (ev.button === Qt.MiddleButton) it.modelData.secondaryActivate()
          else it.modelData.activate()
        }
      }
    }
  }
}
