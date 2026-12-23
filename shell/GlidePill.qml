// A pill that GLIDES from one dock item to the next instead of jumping (the "liquid tab" idea, our own code), on ALL FOUR dock positions.
//
//   kind "active": sits behind the focused app. look "tab" = ONE continuous glass shape: a thin rail along the dock's INNER edge (the edge
//                  that faces the screen, away from the screen border) and a tab hanging from it over the icon, joined by concave fillets.
//                  look "plate" = a plain rounded plate.
//   kind "hover" : a soft translucent plate that follows the pointer from item to item. It highlights; it magnifies nothing.
//
// Geometry is done in a LOCAL frame: u runs along the dock's axis, v runs across it starting at the rail (v = 0). A small transform maps
// that frame onto the dock face for each edge (bottom: as is; top: flipped; left / right: axes swapped), so the same drawing code serves a
// row dock and a column dock, and the fillets flip with the side automatically.
//
// Motion: the two ends of the pill are two independent SpringAnimations. The end that leads (the one in the direction of travel) uses a
// stiff spring, the trailing end a softer one, so the pill stretches while it travels and settles with a small overshoot (about 5 %, about
// 260 ms; measured in place, see tools/fxlab). Nothing runs at rest: a spring only exists while a value moves, and a pill with no target
// is not drawn at all. `animate: false` (Animations switch off, Light mode) makes it jump.
//
// Geometry follows the DRAWN item (the dock lens scales and shifts items with GPU transforms, so layout x/width alone would be wrong).
import QtQuick
import QtQuick.Shapes

Item {
  id: g
  property Item target: null            // a DockIcon (needs x, y, width, height, lensX, lensS); null = hide (after a short hold, so a hand-over never flickers)
  property Item held: null              // what is actually drawn: the target, kept for 90 ms after it goes away
  onTargetChanged: { if (target) { held = target; hold.stop() } else hold.restart() }
  Timer { id: hold; interval: 90; onTriggered: g.held = null }
  property Item row: null               // the Flow the items live in (held.x/y are relative to it)
  property bool vert: false
  property string edge: "bottom"        // bottom | top | left | right: where the dock sits on its screen
  property bool railInner: true         // the rail on the edge that faces the screen (true) or on the edge at the screen border (false)
  property string kind: "active"        // active | hover
  property string look: "tab"           // tab | plate | a | b | c | d | e | f  (f = Neon ring: a closed neon outline hugging the lit app; a..d = the four glass looks: arch, lamp, ring, bubble; e = Wave: the dock's neon edge line flows round the app)
  property bool span: false             // the dock is expanded (names shown): the pill covers the whole row across the dock, name included
  property bool animate: true           // false = jump (Animations switch off / light mode)
  property real faceW: 100              // the dock face's size in its own coordinates
  property real faceH: 70
  property color tabTop: "#d9ffffff"
  property color tabBot: "#a6dfeaff"

  // spring constants (leading end / trailing end)
  property real leadSpring: 5.0
  property real leadDamping: 0.35
  property real trailSpring: 2.6
  property real trailDamping: 0.30

  readonly property bool tabbed: kind === "active" && look === "tab"
  readonly property bool styled: look === "a" || look === "b" || look === "c" || look === "d" || look === "e" || look === "f"   // the glass looks replace the white plate / tab
  readonly property real pad: kind === "hover" ? 7 : (look === "e" ? 11 : 9)
  readonly property bool shown: held !== null && row !== null
  readonly property bool innerIsFar: edge === "top" || edge === "left"   // for these docks the inner edge is the high-coordinate side of the face
  readonly property bool flipV: railInner ? innerIsFar : !innerIsFar     // v counts from the high-coordinate side
  readonly property real alongLen: vert ? faceH : faceW
  readonly property real thick: vert ? faceW : faceH

  // ---- targets, in the local frame ----
  readonly property real tcx: shown ? (vert ? row.y + held.y + held.height / 2 : row.x + held.x + held.width / 2 + held.lensX) : 0
  readonly property real thalf: shown ? (vert ? held.height / 2 : held.width * held.lensS / 2) : 0
  readonly property real tA0: tcx - thalf - pad
  readonly property real tA1: tcx + thalf + pad
  // across the dock, in face coordinates (items scale about their bottom edge, so the drawn top moves with the lens), then into v
  readonly property real c0: shown ? (span ? 4 : vert ? row.x + held.x + held.crossShift - 3 : row.y + held.y + held.height * (1 - held.lensS) - 3) : 0
  readonly property real c1: shown ? (span ? thick - 4 : vert ? row.x + held.x + held.crossShift + held.width + 3 : row.y + held.y + held.height + 3) : 0
  readonly property real tV0: flipV ? thick - c1 : c0
  readonly property real tV1: flipV ? thick - c0 : c1

  // The drawn ends = a SPRING that follows the item's resting place + the lens's live offset added on top.
  // (The first version sprang the lensed target itself. The magnifier moves the item on EVERY frame while the pointer moves, so the spring
  // was re-aimed every frame, restarted from rest every frame, and never got anywhere: the pill sat on the first icon until the pointer
  // stopped, then jumped. Only changes of item / layout re-aim the spring now; the lens correction is not animated.)
  readonly property real rcx: shown ? (vert ? row.y + held.y + held.height / 2 : row.x + held.x + held.width / 2) : 0
  readonly property real rhalf: shown ? (vert ? held.height / 2 : held.width / 2) : 0
  readonly property real rA0: rcx - rhalf - pad
  readonly property real rA1: rcx + rhalf + pad
  property real s0: 0                   // the springs
  property real s1: 0
  readonly property real a0: s0 + (shown ? tA0 - rA0 : 0)     // drawn ends (QA reads these)
  readonly property real a1: s1 + (shown ? tA1 - rA1 : 0)
  property real dir: 0                  // +1 moving toward larger coordinates, -1 the other way (sticky)
  property real _lastC: -1e9
  function sync() {
    if (!shown) return
    var c = (rA0 + rA1) / 2
    if (_lastC < -1e8) { _lastC = c } else if (Math.abs(c - _lastC) > 8) { dir = c > _lastC ? 1 : -1; _lastC = c }
    s0 = rA0; s1 = rA1
  }
  onRA0Changed: sync()
  onRA1Changed: sync()
  onShownChanged: { if (shown) sync() }
  Component.onCompleted: sync()

  Behavior on s0 { enabled: g.animate && g.opacity > 0.05; SpringAnimation { spring: g.dir < 0 ? g.leadSpring : g.trailSpring; damping: g.dir < 0 ? g.leadDamping : g.trailDamping; mass: 1; epsilon: 0.5 } }
  Behavior on s1 { enabled: g.animate && g.opacity > 0.05; SpringAnimation { spring: g.dir > 0 ? g.leadSpring : g.trailSpring; damping: g.dir > 0 ? g.leadDamping : g.trailDamping; mass: 1; epsilon: 0.5 } }

  opacity: shown ? 1 : 0
  visible: opacity > 0.01
  Behavior on opacity { enabled: g.animate; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

  // QA: the drawn extent along the axis, and across it (local frame)
  readonly property var rect: ({ a0: a0, a1: a1, v0: tV0, v1: tV1, edge: edge, flipV: flipV })

  // the local frame, mapped onto the face
  Item {
    id: local
    width: g.alongLen; height: g.thick
    readonly property real sg: g.flipV ? -1 : 1
    transform: Matrix4x4 { matrix: g.vert ? Qt.matrix4x4(0, local.sg, 0, g.flipV ? g.thick : 0,  1, 0, 0, 0,  0, 0, 1, 0,  0, 0, 0, 1)
                                          : Qt.matrix4x4(1, 0, 0, 0,  0, local.sg, 0, g.flipV ? g.thick : 0,  0, 0, 1, 0,  0, 0, 0, 1) }

    // ---- plate ----
    Rectangle {
      visible: !g.tabbed && !g.styled
      x: g.a0; y: g.tV0
      width: Math.max(0, g.a1 - g.a0); height: Math.max(0, g.tV1 - g.tV0)
      radius: g.kind === "hover" ? 14 : 15
      color: g.kind === "hover" ? "#52ffffff" : "#80ffffff"
      border.width: 1
      border.color: g.kind === "hover" ? "#b3ffffff" : "#e6ffffff"
    }

    // ---- liquid tab: rail + tab + concave fillets as ONE path; the rail runs along the edge, the tab hangs from it ----
    Shape {
      visible: g.tabbed
      anchors.fill: parent
      preferredRendererType: Shape.CurveRenderer
      ShapePath {
        id: sp
        readonly property real rt: 2                                    // rail thickness
        readonly property real fr: 9                                    // concave fillet radius
        readonly property real frL: Math.max(0.01, Math.min(fr, lft - xr0))   // never longer than the rail left of the tab (a tab at the dock's end)
        readonly property real frR: Math.max(0.01, Math.min(fr, xr1 - rgt))
        readonly property real lft: g.a0
        readonly property real rgt: g.a1
        readonly property real vb: Math.max(rt + 2 * fr + 8, g.tV1)     // how far the tab hangs (past the icon)
        readonly property real cr: Math.max(1, Math.min(15, (rgt - lft) / 2 - 1, (vb - rt - fr) / 2))
        readonly property real xr0: 16
        readonly property real xr1: g.alongLen - 16
        strokeColor: "#b3ffffff"; strokeWidth: 1
        fillGradient: LinearGradient {
          x1: 0; y1: 0; x2: 0; y2: sp.vb
          GradientStop { position: 0.0; color: g.tabBot }
          GradientStop { position: 1.0; color: g.tabTop }
        }
        startX: xr0; startY: 0
        PathLine { x: sp.xr1; y: 0 }
        PathLine { x: sp.xr1; y: sp.rt }
        PathLine { x: sp.rgt + sp.frR; y: sp.rt }
        PathArc { x: sp.rgt; y: sp.rt + sp.frR; radiusX: sp.frR; radiusY: sp.frR; direction: PathArc.Counterclockwise }
        PathLine { x: sp.rgt; y: sp.vb - sp.cr }
        PathArc { x: sp.rgt - sp.cr; y: sp.vb; radiusX: sp.cr; radiusY: sp.cr; direction: PathArc.Clockwise }
        PathLine { x: sp.lft + sp.cr; y: sp.vb }
        PathArc { x: sp.lft; y: sp.vb - sp.cr; radiusX: sp.cr; radiusY: sp.cr; direction: PathArc.Clockwise }
        PathLine { x: sp.lft; y: sp.rt + sp.frL }
        PathArc { x: sp.lft - sp.frL; y: sp.rt; radiusX: sp.frL; radiusY: sp.frL; direction: PathArc.Counterclockwise }
        PathLine { x: sp.xr0; y: sp.rt }
      }
    }

    // ======== the four glass looks (Settings > Dock look: Glass A / B / C / D). Our own shapes, in teal, in the same local frame. ========
    readonly property real gAc: (g.a0 + g.a1) / 2
    readonly property real gVb: g.thick - 3                      // the bar's edge at the screen border
    readonly property real gIconV0: g.tV0
    readonly property real gIconV1: g.tV1
    readonly property real gBase: (shown ? (vert ? held.height : held.width) : 0) + 2 * g.pad   // the pill's length along the dock at rest
    readonly property real gExtra: Math.max(0, (g.a1 - g.a0) - gBase)                           // how much it is stretched right now
    // hover: a soft teal plate that follows the pointer
    Rectangle {
      visible: g.styled && g.kind === "hover"
      x: g.a0; y: g.tV0; width: Math.max(0, g.a1 - g.a0); height: Math.max(0, g.tV1 - g.tV0); radius: 16
      color: "#332dd4bf"; border.width: 1; border.color: "#665eead4"
    }
    // ---- A: the arch. A glowing teal line runs along the bar's border edge and rises into a smooth arch over the active icon; a bead crowns it ----
    Item {
      id: archI
      visible: g.styled && g.kind === "active" && g.look === "a"
      // the crest stays at the bar's OUTER edge, UNDER the icon: the arch never rises over it
      readonly property real vtop: Math.min(local.gVb - 6, local.gIconV1 + 2)
      readonly property real hw: (g.a1 - g.a0) / 2 + 12
      readonly property string path: {
        var vb = local.gVb, vt = vtop, ac = local.gAc
        var A = ac - hw - 16, B = ac - hw * 0.55, C = ac + hw * 0.55, D = ac + hw + 16
        var k = (B - A) * 0.55, k2 = (D - C) * 0.55
        return "M 14 " + vb + " L " + A + " " + vb + " C " + (A + k) + " " + vb + " " + (B - k) + " " + vt + " " + B + " " + vt +
               " L " + C + " " + vt + " C " + (C + k2) + " " + vt + " " + (D - k2) + " " + vb + " " + D + " " + vb + " L " + (g.alongLen - 14) + " " + vb
      }
      Rectangle {   // misty light under the arch, strongest at the line
        x: g.a0 - 4; y: archI.vtop; width: Math.max(0, g.a1 - g.a0 + 8); height: Math.max(0, local.gVb - archI.vtop); radius: 12
        gradient: Gradient { GradientStop { position: 0.0; color: "#00ffffff" } GradientStop { position: 1.0; color: "#8cd9fff8" } }
      }
      Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath { strokeColor: "#59ffffff"; strokeWidth: 9; fillColor: "transparent"; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin; PathSvg { path: archI.path } }
        ShapePath { strokeColor: "#ff0f9f8f"; strokeWidth: 3; fillColor: "transparent"; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin; PathSvg { path: archI.path } }
      }
      Rectangle {
        x: local.gAc - 4; y: archI.vtop - 4; width: 8; height: 8; radius: 4; color: "#990f9f8f"
        Rectangle { anchors.centerIn: parent; width: 5; height: 5; radius: 2.5; color: "#ffffffff" }
      }
    }
    // ---- B: the lamp. A bright cap on the bar's inner edge and a cone of light that fans down over the active icon ----
    Item {
      id: lampI
      visible: g.styled && g.kind === "active" && g.look === "b"
      readonly property real capW: Math.max(16, (g.a1 - g.a0) * 0.5)
      Shape {
        anchors.fill: parent
        ShapePath {
          fillGradient: LinearGradient {
            x1: 0; y1: 0; x2: 0; y2: local.gVb
            GradientStop { position: 0.0; color: "#e60f9f8f" }
            GradientStop { position: 0.55; color: "#8019b3a3" }
            GradientStop { position: 1.0; color: "#0019b3a3" }
          }
          strokeColor: "transparent"
          startX: local.gAc - lampI.capW / 2; startY: 4
          PathLine { x: g.a0 - 6; y: local.gVb }
          PathLine { x: g.a1 + 6; y: local.gVb }
          PathLine { x: local.gAc + lampI.capW / 2; y: 4 }
        }
      }
      Rectangle { x: local.gAc - lampI.capW / 2 - 4; y: -1; width: lampI.capW + 8; height: 10; radius: 5; color: "#2e2dd4bf" }
      Rectangle { x: local.gAc - lampI.capW / 2; y: 1; width: lampI.capW; height: 3.5; radius: 1.75; color: "#0f9f8f" }
    }
    // ---- C: the ring. A teal glass puck with a light ring behind the icon; while it travels it stretches into a blob and squashes ----
    Item {
      id: ringI
      visible: g.styled && g.kind === "active" && g.look === "c"
      readonly property real h0: Math.max(10, local.gIconV1 - local.gIconV0 + 8)   // a ring AROUND the icon: bigger than it, so the icon is never covered
      readonly property real sq: Math.min(1, local.gExtra / (1.5 * h0))
      readonly property real pw: h0 + local.gExtra
      readonly property real ph: h0 * (1 - 0.25 * sq)
      readonly property real cv: (local.gIconV0 + local.gIconV1) / 2
      Rectangle {
        x: local.gAc - ringI.pw / 2 - 5; y: ringI.cv - ringI.ph / 2 - 5; width: ringI.pw + 10; height: ringI.ph + 10; radius: Math.min(width, height) / 2; color: "#2e2dd4bf"
      }
      Rectangle {
        x: local.gAc - ringI.pw / 2; y: ringI.cv - ringI.ph / 2; width: ringI.pw; height: ringI.ph; radius: Math.min(width, height) / 2
        gradient: Gradient { GradientStop { position: 0.0; color: "#2e3fe0cf" } GradientStop { position: 1.0; color: "#1f2dd4bf" } }
        border.width: 2.4; border.color: "#f20f9f8f"
        Rectangle { x: parent.width * 0.2; y: 2; width: parent.width * 0.6; height: 1; radius: 0.5; color: "#66ffffff" }
      }
    }
    // ---- E: Wave. ONE thin neon line along the dock's edge at the SCREEN BORDER, the whole length. At the lit / hovered app it leaves the edge with a smooth
    //         curve, crosses over the TOP of the app's tile, turns along the tile's far side (out at the dock's far edge, with the same dark margin as the baseline has at the border edge), then curves back under the
    //         tile and rejoins the edge: a bracket of neon round the tile's top, far side and bottom. The tile is a translucent teal-grey rounded square that
    //         fills the pocket. A brighter node sits on the far-side run. The bracket glides with the app (the same springs as the other looks), stretching as
    //         it travels. Dimensions follow a close-up reference: cell units, so it scales with the dock. ----
    Item {
      id: neonI
      visible: g.styled && g.kind === "active" && g.look === "e"
      readonly property real xl: 1.5
      readonly property real xr: g.alongLen - 1.5
      readonly property real y0: 3                                    // the line along the border edge (the local frame counts from the border edge: railInner false)
      readonly property real inset: 9                                // the straight line stops a little before the dock's rounded ends
      readonly property real a0: g.a0                                 // the tile's extent along the dock (springs)
      readonly property real a1: g.a1
      readonly property real ll: Math.max(20, a1 - a0)
      readonly property real yd: Math.max(y0 + 30, g.thick - y0)          // where the far-side run sits (across): as far from the bar's far edge as the baseline is from the border edge, so the bubble spans the whole bar with the same dark margin on both sides
      readonly property real dd: yd - y0
      readonly property real aDep: Math.max(xl + inset, a0 - 0.28 * ll)    // where the line leaves the edge
      readonly property real aTop: Math.max(aDep + 6, a0 - 0.01 * ll)      // the run over the top of the tile starts here and slopes gently down to aTopE
      readonly property real aTopE: a0 + 0.07 * ll
      readonly property real aRej: Math.min(xr - inset, a1 + 0.18 * ll)    // where it rejoins
      Rectangle {   // the tile: translucent teal-grey, no border, corner radius 12% of its length; its far side touches the bracket
        x: neonI.a0; y: neonI.y0 + 0.5; width: neonI.ll; height: Math.max(0, neonI.yd - neonI.y0 - 1); radius: 0.12 * neonI.ll
        color: "#b33a6670"
        rotation: 0
      }
      Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {   // soft glow under the line, like a lit tube
          strokeColor: "#2046dcd3"; strokeWidth: 9; fillColor: "transparent"; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
          startX: neonI.xl + neonI.inset; startY: neonI.y0
          PathLine { x: neonI.aDep; y: neonI.y0 }
          PathCubic { x: neonI.aTop; y: neonI.y0 + 0.26 * neonI.dd; control1X: neonI.aDep + 0.55 * (neonI.aTop - neonI.aDep); control1Y: neonI.y0; control2X: neonI.aTop; control2Y: neonI.y0 + 0.26 * neonI.dd * 0.45 }
          PathLine { x: neonI.aTopE; y: neonI.yd - 0.12 * neonI.dd }
          PathCubic { x: neonI.a0 + 0.20 * neonI.ll; y: neonI.yd; control1X: neonI.aTopE + 0.02 * neonI.ll; control1Y: neonI.yd - 0.12 * neonI.dd * 0.45; control2X: neonI.a0 + 0.20 * neonI.ll - 0.55 * (neonI.a0 + 0.20 * neonI.ll - neonI.aTopE); control2Y: neonI.yd }
          PathLine { x: neonI.a1 - 0.20 * neonI.ll; y: neonI.yd }
          PathCubic { x: neonI.aRej; y: neonI.y0; control1X: neonI.a1 - 0.20 * neonI.ll + 0.22 * (neonI.aRej - neonI.a1 + 0.20 * neonI.ll); control1Y: neonI.yd; control2X: neonI.aRej - 0.26 * (neonI.aRej - neonI.a1 + 0.20 * neonI.ll); control2Y: neonI.y0 }
          PathLine { x: neonI.xr - neonI.inset; y: neonI.y0 }
        }
        ShapePath {   // the bright core
          strokeColor: "#f046dcd3"; strokeWidth: 2.0; fillColor: "transparent"; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
          startX: neonI.xl + neonI.inset; startY: neonI.y0
          PathLine { x: neonI.aDep; y: neonI.y0 }
          PathCubic { x: neonI.aTop; y: neonI.y0 + 0.26 * neonI.dd; control1X: neonI.aDep + 0.55 * (neonI.aTop - neonI.aDep); control1Y: neonI.y0; control2X: neonI.aTop; control2Y: neonI.y0 + 0.26 * neonI.dd * 0.45 }
          PathLine { x: neonI.aTopE; y: neonI.yd - 0.12 * neonI.dd }
          PathCubic { x: neonI.a0 + 0.20 * neonI.ll; y: neonI.yd; control1X: neonI.aTopE + 0.02 * neonI.ll; control1Y: neonI.yd - 0.12 * neonI.dd * 0.45; control2X: neonI.a0 + 0.20 * neonI.ll - 0.55 * (neonI.a0 + 0.20 * neonI.ll - neonI.aTopE); control2Y: neonI.yd }
          PathLine { x: neonI.a1 - 0.20 * neonI.ll; y: neonI.yd }
          PathCubic { x: neonI.aRej; y: neonI.y0; control1X: neonI.a1 - 0.20 * neonI.ll + 0.22 * (neonI.aRej - neonI.a1 + 0.20 * neonI.ll); control1Y: neonI.yd; control2X: neonI.aRej - 0.26 * (neonI.aRej - neonI.a1 + 0.20 * neonI.ll); control2Y: neonI.y0 }
          PathLine { x: neonI.xr - neonI.inset; y: neonI.y0 }
        }
      }
      Rectangle {   // a brighter whitish-cyan node on the far-side run
        width: 5; height: 5; radius: 2.5; color: "#aef3ee"
        x: neonI.a0 + 0.49 * neonI.ll - 2.5; y: neonI.yd - 2.5
        Rectangle { anchors.centerIn: parent; width: 14; height: 14; radius: 7; color: "#3a46dcd3"; z: -1 }
      }
    }
    // ---- F: Neon ring. A thin closed neon line that hugs the lit app all the way round (rounded square, soft glow under a bright core),
    //         on a teal-tinted tile. It glides with the app (the same springs as the other looks). The dock's own neon rim is drawn by NeonRingRim. ----
    Item {
      id: neonO
      visible: g.styled && g.kind === "active" && g.look === "f"
      readonly property real x0: g.a0 + 4
      readonly property real x1: g.a1 - 4
      readonly property real y0: Math.max(5, g.tV0 + 3)
      readonly property real y1: Math.min(g.thick - 5, g.tV1 - 3)
      Rectangle {   // the tinted tile
        x: neonO.x0; y: neonO.y0; width: Math.max(0, neonO.x1 - neonO.x0); height: Math.max(0, neonO.y1 - neonO.y0); radius: 13
        gradient: Gradient { GradientStop { position: 0.0; color: "#4d33c9bd" } GradientStop { position: 1.0; color: "#33269c93" } }
      }
      Rectangle {   // soft glow
        x: neonO.x0 - 2; y: neonO.y0 - 2; width: Math.max(0, neonO.x1 - neonO.x0 + 4); height: Math.max(0, neonO.y1 - neonO.y0 + 4); radius: 15
        color: "transparent"; border.width: 6; border.color: "#2e40e6f0"
      }
      Rectangle {   // the neon line itself
        x: neonO.x0; y: neonO.y0; width: Math.max(0, neonO.x1 - neonO.x0); height: Math.max(0, neonO.y1 - neonO.y0); radius: 13
        color: "transparent"; border.width: 2; border.color: "#f23fe6f0"
      }
    }
    // ---- D: the bubble. A teal glass bubble rises out of the bar around the active icon, joined to the bar by smooth necks; it stretches like liquid in transit ----
    Shape {
      visible: g.styled && g.kind === "active" && g.look === "d"
      anchors.fill: parent
      preferredRendererType: Shape.CurveRenderer
      ShapePath {
        id: dp
        readonly property real rise: 17
        readonly property real fr: 13
        readonly property real lft: g.a0 + 1
        readonly property real rgt: g.a1 - 1
        readonly property real vb: g.tV1 + 1
        readonly property real cr: Math.max(1, Math.min(34, (rgt - lft) / 2 - 1, (vb + rise) / 2 - 1))
        readonly property real cb: Math.max(1, Math.min(14, cr))
        strokeColor: "#d9a6fff0"; strokeWidth: 1.4
        fillGradient: LinearGradient {
          x1: 0; y1: -dp.rise; x2: 0; y2: dp.vb
          GradientStop { position: 0.0; color: "#a6d6fff6" }
          GradientStop { position: 1.0; color: "#8c7fe0d4" }
        }
        startX: dp.lft + dp.cb; startY: dp.vb
        PathLine { x: dp.rgt - dp.cb; y: dp.vb }
        PathArc { x: dp.rgt; y: dp.vb - dp.cb; radiusX: dp.cb; radiusY: dp.cb; direction: PathArc.Counterclockwise }
        PathLine { x: dp.rgt; y: 0 }
        PathLine { x: dp.rgt + dp.fr; y: 0 }
        PathArc { x: dp.rgt; y: -dp.fr; radiusX: dp.fr; radiusY: dp.fr; direction: PathArc.Clockwise }
        PathLine { x: dp.rgt; y: -dp.rise + dp.cr }
        PathArc { x: dp.rgt - dp.cr; y: -dp.rise; radiusX: dp.cr; radiusY: dp.cr; direction: PathArc.Counterclockwise }
        PathLine { x: dp.lft + dp.cr; y: -dp.rise }
        PathArc { x: dp.lft; y: -dp.rise + dp.cr; radiusX: dp.cr; radiusY: dp.cr; direction: PathArc.Counterclockwise }
        PathLine { x: dp.lft; y: -dp.fr }
        PathArc { x: dp.lft - dp.fr; y: 0; radiusX: dp.fr; radiusY: dp.fr; direction: PathArc.Clockwise }
        PathLine { x: dp.lft; y: 0 }
        PathLine { x: dp.lft; y: dp.vb - dp.cb }
        PathArc { x: dp.lft + dp.cb; y: dp.vb; radiusX: dp.cb; radiusY: dp.cb; direction: PathArc.Counterclockwise }
      }
    }
  }
}
