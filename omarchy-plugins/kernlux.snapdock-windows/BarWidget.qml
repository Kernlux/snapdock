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

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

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
      tooltipText: strings.t("min")
      onPressed: function(b) { if (b === Qt.RightButton) root.winKey("unminimize"); else root.winKey("min") }
    }
    WidgetButton {
      bar: root.bar
      text: "\u{F05AF}"
      tooltipText: strings.t("max")
      onPressed: function(b) { root.winKey("togglemax") }
    }
    WidgetButton {
      id: snapButton
      bar: root.bar
      text: "\u{F0570}"
      active: root.popupOpen
      tooltipText: strings.t("snap")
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
            text: strings.t(modelData)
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
