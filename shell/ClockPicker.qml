// The clock face picker: a PICTURE of every clock face, drawn live from the build and telling the real time, the current one marked. One click on a picture
// changes the dock clock at once (the dock watches the settings file). Used by Settings > Clock face, by the clock card (Faces tab) and by right-click on the
// dock clock > Clock face...
import QtQuick

Item {
  id: cp
  required property var root
  property real tile: 104
  readonly property string cur: root.clockStyle
  readonly property int cols: Math.max(1, Math.floor((width + 10) / (tile + 10)))
  implicitHeight: grid.height
  height: grid.height
  Flow {
    id: grid
    width: parent.width; spacing: 10
    Repeater {
      model: cp.root.clockFaces
      delegate: Rectangle {
        id: t
        objectName: "clockTile"
        required property var modelData
        readonly property string faceId: modelData.id
        readonly property bool sel: cp.cur === modelData.id
        width: cp.tile; height: cp.tile + 30; radius: 14
        color: sel ? "#1a2a4a" : (ma.containsMouse ? "#202637" : "#161a26"); border.width: sel ? 2 : 1; border.color: sel ? "#4c9bff" : "#33ffffff"
        ClockFace { size: 52; style: t.modelData.id; h24: cp.root.clock24h; now: cp.root.wid.now; x: (t.width - width) / 2; y: 10 }
        Text { textFormat: Text.PlainText; x: 4; width: parent.width - 8; y: cp.tile - 22; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: t.modelData.name
          color: "#ffffff"; font.pixelSize: 12; font.weight: Font.DemiBold }
        Text { x: 4; width: parent.width - 8; y: cp.tile - 6; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: t.sel ? Tr.t("In use") : Tr.t("Use this")
          color: t.sel ? "#7fb6ff" : "#88ffffff"; font.pixelSize: 11 }
        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
          onClicked: cp.root.settingsCmd(["set", "clock.style", t.modelData.id]) }
      }
    }
  }
}
