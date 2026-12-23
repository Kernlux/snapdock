// The Wave dock look's edge line when no app is lit / hovered: the same thin neon line along the dock's edge at the SCREEN BORDER, the whole length
// (stopping just before the rounded ends), a lit tube: bright core, soft glow. With an app lit, GlidePill (look "e") draws the same line with the bracket
// round the app's tile. Static: costs nothing per frame.
import QtQuick

Item {
  id: nr
  property string edge: "bottom"       // the dock's edge on its screen: the line sits on the side at the screen border
  readonly property bool vert: edge === "left" || edge === "right"
  readonly property real inset: 9
  Rectangle {   // the glow (centred 3 px in from the edge, like the line in the lit state)
    width: nr.vert ? 9 : nr.width - 2 * nr.inset; height: nr.vert ? nr.height - 2 * nr.inset : 9; radius: 4; color: "#2046dcd3"
    x: nr.vert ? (nr.edge === "left" ? -1 : nr.width - 7) : nr.inset
    y: nr.vert ? nr.inset : (nr.edge === "top" ? -1 : nr.height - 7)
  }
  Rectangle {   // the bright core
    width: nr.vert ? 2.0 : nr.width - 2 * nr.inset; height: nr.vert ? nr.height - 2 * nr.inset : 2.0; radius: 1; color: "#f046dcd3"
    x: nr.vert ? (nr.edge === "left" ? 1.8 : nr.width - 4.2) : nr.inset
    y: nr.vert ? nr.inset : (nr.edge === "top" ? 1.8 : nr.height - 4.2)
  }
}
