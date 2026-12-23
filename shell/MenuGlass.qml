// The "glass menus" material for every menu and card the dock opens (Settings > Menus > Look: Glass).
// A smoky translucent body, a 1 px rim that is brightest along the TOP edge and fades down, a faint light sheen under the rim,
// a faint inner shadow along the bottom, and a soft outer shadow. The corners that touch the dock are tighter than the others, so the
// menu reads as growing out of the dock on whichever edge the dock sits (bottom, top, left, right).
// Everything is static: painted once, costs nothing per frame. A layer-shell surface cannot see what is behind it, so this is NOT a backdrop
// blur (that would need a compositor setting, which SnapDock never touches): the body is translucent so the wallpaper shows through.
import QtQuick

Item {
  id: mg
  property string edge: "bottom"       // which screen edge the dock is on (the menu opens away from it)
  property real radius: 16
  property real near: 6                // corner radius on the side that joins the dock
  property real lift: 0                // 0 = as translucent as the menus; a card full of text asks for more body so nothing behind it ghosts through the labels
  readonly property real rTL: (edge === "top" || edge === "left") ? near : radius
  readonly property real rTR: (edge === "top" || edge === "right") ? near : radius
  readonly property real rBL: (edge === "bottom" || edge === "left") ? near : radius
  readonly property real rBR: (edge === "bottom" || edge === "right") ? near : radius

  Repeater {   // soft outer shadow: three faint rings
    model: 3
    Rectangle {
      required property int index
      z: -1
      anchors.fill: parent; anchors.margins: -(index + 1) * 2
      topLeftRadius: mg.rTL + (index + 1) * 2; topRightRadius: mg.rTR + (index + 1) * 2
      bottomLeftRadius: mg.rBL + (index + 1) * 2; bottomRightRadius: mg.rBR + (index + 1) * 2
      color: index === 0 ? "#14000000" : index === 1 ? "#0d000000" : "#07000000"
    }
  }
  Rectangle {   // the rim: bright along the top, fading down
    anchors.fill: parent
    topLeftRadius: mg.rTL; topRightRadius: mg.rTR; bottomLeftRadius: mg.rBL; bottomRightRadius: mg.rBR
    gradient: Gradient {
      GradientStop { position: 0.0; color: "#f5ffffff" }
      GradientStop { position: 0.07; color: "#99ffffff" }
      GradientStop { position: 0.5; color: "#38ffffff" }
      GradientStop { position: 1.0; color: "#26ffffff" }
    }
  }
  Rectangle {   // the smoky body
    anchors.fill: parent; anchors.margins: 1
    topLeftRadius: Math.max(0, mg.rTL - 1); topRightRadius: Math.max(0, mg.rTR - 1)
    bottomLeftRadius: Math.max(0, mg.rBL - 1); bottomRightRadius: Math.max(0, mg.rBR - 1)
    gradient: Gradient {
      GradientStop { position: 0.0; color: "#b83a4256" }
      GradientStop { position: 0.5; color: "#aa232938" }
      GradientStop { position: 1.0; color: "#c4141824" }
    }
  }
  Rectangle {   // more body for big cards
    visible: mg.lift > 0
    anchors.fill: parent; anchors.margins: 1
    topLeftRadius: Math.max(0, mg.rTL - 1); topRightRadius: Math.max(0, mg.rTR - 1)
    bottomLeftRadius: Math.max(0, mg.rBL - 1); bottomRightRadius: Math.max(0, mg.rBR - 1)
    color: Qt.rgba(0.07, 0.08, 0.12, mg.lift)
  }
  Rectangle {   // light sheen under the rim
    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 1 }
    height: Math.min(parent.height * 0.45, 90)
    topLeftRadius: Math.max(0, mg.rTL - 1); topRightRadius: Math.max(0, mg.rTR - 1)
    gradient: Gradient { GradientStop { position: 0.0; color: "#1cffffff" } GradientStop { position: 1.0; color: "#00ffffff" } }
  }
  Rectangle {   // faint inner shadow along the bottom
    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 1 }
    height: Math.min(parent.height * 0.3, 44)
    bottomLeftRadius: Math.max(0, mg.rBL - 1); bottomRightRadius: Math.max(0, mg.rBR - 1)
    gradient: Gradient { GradientStop { position: 0.0; color: "#00000000" } GradientStop { position: 1.0; color: "#30000000" } }
  }
}
