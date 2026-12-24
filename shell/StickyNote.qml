// One pinned sticky note on the desktop, tinted in the note's colour. Created by NotesCard (one
// per pinned note). Drag it by its top strip; the position is saved through sd-notes. ✕ takes it
// off the desktop; clicking the text opens it in the Notes card.
// The window is a screen-sized transparent layer; only the note takes input (mask Region), so a
// drag works in screen coordinates and never chases a moving window.
import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
  id: pin
  required property var card              // NotesCard
  property string nid: ""
  readonly property var note: card.byId(nid) || ({})
  readonly property color tint: card.tint(note.color)
  property real wx: 80
  property real wy: 80
  property bool dragging: false
  // a re-read of the list moves the note unless the user is dragging it right now
  onNoteChanged: if (!dragging && note.x !== undefined) { wx = note.x; wy = note.y }
  Component.onCompleted: { wx = note.x !== undefined ? note.x : 80; wy = note.y !== undefined ? note.y : 80 }

  // used by the mouse handlers below and by the test harness
  function dragTo(gx, gy) { dragging = true; wx = gx; wy = gy }
  function dropHere() { if (!dragging) return; dragging = false; card.move(nid, paper.x, paper.y) }

  screen: Quickshell.screens.length ? Quickshell.screens[0] : null
  anchors { top: true; left: true; right: true; bottom: true }
  exclusionMode: ExclusionMode.Ignore
  color: "transparent"
  WlrLayershell.namespace: "snapdock-sticky"
  WlrLayershell.layer: WlrLayer.Top
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
  mask: Region { item: paper }
  property alias paperItem: paper

  Rectangle {
    id: paper
    x: Math.max(0, Math.min(pin.wx, pin.width - width)); y: Math.max(0, Math.min(pin.wy, pin.height - height))
    width: 226; height: 186; radius: 10
    color: pin.tint
    border.width: 1; border.color: "#2e000000"
    Rectangle { anchors.fill: parent; radius: parent.radius
      gradient: Gradient { GradientStop { position: 0; color: "#4dffffff" } GradientStop { position: 0.35; color: "#00ffffff" } } }
    Rectangle {
      id: strip
      width: parent.width; height: 24; radius: 10; color: "#14000000"
      Rectangle { width: parent.width; height: 10; anchors.bottom: parent.bottom; color: parent.color }
      Row { anchors.centerIn: parent; spacing: 3
        Repeater { model: 3; delegate: Rectangle { width: 4; height: 4; radius: 2; color: "#4d000000" } } }
      MouseArea {
        id: drag
        anchors.fill: parent; anchors.rightMargin: 28
        cursorShape: Qt.SizeAllCursor
        property real px: 0
        property real py: 0
        onPressed: function (m) { var g = mapToItem(pin.contentItem, m.x, m.y); px = g.x - paper.x; py = g.y - paper.y }
        onPositionChanged: function (m) { if (pressed) { var g = mapToItem(pin.contentItem, m.x, m.y); pin.dragTo(g.x - px, g.y - py) } }
        onReleased: pin.dropHere()
        onCanceled: pin.dropHere()
      }
      Rectangle {
        anchors.right: parent.right; anchors.rightMargin: 4; anchors.verticalCenter: parent.verticalCenter
        width: 18; height: 18; radius: 9
        color: um.containsMouse ? "#59000000" : "#1f000000"
        Text { anchors.centerIn: parent; text: "✕"; color: um.containsMouse ? "#ffffff" : "#99000000"; font.pixelSize: 9 }
        MouseArea { id: um; anchors.fill: parent; hoverEnabled: true; onClicked: pin.card.pin(pin.nid, false) }
      }
    }
    Text {
      anchors { top: strip.bottom; left: parent.left; right: parent.right; bottom: parent.bottom; margins: 10; topMargin: 8 }
      text: pin.note.text || Tr.t("Nothing written yet")
      color: "#2a2410"; font.pixelSize: 13; wrapMode: Text.Wrap; elide: Text.ElideRight; maximumLineCount: 8
      MouseArea { anchors.fill: parent; onClicked: pin.card.openNote(pin.nid) }
    }
  }
}
