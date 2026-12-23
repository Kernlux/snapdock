// Workspaces of ONE screen. style: "dots" (A) | "num" (B) | "chip" (C). A click switches workspace through the compositor's runtime dispatch.
import QtQuick
import Quickshell
import Quickshell.Hyprland

Row {
  id: ws
  required property var screenObj
  property string style: "dots"
  property color tone: "#ffffff"
  property color acc: "#8ba7ff"
  property color ink: "#14122a"       // text on an active chip
  property int fs: 15
  property int cs: 28                  // size of a chip (look C uses a small one)
  property color shade: "transparent"  // soft shadow behind the text (look C is see-through, so text needs it)
  spacing: style === "num" ? 18 : style === "chip" ? 6 : 8

  readonly property var mon: Hyprland.monitorFor(screenObj)
  readonly property var list: {
    var a = [], v = Hyprland.workspaces.values
    for (var i = 0; i < v.length; i++) if (v[i].monitor === mon && v[i].id > 0) a.push(v[i])
    a.sort(function(x, y) { return x.id - y.id })
    return a.slice(0, 12)
  }
  readonly property int activeId: mon && mon.activeWorkspace ? mon.activeWorkspace.id : -1

  Repeater {
    model: ws.list
    delegate: Item {
      id: cell
      required property var modelData
      readonly property bool on: modelData.id === ws.activeId
      width: ws.style === "dots" ? (on ? 30 : 10) : ws.style === "chip" ? ws.cs : numText.implicitWidth + 2
      height: ws.style === "dots" ? 10 : ws.style === "chip" ? ws.cs : 26
      anchors.verticalCenter: parent ? parent.verticalCenter : undefined
      Behavior on width { enabled: ws.style === "dots"; NumberAnimation { duration: 140 } }

      Rectangle {   // dots + chips
        visible: ws.style !== "num"
        anchors.fill: parent
        radius: ws.style === "dots" ? 5 : Math.round(ws.cs / 3)
        color: cell.on ? ws.acc : (ws.style === "dots" ? Qt.rgba(ws.tone.r, ws.tone.g, ws.tone.b, 0.42) : Qt.rgba(ws.ink.r, ws.ink.g, ws.ink.b, 0.14))
        border.width: ws.style === "chip" && cell.on ? 0 : 0
        Text {
          visible: ws.style === "chip"
          anchors.centerIn: parent
          text: cell.modelData.id
          color: cell.on ? "#ffffff" : ws.tone
          font.pixelSize: ws.fs - 2; font.weight: Font.DemiBold; style: Text.Raised; styleColor: ws.shade
        }
      }
      Text {        // numbers (B): the active one is bright with an accent underline
        id: numText
        visible: ws.style === "num"
        anchors.centerIn: parent
        text: cell.modelData.id
        color: ws.tone; opacity: cell.on ? 1 : 0.55
        font.pixelSize: ws.fs + 2; font.weight: cell.on ? Font.Bold : Font.DemiBold
      }
      Rectangle {
        visible: ws.style === "num" && cell.on
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: -4 }
        width: parent.width + 6; height: 3; radius: 2; color: ws.acc
      }
      MouseArea {
        anchors.fill: parent; anchors.margins: -4
        cursorShape: Qt.PointingHandCursor
        onClicked: cell.modelData.activate()
      }
    }
  }
}
