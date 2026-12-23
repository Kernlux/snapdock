// One top bar for ONE screen. The layer is a fixed 330 px tall and transparent; only the visible parts of the bar (and an open menu) take the mouse, and
// only the bar's own height is reserved for windows. Everything that grows (look B's island, the power menu) grows inside this fixed layer, so no window
// is ever resized by the bar and the bar never changes size.
import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
  id: win
  required property var modelData
  required property var bm
  required property string look
  screen: modelData
  anchors { top: true; left: true; right: true }
  implicitHeight: 330
  color: "transparent"
  exclusiveZone: lk.item ? lk.item.zone : 0
  WlrLayershell.namespace: "snapdock-bar"
  WlrLayershell.layer: WlrLayer.Top
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

  readonly property bool compact: modelData.width < 1300      // a portrait screen: only what fits
  property bool powerOpen: false
  function togglePower() { powerOpen = !powerOpen }

  Item { id: none; width: 0; height: 0 }
  Item { id: outside; anchors.fill: parent; visible: win.powerOpen
    MouseArea { anchors.fill: parent; onClicked: win.powerOpen = false } }
  mask: Region {
    item: lk.item ? lk.item.m1 : none
    regions: [ Region { item: lk.item ? lk.item.m2 : none }, Region { item: lk.item ? lk.item.m3 : none }, Region { item: lk.item && lk.item.m4 ? lk.item.m4 : none },
               Region { item: toast.visible ? toast : none }, Region { item: win.powerOpen ? outside : none } ]
  }

  Component { id: compA; LookA { bm: win.bm; screenObj: win.modelData; host: win; compact: win.compact } }
  Component { id: compB; LookB { bm: win.bm; screenObj: win.modelData; host: win; compact: win.compact } }
  Component { id: compC; LookC { bm: win.bm; screenObj: win.modelData; host: win; compact: win.compact } }
  Loader {
    id: lk
    anchors.fill: parent
    sourceComponent: win.look === "b" ? compB : win.look === "c" ? compC : compA
  }

  Rectangle {   // a score alert (your team scored / game started / final): shown for 9 s under the bar, click to dismiss
    id: toast
    z: 6
    visible: win.bm.alertText !== "" && !win.compact
    anchors.horizontalCenter: parent.horizontalCenter
    y: (lk.item ? lk.item.zone : 50) + 6
    width: Math.min(640, tt.implicitWidth + 44); height: 40; radius: 20
    color: lk.item ? lk.item.popupPanel : "#222"; border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.18)
    Text { textFormat: Text.PlainText; id: tt; anchors.centerIn: parent; text: win.bm.alertText; color: lk.item ? lk.item.popupTone : "#fff"; font.pixelSize: 14; font.weight: Font.DemiBold; elide: Text.ElideRight; width: Math.min(implicitWidth, 596) }
    MouseArea { anchors.fill: parent; onClicked: win.bm.alertText = "" }
  }

  BarPower {
    id: pwr
    z: 5
    open: win.powerOpen
    motion: win.bm.menuMotion
    x: win.width - width - 14
    y: (lk.item ? lk.item.zone : 50) + 2
    panel: lk.item ? lk.item.popupPanel : Qt.rgba(0.07, 0.06, 0.16, 0.95)
    tone: lk.item ? lk.item.popupTone : "#ffffff"
    onCloseRequested: win.powerOpen = false
  }
  Shortcut { sequence: "Escape"; enabled: win.powerOpen; onActivated: win.powerOpen = false }
}
