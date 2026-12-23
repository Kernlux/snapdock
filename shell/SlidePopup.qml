// A popup menu that SLIDES OUT of the dock, away from the screen edge it sits on, and slides back in when it closes.
//   bottom dock: grows upward   top dock: grows downward   left dock: grows to the right   right dock: grows to the left
// Open: the face morphs from the dock item (height for a row dock, width for a column dock, the other axis a little later) with a spring
// (about 6 % overshoot, about 260 ms; one SpringAnimation, running only while it moves). The rows then fade in one after another, 20 ms apart,
// AFTER the shape has settled. Close: a short ease back into the dock. With `motion` off (Animations off, Light mode, menus: off) it just
// appears and disappears, exactly like a plain popup.
// It also fixes WHERE the popup is: next to the item that opened it (the old popups had no anchor and landed at the dock window's origin).
import QtQuick
import Quickshell

PopupWindow {
  id: sp
  property string edge: "bottom"            // which screen edge the dock is on
  property rect target: Qt.rect(0, 0, 40, 40)   // the opening item, in the dock window's coordinates
  property bool want: false                 // the menu is open (the owner sets this)
  property bool motion: false
  property real contentW: 244
  property real contentH: 200
  default property alias content: face.data
  property alias face: face
  property real p: 0                        // 0 = folded into the dock item, 1 = open (the spring may pass 1 by about 6 %)
  property real revealMs: 0                 // time since the shape settled; rows use it to fade in 20 ms apart
  readonly property int pad: 14             // room around the face for the overshoot
  readonly property bool vert: edge === "left" || edge === "right"
  function rowAmt(i) { return motion ? Math.max(0, Math.min(1, (revealMs - 20 * Math.min(i, 24)) / 150)) : 1 }

  visible: want || (motion && p > 0.02)
  implicitWidth: contentW + 2 * pad
  implicitHeight: contentH + 2 * pad
  color: "transparent"
  readonly property real off: Where.glassMenus ? -12 : 8          // the glass look keeps a small gap between the menu and the dock
  anchor.rect.x: edge === "right" ? target.x + off : edge === "left" ? target.x - off : target.x
  anchor.rect.y: edge === "bottom" ? target.y + off : edge === "top" ? target.y - off : target.y
  anchor.rect.width: target.width
  anchor.rect.height: target.height
  anchor.edges: edge === "bottom" ? Edges.Top : edge === "top" ? Edges.Bottom : edge === "left" ? Edges.Right : Edges.Left
  anchor.gravity: anchor.edges
  anchor.adjustment: PopupAdjustment.Slide

  onWantChanged: {
    openA.stop(); closeA.stop(); revealA.stop()
    if (!motion) { p = want ? 1 : 0; revealMs = want ? 1000 : 0; return }
    if (want) { revealMs = 0; openA.start() } else { revealMs = 0; closeA.start() }
  }
  onPChanged: if (want && motion && p >= 0.85 && !revealA.running && revealMs === 0) revealA.start()
  SpringAnimation { id: openA; target: sp; property: "p"; to: 1; spring: 1.7; damping: 0.28; mass: 1; epsilon: 0.002; from: 0 }
  NumberAnimation { id: closeA; target: sp; property: "p"; to: 0; duration: 150; easing.type: Easing.InCubic }
  NumberAnimation { id: revealA; target: sp; property: "revealMs"; from: 1; to: 20 * 24 + 160; duration: 20 * 24 + 160 }

  Item {
    id: face
    x: sp.pad; y: sp.pad; width: sp.contentW; height: sp.contentH
    readonly property real s: sp.motion ? Math.max(0.02, sp.p) : 1
    opacity: sp.motion ? Math.min(1, sp.p * 4) : 1
    transform: Scale {
      origin.x: sp.vert ? (sp.edge === "left" ? 0 : face.width) : face.width / 2
      origin.y: sp.vert ? face.height / 2 : (sp.edge === "bottom" ? face.height : 0)
      xScale: sp.vert ? face.s : 0.6 + 0.4 * Math.min(face.s, 1.1)
      yScale: sp.vert ? 0.6 + 0.4 * Math.min(face.s, 1.1) : face.s
    }
  }
}
