// The small icon slot at the start of a glass-menu row: a thin off-white ring (an empty circle), or a ring with a tick when the row is the current choice.
// It brightens when its row is the one the indicator is on. Drawn with shapes (no font glyph, no image): looks the same everywhere.
import QtQuick

Item {
  id: gl
  property bool lit: false
  property bool checked: false
  property bool danger: false
  width: 18; height: 18
  Rectangle {
    anchors.fill: parent; radius: width / 2; color: "transparent"
    border.width: 1.4
    border.color: gl.lit ? "#f2ffffff" : (gl.danger ? "#b3ff8a8a" : "#a8ffffff")
    opacity: gl.lit ? 1 : 0.8
  }
  Rectangle {   // the tick: two thin bars
    visible: gl.checked
    anchors.centerIn: parent
    width: 8; height: 4; color: "transparent"
    Rectangle { x: 0; y: 2; width: 4; height: 1.4; rotation: 45; color: gl.lit ? "#ffffff" : "#d9ffffff"; antialiasing: true }
    Rectangle { x: 2.2; y: 1.6; width: 7; height: 1.4; rotation: -50; color: gl.lit ? "#ffffff" : "#d9ffffff"; antialiasing: true }
  }
  Rectangle {   // the inner dot of a plain row, so every slot reads as an icon
    visible: !gl.checked
    anchors.centerIn: parent; width: 4; height: 4; radius: 2
    color: gl.lit ? "#ffffff" : (gl.danger ? "#99ff8a8a" : "#80ffffff")
  }
}
