// The dock look picker: a PICTURE of every dock look (real renders of the lit app on a bottom dock), the current one marked; one click switches the dock live
// (the dock watches the settings file). Used by Settings > Dock look.
import QtQuick

Item {
  id: dp
  required property var root
  property real tw: 138
  property real th: 44
  property bool family: false            // true: a tap sets dock AND menus together (glassFamily); false: the dock look only (Settings > Dock look)
  readonly property var looks: [ { id: "classic", name: "Classic" }, { id: "glassA", name: "Glass A: arch" }, { id: "glassB", name: "Glass B: lamp" },
                                 { id: "glassC", name: "Glass C: ring" }, { id: "wave", name: "WAVE: neon line" } ]
  readonly property var moreLooks: [ { id: "glassD", name: "Glass D: bubble" }, { id: "neon", name: "Neon ring" } ]
  readonly property string cur: root.dockStyle
  height: col.height
  Column {
    id: col
    width: parent.width; spacing: 8
    Flow {
      width: parent.width; spacing: 10
      Repeater { model: dp.looks
      delegate: Rectangle {
        id: t
        objectName: "dockLookTile"
        required property var modelData
        readonly property string lookId: modelData.id
        readonly property bool sel: dp.cur === modelData.id
        width: dp.tw; height: dp.th + 44; radius: 14
        color: sel ? "#1a2a4a" : (ma.containsMouse ? "#202637" : "#161a26"); border.width: sel ? 2 : 1; border.color: sel ? "#4c9bff" : "#33ffffff"
        Image { x: 6; y: 6; width: parent.width - 12; height: dp.th; fillMode: Image.PreserveAspectCrop; smooth: true; cache: true
          source: Qt.resolvedUrl("looks/" + t.modelData.id + ".png") }
        Text { textFormat: Text.PlainText; x: 4; width: parent.width - 8; y: dp.th + 12; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: t.modelData.name
          color: "#ffffff"; font.pixelSize: 12; font.weight: Font.DemiBold }
        Text { x: 4; width: parent.width - 8; y: dp.th + 28; elide: Text.ElideRight; horizontalAlignment: Text.AlignHCenter; text: t.sel ? Tr.t("In use") : Tr.t("Use this")
          color: t.sel ? "#7fb6ff" : "#88ffffff"; font.pixelSize: 11 }
        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
          onClicked: dp.root.settingsCmd(["set", dp.family ? "glassFamily" : "dockStyle", t.modelData.id]) }
      }
      }
    }
    Text { text: Tr.t("More looks"); color: "#99ffffff"; font.pixelSize: 12; font.weight: Font.DemiBold; topPadding: 4 }
    Flow {
      width: parent.width; spacing: 10
      Repeater { model: dp.moreLooks
      delegate: Rectangle {
        id: t
        objectName: "dockLookTile"
        required property var modelData
        readonly property string lookId: modelData.id
        readonly property bool sel: dp.cur === modelData.id
        width: dp.tw; height: dp.th + 44; radius: 14
        color: sel ? "#1a2a4a" : (ma.containsMouse ? "#202637" : "#161a26"); border.width: sel ? 2 : 1; border.color: sel ? "#4c9bff" : "#33ffffff"
        Image { x: 6; y: 6; width: parent.width - 12; height: dp.th; fillMode: Image.PreserveAspectCrop; smooth: true; cache: true
          source: Qt.resolvedUrl("looks/" + t.modelData.id + ".png") }
        Text { textFormat: Text.PlainText; x: 4; width: parent.width - 8; y: dp.th + 12; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: t.modelData.name
          color: "#ffffff"; font.pixelSize: 12; font.weight: Font.DemiBold }
        Text { x: 4; width: parent.width - 8; y: dp.th + 28; elide: Text.ElideRight; horizontalAlignment: Text.AlignHCenter; text: t.sel ? Tr.t("In use") : Tr.t("Use this")
          color: t.sel ? "#7fb6ff" : "#88ffffff"; font.pixelSize: 11 }
        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
          onClicked: dp.root.settingsCmd(["set", dp.family ? "glassFamily" : "dockStyle", t.modelData.id]) }
      }
      }
    }
  }
}
