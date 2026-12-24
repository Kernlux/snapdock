// The apps you chose to keep in the bar (Settings > Top bar). A click starts the app the same safe way the dock does (sd-launch, its own scope).
import QtQuick
import Quickshell

Row {
  id: ba
  required property var bm
  property int px: 22
  property color tone: "#ffffff"
  property color acc: "#8ba7ff"
  spacing: 10
  visible: bm.apps.length > 0
  Repeater {
    model: ba.bm.apps
    delegate: Item {
      id: it
      required property string modelData
      readonly property var entry: { var all = DesktopEntries.applications.values; return all.length >= 0 ? DesktopEntries.byId(modelData) : null }   // reads the list so the entry is looked up again once the app list has loaded
      readonly property string iconSrc: entry && entry.icon ? (["com.omarchystore.Store", "omarchy-store", "omarchy-store-desktop"].indexOf(entry.icon) >= 0 ? Qt.resolvedUrl("omarchy-store.png") : Quickshell.iconPath(entry.icon, true)) : ""
      width: ba.px; height: ba.px
      anchors.verticalCenter: parent ? parent.verticalCenter : undefined
      Image { anchors.fill: parent; visible: it.iconSrc !== ""; source: it.iconSrc; sourceSize: Qt.size(ba.px * 2, ba.px * 2); smooth: true; asynchronous: true; cache: true }
      Rectangle {   // no icon found: a letter tile, so the app is still there
        anchors.fill: parent; visible: it.iconSrc === ""; radius: 6; color: Qt.rgba(ba.acc.r, ba.acc.g, ba.acc.b, 0.3)
        Text { textFormat: Text.PlainText; anchors.centerIn: parent; text: (it.entry && it.entry.name ? it.entry.name : it.modelData).charAt(0).toUpperCase(); color: ba.tone; font.pixelSize: ba.px * 0.55; font.weight: Font.Bold }
      }
      MouseArea { anchors.fill: parent; anchors.margins: -3; cursorShape: Qt.PointingHandCursor; onClicked: ba.bm.launchApp(it.modelData) }
    }
  }
}
