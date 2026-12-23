// ClockFace — the dock clock as a glossy 3D object (SnapDock 4.0), in the look of FuelDial:
// chrome bezel with depth, near-black glass face, glass sheen, one blue accent.
//   ClockFace { size: 64; style: "analog"; h24: false; now: widgets.now }
// style: analog | digital | flip | minimal | neon | crystal | classic | aqua | ring      (anything else falls back to analog)
// crystal / classic / aqua / ring: the other clock designs from the icon rounds, redrawn live (they tell the time) on the same watch body.
//
// IDLE COST: zero. There is no Timer, no animation, no Behavior, no Canvas, no ShaderEffect and no
// second hand in this file. Everything is plain gradient Rectangles whose only input is `now`; the
// dock passes a Date from a SystemClock with minute precision, so the face re-binds once a minute
// and the scene graph is otherwise static. Glow is painted (stacked translucent rects / text copies).
// Width: analog + minimal are square (size x size); digital, flip and neon are wide slabs (1.75 x size).
import QtQuick

Item {
  id: clk
  property real size: 64
  property string style: "analog"
  property bool h24: false
  property var now: new Date()

  readonly property string st: ["analog", "digital", "flip", "minimal", "neon", "crystal", "classic", "aqua", "ring"].indexOf(style) >= 0 ? style : "analog"
  readonly property bool wide: st === "digital" || st === "flip" || st === "neon"
  readonly property color accent: "#4CC2FF"
  readonly property int hh: now.getHours()
  readonly property int mm: now.getMinutes()
  readonly property int h12: (hh % 12) === 0 ? 12 : hh % 12
  readonly property string ampm: hh < 12 ? "AM" : "PM"
  readonly property string hourText: h24 ? pad(hh) : String(h12)
  readonly property string minText: pad(mm)
  readonly property real hourAngle: (hh % 12) * 30 + mm * 0.5
  readonly property real minAngle: mm * 6
  function pad(n) { return n < 10 ? "0" + n : String(n) }

  implicitWidth: wide ? size * 1.75 : size
  implicitHeight: size
  width: implicitWidth; height: implicitHeight

  Loader {
    anchors.fill: parent
    sourceComponent: clk.st === "digital" ? digitalC : clk.st === "flip" ? flipC : clk.st === "neon" ? neonC : clk.st === "minimal" ? minimalC : clk.st === "crystal" ? crystalC : clk.st === "classic" ? classicC : clk.st === "aqua" ? aquaC : clk.st === "ring" ? ringC : analogC
  }

  // ------------------------------------------------------------------ parts
  // A hand: shadow (offset in screen space, rotated like the hand) + body with a lit left edge.
  component Hand: Item {
    id: hd
    property real s: 64
    property real cx: s / 2
    property real cy: s / 2
    property real len: s * 0.3
    property real wid: s * 0.06
    property real tail: wid * 1.2
    property real ang: 0
    property color c1: "#ffffff"
    property color c2: "#b9c0cc"
    property real shadowOp: 0.5
    Item {   // drop shadow
      x: hd.cx + hd.s * 0.018; y: hd.cy + hd.s * 0.03; rotation: hd.ang
      visible: hd.shadowOp > 0
      Rectangle { x: -hd.wid / 2; y: -hd.len; width: hd.wid; height: hd.len + hd.tail; radius: width / 2; color: Qt.alpha("#000000", hd.shadowOp) }
    }
    Item {
      x: hd.cx; y: hd.cy; rotation: hd.ang
      Rectangle { x: -hd.wid / 2; y: -hd.len; width: hd.wid; height: hd.len + hd.tail; radius: width / 2
        gradient: Gradient { orientation: Gradient.Horizontal
          GradientStop { position: 0; color: hd.c1 }
          GradientStop { position: 1; color: hd.c2 } } }
    }
  }

  // The round watch body shared by analog + minimal: contact shadow, thickness, chrome (or titanium)
  // bezel, recessed bevel, dark glass face, glass sheen. Children (ticks, hands...) go on the face.
  component WatchBody: Item {
    id: wb
    property real s: 64
    property bool titanium: false
    property var bezCols: null      // five stops of the bezel, top to bottom (null = chrome / titanium)
    property var bevCols: null      // the recessed bevel: dark top, lit bottom
    property var faceCols: null     // three stops of the face, top to bottom (null = near-black glass)
    property real sheen: 1          // strength of the glass highlight over the face
    default property alias content: over.data
    readonly property real d: s * 0.92
    readonly property real bez: s * (titanium ? 0.05 : 0.085)
    readonly property real fx: s * 0.04 + bez
    readonly property real fy: s * 0.02 + bez
    readonly property real fd: d - 2 * bez
    anchors.fill: parent
    Rectangle { x: s * 0.08; y: s * 0.87; width: s * 0.84; height: s * 0.12; radius: height / 2; color: Qt.alpha("#000000", 0.22) }
    Rectangle { x: s * 0.14; y: s * 0.9; width: s * 0.72; height: s * 0.08; radius: height / 2; color: Qt.alpha("#000000", 0.4) }
    Rectangle { x: s * 0.04; y: s * 0.055; width: wb.d; height: wb.d; radius: width / 2   // the bezel's underside / thickness
      gradient: Gradient { orientation: Gradient.Vertical
        GradientStop { position: 0; color: "#2a2d33" } GradientStop { position: 1; color: "#08090c" } } }
    Rectangle { x: s * 0.04; y: s * 0.02; width: wb.d; height: wb.d; radius: width / 2
      gradient: Gradient { orientation: Gradient.Vertical
        GradientStop { position: 0; color: wb.bezCols ? wb.bezCols[0] : wb.titanium ? "#c3c8d2" : "#f4f6fa" } GradientStop { position: 0.22; color: wb.bezCols ? wb.bezCols[1] : wb.titanium ? "#6a707c" : "#9aa1ad" }
        GradientStop { position: 0.5; color: wb.bezCols ? wb.bezCols[2] : wb.titanium ? "#9ea5b1" : "#dfe3ea" } GradientStop { position: 0.78; color: wb.bezCols ? wb.bezCols[3] : wb.titanium ? "#3a3f4a" : "#6e7684" }
        GradientStop { position: 1; color: wb.bezCols ? wb.bezCols[4] : wb.titanium ? "#7d8490" : "#c9ced8" } }
      border.width: Math.max(1, s * 0.012); border.color: Qt.alpha("#ffffff", 0.35) }
    Rectangle { x: wb.fx - s * 0.018; y: wb.fy - s * 0.018; width: wb.fd + s * 0.036; height: width; radius: width / 2   // recessed bevel: dark at the top, lit at the bottom
      gradient: Gradient { orientation: Gradient.Vertical
        GradientStop { position: 0; color: wb.bevCols ? wb.bevCols[0] : "#1b1d23" } GradientStop { position: 1; color: wb.bevCols ? wb.bevCols[1] : "#dfe3ea" } } }
    Rectangle { id: face; x: wb.fx; y: wb.fy; width: wb.fd; height: width; radius: width / 2
      gradient: Gradient { orientation: Gradient.Vertical
        GradientStop { position: 0; color: wb.faceCols ? wb.faceCols[0] : "#2b2f3a" } GradientStop { position: 0.6; color: wb.faceCols ? wb.faceCols[1] : "#12141a" } GradientStop { position: 1; color: wb.faceCols ? wb.faceCols[2] : "#0a0b0e" } }
      border.width: Math.max(1, s * 0.015); border.color: wb.faceCols ? Qt.alpha("#000000", 0.25) : "#05060a" }
    Item { id: over; anchors.fill: parent }
    Rectangle {   // glass: soft highlight over the top half
      x: wb.fx + wb.fd * 0.07; y: wb.fy + wb.fd * 0.03; width: wb.fd * 0.86; height: wb.fd * 0.44; radius: height / 2
      gradient: Gradient { orientation: Gradient.Vertical
        GradientStop { position: 0; color: Qt.alpha("#ffffff", 0.34 * wb.sheen) } GradientStop { position: 0.55; color: Qt.alpha("#ffffff", 0.08 * wb.sheen) } GradientStop { position: 1; color: Qt.alpha("#ffffff", 0.0) } }
      border.width: 1; border.color: Qt.alpha("#ffffff", 0.14 * wb.sheen) }
    Rectangle { x: s * 0.2; y: s * 0.045; width: s * 0.17; height: s * 0.055; radius: height / 2; rotation: -22; color: Qt.alpha("#ffffff", 0.7) }   // specular spot on the bezel
  }

  // a glossy rounded slab (digital / neon / flip): shadow, thickness, frame, glass
  component Slab: Item {
    id: sl
    property real s: 64
    property bool neon: false
    default property alias content: inner.data
    readonly property real w: s * 1.75 - s * 0.1
    readonly property real h: s * 0.74
    readonly property real x0: s * 0.05
    readonly property real y0: (s - h) / 2 - s * 0.02
    readonly property real r: s * 0.17
    readonly property real fr: neon ? s * 0.035 : s * 0.05      // frame width
    readonly property color glow: "#4CC2FF"
    anchors.fill: parent
    Rectangle { x: sl.x0 + s * 0.02; y: sl.y0 + sl.h - s * 0.04; width: sl.w - s * 0.04; height: s * 0.12; radius: height / 2; color: Qt.alpha("#000000", 0.2) }
    Rectangle { x: sl.x0 + s * 0.08; y: sl.y0 + sl.h - s * 0.02; width: sl.w - s * 0.16; height: s * 0.08; radius: height / 2; color: Qt.alpha("#000000", 0.4) }
    // neon rim glow: stacked translucent rings, strongest at the glass
    Repeater {
      model: sl.neon ? 4 : 0
      Rectangle { required property int index
        x: sl.x0 - (3 - index) * s * 0.012; y: sl.y0 - (3 - index) * s * 0.012; width: sl.w + (3 - index) * s * 0.024; height: sl.h + (3 - index) * s * 0.024
        radius: sl.r + (3 - index) * s * 0.012; color: "transparent"; border.width: Math.max(1, s * 0.016); border.color: Qt.alpha(sl.glow, 0.05 + index * 0.05) }
    }
    Rectangle { x: sl.x0; y: sl.y0 + s * 0.04; width: sl.w; height: sl.h; radius: sl.r   // thickness
      color: sl.neon ? "#06222e" : "#0b0c10" }
    Rectangle { x: sl.x0; y: sl.y0; width: sl.w; height: sl.h; radius: sl.r
      gradient: Gradient { orientation: Gradient.Vertical
        GradientStop { position: 0; color: sl.neon ? "#9be3ff" : "#f4f6fa" } GradientStop { position: 0.25; color: sl.neon ? "#2f9fd6" : "#9aa1ad" }
        GradientStop { position: 0.55; color: sl.neon ? "#7fd6ff" : "#dfe3ea" } GradientStop { position: 0.85; color: sl.neon ? "#1b6c96" : "#6e7684" }
        GradientStop { position: 1; color: sl.neon ? "#4cc2ff" : "#c9ced8" } }
      border.width: Math.max(1, s * 0.012); border.color: Qt.alpha("#ffffff", 0.4) }
    Rectangle { id: glass; x: sl.x0 + sl.fr; y: sl.y0 + sl.fr; width: sl.w - 2 * sl.fr; height: sl.h - 2 * sl.fr; radius: sl.r - sl.fr * 0.7
      gradient: Gradient { orientation: Gradient.Vertical
        GradientStop { position: 0; color: sl.neon ? "#0d2430" : "#2b2f3a" } GradientStop { position: 0.6; color: sl.neon ? "#071219" : "#12141a" } GradientStop { position: 1; color: sl.neon ? "#04090d" : "#0a0b0e" } }
      border.width: Math.max(1, s * 0.012); border.color: "#05060a" }
    Item { id: inner; x: glass.x; y: glass.y; width: glass.width; height: glass.height }
    Rectangle {   // glass sheen
      x: glass.x + glass.width * 0.03; y: glass.y + glass.height * 0.04; width: glass.width * 0.94; height: glass.height * 0.42; radius: height / 2
      gradient: Gradient { orientation: Gradient.Vertical
        GradientStop { position: 0; color: Qt.alpha("#ffffff", sl.neon ? 0.14 : 0.2) } GradientStop { position: 1; color: Qt.alpha("#ffffff", 0.01) } } }
    Rectangle { x: sl.x0 + s * 0.14; y: sl.y0 + s * 0.012; width: s * 0.2; height: s * 0.045; radius: height / 2; rotation: -6; color: sl.neon ? Qt.alpha("#d6f4ff", 0.75) : Qt.alpha("#ffffff", 0.65) }
  }

  // glowing text: the crisp glyphs over four faint offset copies (a painted halo, no shader)
  component GlowText: Item {
    id: gt
    property string text: ""
    property color color: "#ffffff"
    property color halo: "#4CC2FF"
    property real haloOp: 0.3
    property real haloScale: px >= 28 ? 1 : 0.5
    property real px: 20
    property int weight: Font.Bold
    property int hAlign: Text.AlignHCenter
    property string family: "monospace"
    Repeater {
      model: gt.haloOp > 0 ? [[-2, 0], [2, 0], [0, -2], [0, 2], [-1.4, -1.4], [1.4, 1.4], [-1.4, 1.4], [1.4, -1.4], [-1, 0], [1, 0], [0, -1], [0, 1]] : []
      Text { required property var modelData
        x: modelData[0] * Math.max(0.7, gt.px * 0.04); y: modelData[1] * Math.max(0.7, gt.px * 0.04); width: gt.width; height: gt.height
        text: gt.text; color: Qt.alpha(gt.halo, gt.haloOp * gt.haloScale); horizontalAlignment: gt.hAlign; verticalAlignment: Text.AlignVCenter
        font.family: gt.family; font.weight: gt.weight; font.pixelSize: gt.px; fontSizeMode: Text.Fit; minimumPixelSize: 6 }
    }
    Text { anchors.fill: parent; text: gt.text; color: gt.color; horizontalAlignment: gt.hAlign; verticalAlignment: Text.AlignVCenter
      font.family: gt.family; font.weight: gt.weight; font.pixelSize: gt.px; fontSizeMode: Text.Fit; minimumPixelSize: 6 }
  }

  // ------------------------------------------------------------------ analog
  Component {
    id: analogC
    WatchBody {
      id: wbA
      s: clk.size
      Repeater {
        model: 12
        Item { required property int index
          x: s * 0.5; y: s * 0.48; rotation: index * 30
          readonly property bool big: index % 3 === 0
          Rectangle { x: -width / 2; y: -wbA.fd * 0.5 + wbA.fd * 0.05; width: Math.max(1, s * (parent.big ? 0.04 : 0.022)); height: s * (parent.big ? 0.1 : 0.055); radius: width / 2
            color: parent.big ? "#ffffff" : Qt.alpha("#ffffff", 0.5) }
        }
      }
      Text {   // AM / PM in the lower half of the face (12h only, and only when there is room)
        visible: !clk.h24 && clk.size >= 56
        x: 0; width: s; y: s * 0.575; horizontalAlignment: Text.AlignHCenter
        text: clk.ampm; color: Qt.alpha(clk.accent, 0.95); font.pixelSize: Math.max(7, s * 0.1); font.weight: Font.Bold
      }
      Hand { s: clk.size; cy: s * 0.48; len: s * 0.25; wid: s * 0.075; ang: clk.hourAngle; c1: "#ffffff"; c2: "#aab1bd" }
      Hand { s: clk.size; cy: s * 0.48; len: s * 0.35; wid: s * 0.052; ang: clk.minAngle; c1: "#ffffff"; c2: "#b9c0cc" }
      Rectangle { x: s * 0.5 - width / 2; y: s * 0.48 - height / 2; width: s * 0.1; height: width; radius: width / 2
        gradient: Gradient { GradientStop { position: 0; color: "#e9ecf2" } GradientStop { position: 1; color: "#5b616d" } } border.width: 1; border.color: "#0b0c10"
        Rectangle { anchors.centerIn: parent; width: parent.width * 0.4; height: width; radius: width / 2; color: clk.accent } }
    }
  }

  // ------------------------------------------------------------------ minimal: hands only on a thin titanium ring
  Component {
    id: minimalC
    WatchBody {
      s: clk.size; titanium: true
      Repeater {
        model: 4
        Rectangle { required property int index
          width: Math.max(1.5, s * 0.04); height: width; radius: width / 2; color: Qt.alpha("#ffffff", 0.6)
          x: s * 0.5 + Math.sin(index * Math.PI / 2) * s * 0.37 - width / 2; y: s * 0.48 - Math.cos(index * Math.PI / 2) * s * 0.37 - height / 2 }
      }
      Hand { s: clk.size; cy: s * 0.48; len: s * 0.24; wid: s * 0.05; ang: clk.hourAngle; c1: "#ffffff"; c2: "#cfd5df"; shadowOp: 0.4 }
      Hand { s: clk.size; cy: s * 0.48; len: s * 0.35; wid: s * 0.036; ang: clk.minAngle; c1: "#ffffff"; c2: "#cfd5df"; shadowOp: 0.4 }
      Rectangle { x: s * 0.5 - width / 2; y: s * 0.48 - height / 2; width: s * 0.07; height: width; radius: width / 2
        gradient: Gradient { GradientStop { position: 0; color: "#f2f4f8" } GradientStop { position: 1; color: "#8a909c" } } }
    }
  }

  // ------------------------------------------------------------------ digital: chrome-framed dark glass slab, glowing digits
  Component {
    id: digitalC
    Slab {
      s: clk.size
      GlowText {
        x: parent.width * 0.04; width: parent.width * (clk.h24 ? 0.92 : 0.7); height: parent.height; px: clk.size * 0.5
        text: clk.hourText + ":" + clk.minText; color: "#f2fbff"; halo: "#8fdcff"; haloOp: 0.35
      }
      Text { visible: !clk.h24
        x: parent.width * 0.74; width: parent.width * 0.22; height: parent.height; verticalAlignment: Text.AlignVCenter; horizontalAlignment: Text.AlignHCenter
        text: clk.ampm; color: clk.accent; font.family: "monospace"; font.weight: Font.Bold; font.pixelSize: clk.size * 0.2; fontSizeMode: Text.Fit; minimumPixelSize: 6 }
    }
  }

  // ------------------------------------------------------------------ neon: cyan digits + rim glow on dark glass
  Component {
    id: neonC
    Slab {
      s: clk.size; neon: true
      GlowText {
        x: parent.width * 0.04; width: parent.width * (clk.h24 ? 0.92 : 0.7); height: parent.height; px: clk.size * 0.5
        text: clk.hourText + ":" + clk.minText; color: "#c9f4ff"; halo: "#1fb6ff"; haloOp: 0.3
      }
      Text { visible: !clk.h24
        x: parent.width * 0.74; width: parent.width * 0.22; height: parent.height; verticalAlignment: Text.AlignVCenter; horizontalAlignment: Text.AlignHCenter
        text: clk.ampm; color: "#59c9ff"; font.family: "monospace"; font.weight: Font.Bold; font.pixelSize: clk.size * 0.2; fontSizeMode: Text.Fit; minimumPixelSize: 6 }
    }
  }

  // ------------------------------------------------------------------ flip: two split-flap cards on a dark plate
  component FlipCard: Item {
    id: fc
    property real s: 64
    property string value: ""
    property string tag: ""
    readonly property bool showTag: tag !== "" && s >= 56      // below 56 px there is no room: the 24h/12h cue is dropped, like on the analog face
    Rectangle { x: 0; y: s * 0.025; width: parent.width; height: parent.height; radius: s * 0.1; color: "#05060a" }    // thickness
    Rectangle { width: parent.width; height: parent.height; radius: s * 0.1
      gradient: Gradient { orientation: Gradient.Vertical
        GradientStop { position: 0; color: "#454a58" } GradientStop { position: 0.499; color: "#2a2d38" }
        GradientStop { position: 0.5; color: "#1a1c24" } GradientStop { position: 1; color: "#0f1016" } }
      border.width: 1; border.color: Qt.alpha("#ffffff", 0.2) }
    Text { anchors.fill: parent; text: fc.value; color: "#ffffff"; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
      font.family: "monospace"; font.weight: Font.Bold; font.pixelSize: fc.height * 0.66; fontSizeMode: Text.Fit; minimumPixelSize: 6 }
    Rectangle { x: 0; y: parent.height / 2 - height / 2; width: parent.width; height: Math.max(1, s * 0.022); color: Qt.alpha("#000000", 0.85) }   // the seam
    Rectangle { x: 1; y: parent.height / 2 + s * 0.011; width: parent.width - 2; height: 1; color: Qt.alpha("#ffffff", 0.12) }
    Rectangle { x: -s * 0.012; y: parent.height / 2 - s * 0.025; width: s * 0.04; height: s * 0.05; radius: width / 2; color: "#aab1bd" }        // hinge pins
    Rectangle { x: parent.width - s * 0.028; y: parent.height / 2 - s * 0.025; width: s * 0.04; height: s * 0.05; radius: width / 2; color: "#aab1bd" }
    Rectangle { x: s * 0.03; y: s * 0.02; width: parent.width - s * 0.06; height: Math.max(1, s * 0.02); radius: height / 2; color: Qt.alpha("#ffffff", 0.18) }  // top-edge light
    Text { visible: fc.showTag; x: s * 0.05; y: s * 0.03; text: fc.tag; color: clk.accent; font.family: "monospace"; font.weight: Font.Bold; font.pixelSize: Math.max(6, s * 0.095) }
    Rectangle { x: 1; y: 1; width: parent.width - 2; height: parent.height * 0.48; radius: s * 0.09; gradient: Gradient { orientation: Gradient.Vertical
      GradientStop { position: 0; color: Qt.alpha("#ffffff", 0.10) } GradientStop { position: 1; color: Qt.alpha("#ffffff", 0.0) } } }
  }
  Component {
    id: flipC
    Item {
      readonly property real s: clk.size
      anchors.fill: parent
      Rectangle { x: s * 0.4; y: s * 0.86; width: s * 0.95; height: s * 0.09; radius: height / 2; color: Qt.alpha("#000000", 0.5) }
      Rectangle { x: s * 0.03; y: s * 0.075; width: parent.width - s * 0.06; height: s * 0.86; radius: s * 0.16; color: "#08090c" }
      Rectangle { x: s * 0.03; y: s * 0.04; width: parent.width - s * 0.06; height: s * 0.86; radius: s * 0.16
        gradient: Gradient { orientation: Gradient.Vertical
          GradientStop { position: 0; color: "#f4f6fa" } GradientStop { position: 0.25; color: "#9aa1ad" } GradientStop { position: 0.55; color: "#dfe3ea" }
          GradientStop { position: 0.85; color: "#6e7684" } GradientStop { position: 1; color: "#c9ced8" } }
        border.width: Math.max(1, s * 0.012); border.color: Qt.alpha("#ffffff", 0.4) }
      Rectangle { x: s * 0.075; y: s * 0.085; width: parent.width - s * 0.15; height: s * 0.77; radius: s * 0.12
        gradient: Gradient { orientation: Gradient.Vertical
          GradientStop { position: 0; color: "#1b1d24" } GradientStop { position: 1; color: "#0a0b0e" } }
        border.width: 1; border.color: "#05060a" }
      FlipCard { s: parent.s; x: s * 0.125; y: s * 0.145; width: s * 0.72; height: s * 0.66; value: clk.hourText; tag: clk.h24 ? "" : clk.ampm }
      FlipCard { s: parent.s; x: s * 0.905; y: s * 0.145; width: s * 0.72; height: s * 0.66; value: clk.minText }
      Rectangle {   // glass sheen across the plate
        x: s * 0.1; y: s * 0.1; width: parent.width - s * 0.2; height: s * 0.28; radius: height / 2
        gradient: Gradient { orientation: Gradient.Vertical
          GradientStop { position: 0; color: Qt.alpha("#ffffff", 0.12) } GradientStop { position: 1; color: Qt.alpha("#ffffff", 0.0) } } }
    }
  }
  // ------------------------------------------------------------------ crystal: frosted aqua glass, no ticks, soft white hands
  Component {
    id: crystalC
    WatchBody {
      s: clk.size; sheen: 0.7
      bezCols: ["#effcff", "#a9dde6", "#dcf4f8", "#86bec9", "#c4e9ef"]; bevCols: ["#6aa7b3", "#f2fdff"]; faceCols: ["#e2f7fa", "#c6eaee", "#a9d9df"]
      Hand { s: clk.size; cy: s * 0.48; len: s * 0.25; wid: s * 0.08; ang: clk.hourAngle; c1: "#4c8f9b"; c2: "#2b6672"; shadowOp: 0.3 }
      Hand { s: clk.size; cy: s * 0.48; len: s * 0.35; wid: s * 0.055; ang: clk.minAngle; c1: "#4c8f9b"; c2: "#2b6672"; shadowOp: 0.3 }
      Rectangle { x: s * 0.5 - width / 2; y: s * 0.48 - height / 2; width: s * 0.09; height: width; radius: width / 2
        gradient: Gradient { GradientStop { position: 0; color: "#e9fbff" } GradientStop { position: 1; color: "#3f8795" } } border.width: 1; border.color: Qt.alpha("#2b6672", 0.8) }
    }
  }

  // ------------------------------------------------------------------ classic: navy bezel, white face, black hands, blue accent
  Component {
    id: classicC
    WatchBody {
      id: wbC
      s: clk.size; sheen: 0.45
      bezCols: ["#6f80a8", "#27345a", "#4a5a86", "#141c36", "#33436a"]; bevCols: ["#0b1124", "#8c98b8"]; faceCols: ["#ffffff", "#f3f5f8", "#e1e6ee"]
      Repeater {
        model: 12
        Item { required property int index
          x: s * 0.5; y: s * 0.48; rotation: index * 30
          readonly property bool big: index % 3 === 0
          Rectangle { x: -width / 2; y: -wbC.fd * 0.5 + wbC.fd * 0.05; width: Math.max(1, s * (parent.big ? 0.04 : 0.022)); height: s * (parent.big ? 0.1 : 0.055); radius: width / 2
            color: parent.big ? "#1a2038" : Qt.alpha("#1a2038", 0.55) }
        }
      }
      Hand { s: clk.size; cy: s * 0.48; len: s * 0.24; wid: s * 0.08; ang: clk.hourAngle; c1: "#2a2f40"; c2: "#10131c"; shadowOp: 0.25 }
      Hand { s: clk.size; cy: s * 0.48; len: s * 0.35; wid: s * 0.056; ang: clk.minAngle; c1: "#2a2f40"; c2: "#10131c"; shadowOp: 0.25 }
      Rectangle { x: s * 0.5 - width / 2; y: s * 0.48 - height / 2; width: s * 0.085; height: width; radius: width / 2; color: "#2f6fff"; border.width: 1; border.color: Qt.alpha("#ffffff", 0.6) }
    }
  }

  // ------------------------------------------------------------------ aqua: glossy blue rim, white face, blue ticks, bold hands
  Component {
    id: aquaC
    WatchBody {
      id: wbQ
      s: clk.size; sheen: 0.8
      bezCols: ["#d3ecff", "#3c93ea", "#8ccdff", "#1a63c8", "#61b0f4"]; bevCols: ["#0f3f8c", "#b9dcff"]; faceCols: ["#ffffff", "#f6faff", "#e6f0fb"]
      Repeater {
        model: 12
        Item { required property int index
          x: s * 0.5; y: s * 0.48; rotation: index * 30
          readonly property bool big: index % 3 === 0
          Rectangle { x: -width / 2; y: -wbQ.fd * 0.5 + wbQ.fd * 0.05; width: Math.max(1, s * (parent.big ? 0.05 : 0.028)); height: s * (parent.big ? 0.1 : 0.05); radius: width / 2
            color: "#1f6fd1" }
        }
      }
      Hand { s: clk.size; cy: s * 0.48; len: s * 0.24; wid: s * 0.085; ang: clk.hourAngle; c1: "#2a5fae"; c2: "#163a78"; shadowOp: 0.3 }
      Hand { s: clk.size; cy: s * 0.48; len: s * 0.35; wid: s * 0.06; ang: clk.minAngle; c1: "#2a5fae"; c2: "#163a78"; shadowOp: 0.3 }
      Rectangle { x: s * 0.5 - width / 2; y: s * 0.48 - height / 2; width: s * 0.09; height: width; radius: width / 2
        gradient: Gradient { GradientStop { position: 0; color: "#ff7a6b" } GradientStop { position: 1; color: "#d02a1c" } } border.width: 1; border.color: Qt.alpha("#ffffff", 0.7) }
    }
  }

  // ------------------------------------------------------------------ ring: an iridescent glass ring with glass-pill markers and hands on a dark face
  Component {
    id: ringC
    WatchBody {
      id: wbR
      s: clk.size
      bezCols: ["#b4d2ff", "#c79bff", "#ffb0d8", "#9be0ff", "#c6b6ff"]; bevCols: ["#0b0c16", "#9aa6d6"]; faceCols: ["#1d2133", "#12141f", "#0a0b12"]
      Repeater {
        model: 12
        Item { required property int index
          x: s * 0.5; y: s * 0.48; rotation: index * 30
          readonly property bool big: index % 3 === 0
          Rectangle { x: -width / 2; y: -wbR.fd * 0.5 + wbR.fd * 0.06; width: Math.max(1.5, s * (parent.big ? 0.05 : 0.034)); height: s * (parent.big ? 0.095 : 0.034); radius: width / 2
            gradient: Gradient { GradientStop { position: 0; color: "#ffffff" } GradientStop { position: 1; color: parent.big ? "#a9c0ff" : "#7f8fb8" } } opacity: parent.big ? 0.95 : 0.7 }
        }
      }
      Hand { s: clk.size; cy: s * 0.48; len: s * 0.25; wid: s * 0.066; ang: clk.hourAngle; c1: "#ffffff"; c2: "#b6c6ff"; shadowOp: 0.45 }
      Hand { s: clk.size; cy: s * 0.48; len: s * 0.35; wid: s * 0.046; ang: clk.minAngle; c1: "#ffffff"; c2: "#c9b8ff"; shadowOp: 0.45 }
      Rectangle { x: s * 0.5 - width / 2; y: s * 0.48 - height / 2; width: s * 0.085; height: width; radius: width / 2
        gradient: Gradient { GradientStop { position: 0; color: "#ffffff" } GradientStop { position: 0.5; color: "#c79bff" } GradientStop { position: 1; color: "#7fd8ff" } } }
    }
  }
}
