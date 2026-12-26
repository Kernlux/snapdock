import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// SnapDock window controls as an Omarchy bar widget. Everything it runs is a FIXED command (no text from anywhere else is ever put in
// a command line): `quickshell ipc ... call snapdock winKey <one of a fixed list>`. The window engine (snap zones, reserved space, minimize)
// is SnapDock's; this widget is only the buttons.
BarWidget {
  id: root
  moduleName: "kernlux.snapdock-windows"
  implicitWidth: row.implicitWidth
  implicitHeight: row.implicitHeight

  // Translated tooltips. Older Omarchy shells have no `Translations` type: it lives in its own file and is loaded here, so on those
  // shells the widget still comes up (English) instead of failing as a whole.
  Loader { id: strings; source: "Strings.qml"; asynchronous: false }
  readonly property var english: ({"min": "Minimize", "max": "Maximize / restore", "snap": "Snap layouts", "unmin": "Bring back the last minimized window", "left": "Left half", "right": "Right half", "top": "Top half", "bottom": "Bottom half", "tl": "Top left", "tr": "Top right", "bl": "Bottom left", "br": "Bottom right", "third1": "Left third", "third2": "Middle third", "third3": "Right third", "twothirdsA": "Left two thirds", "twothirdsB": "Right two thirds", "nosnap": "SnapDock is not running"})
  function tr(key) {
    var fb = english[key] !== undefined ? english[key] : String(key)
    return strings.item ? strings.item.t(key, fb) : fb
  }

  property bool popupOpen: false
  function close() { popupOpen = false }

  readonly property var actions: ["min", "togglemax", "unminimize", "left", "right", "top", "bottom", "tl", "tr", "bl", "br", "third1", "third2", "third3", "twothirdsA", "twothirdsB"]
  function winKey(action) {
    if (actions.indexOf(action) < 0) return
    root.bar.run("quickshell ipc -p /usr/share/snapdock/shell call snapdock winKey " + action)
  }

  Row {
    id: row
    spacing: 0
    WidgetButton {
      bar: root.bar
      text: "\u{F06F2}"
      tooltipText: root.tr("min")
      onPressed: function(b) { if (b === Qt.RightButton) root.winKey("unminimize"); else root.winKey("min") }
    }
    WidgetButton {
      bar: root.bar
      text: "\u{F05AF}"
      tooltipText: root.tr("max")
      onPressed: function(b) { root.winKey("togglemax") }
    }
    WidgetButton {
      id: snapButton
      bar: root.bar
      text: "\u{F0570}"
      active: root.popupOpen
      tooltipText: root.tr("snap")
      onPressed: function(b) { root.popupOpen = !root.popupOpen }
    }
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(220))
    contentHeight: popup.fittedContentHeight(grid.implicitHeight)

    Grid {
      id: grid
      width: parent.width
      columns: 2
      spacing: Style.space(4)
      Repeater {
        model: ["left", "right", "top", "bottom", "tl", "tr", "bl", "br", "third1", "third2", "third3", "unminimize", "twothirdsA", "twothirdsB"]
        delegate: Rectangle {
          required property string modelData
          width: (grid.width - grid.spacing) / 2
          height: Style.space(30)
          radius: Style.space(6)
          color: hit.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.05)
          Text {
            anchors.fill: parent
            anchors.margins: Style.space(6)
            textFormat: Text.PlainText
            text: root.tr(modelData)
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.body
            elide: Text.ElideRight
            verticalAlignment: Text.AlignVCenter
          }
          MouseArea {
            id: hit
            anchors.fill: parent
            hoverEnabled: true
            onClicked: { root.winKey(modelData); root.close() }
          }
        }
      }
    }
  }
}
