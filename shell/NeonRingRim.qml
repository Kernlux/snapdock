// The Neon ring dock look's outline when no app is lit: the same thin neon line all the way round the pill (no bulge, nothing white).
// With an app lit, GlidePill (look "f") draws the same line with the bulge around the app. Static: costs nothing per frame.
import QtQuick

Item {
  Rectangle { anchors.fill: parent; anchors.margins: 0.5; radius: 20; color: "transparent"; border.width: 6; border.color: "#2640e6f0" }
  Rectangle { anchors.fill: parent; anchors.margins: 1.5; radius: 19; color: "transparent"; border.width: 1.8; border.color: "#f23fe6f0" }
}
