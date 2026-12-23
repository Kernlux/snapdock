// Optional dock material "glass": our own take on a glassmorphism panel. Drawn behind the icons, the default finish stays unless this is switched on.
//   - a vertical body gradient (a lit top fading to a deep base), tinted by `tone`
//   - a soft light from the top-left corner (radial, additive)
//   - a 1 px edge ring, brightest at the top-left and fading away (a gradient ring: outer rounded shape minus inner, even-odd fill)
// Everything here is static: it is painted once and costs nothing per frame. A layer-shell surface cannot see what is behind it, so this
// is NOT a backdrop blur; real blur would have to come from the compositor (a runtime layer rule), which is a separate decision.
import QtQuick
import QtQuick.Shapes

Item {
  id: gf
  property string tone: "cobalt"       // cobalt | smoke | family (the glass family: smoky and translucent, rim light brightest along the TOP edge) | wave (the same body with a FAINT pale edge: the Wave look draws its own neon line on the border side)
  property real radius: 20

  readonly property var pal: tone === "frost"
    ? { top: "#70e2f0f4", mid: "#5cbdd3da", bot: "#6a5f8794", lightA: "#4dffffff", edge: "#ffffffff", edge2: "#40ffffff" }
    : tone === "wave"
    ? { top: "#bf2a3140", mid: "#b8181b27", bot: "#cc0b0d14", lightA: "#26cfe8ff", edge: "#59d9d4ff", edge2: "#26d9d4ff" }
    : tone === "family"
    ? { top: "#bf2a3140", mid: "#b8181b27", bot: "#cc0b0d14", lightA: "#26cfe8ff", edge: "#f2ffffff", edge2: "#18ffffff" }
    : tone === "smoke"
    ? { top: "#e0343c52", mid: "#e0181c29", bot: "#f00a0c14", lightA: "#2ed0e2ff", edge: "#d9ffffff", edge2: "#14ffffff" }
    : { top: "#d92a52b4", mid: "#e5122766", bot: "#f2060a1c", lightA: "#38bcd2ff", edge: "#e6ffffff", edge2: "#12ffffff" }

  Rectangle {            // the body
    anchors.fill: parent; radius: gf.radius
    gradient: Gradient {
      GradientStop { position: 0.0; color: gf.pal.top }
      GradientStop { position: 0.55; color: gf.pal.mid }
      GradientStop { position: 1.0; color: gf.pal.bot }
    }
  }
  Rectangle {            // a soft specular band along the top
    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 1 }
    height: parent.height * 0.5; radius: gf.radius - 1
    gradient: Gradient { GradientStop { position: 0.0; color: "#1affffff" } GradientStop { position: 1.0; color: "#00ffffff" } }
  }
  Shape {                // light from the top-left
    anchors.fill: parent
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
      strokeColor: "transparent"
      fillGradient: RadialGradient {
        centerX: gf.width * 0.10; centerY: -gf.height * 0.35; centerRadius: Math.max(gf.width, gf.height) * 0.42; focalX: centerX; focalY: centerY
        GradientStop { position: 0.0; color: gf.pal.lightA }
        GradientStop { position: 1.0; color: "#00ffffff" }
      }
      startX: gf.radius; startY: 0
      PathLine { x: gf.width - gf.radius; y: 0 }
      PathArc { x: gf.width; y: gf.radius; radiusX: gf.radius; radiusY: gf.radius; direction: PathArc.Clockwise }
      PathLine { x: gf.width; y: gf.height - gf.radius }
      PathArc { x: gf.width - gf.radius; y: gf.height; radiusX: gf.radius; radiusY: gf.radius; direction: PathArc.Clockwise }
      PathLine { x: gf.radius; y: gf.height }
      PathArc { x: 0; y: gf.height - gf.radius; radiusX: gf.radius; radiusY: gf.radius; direction: PathArc.Clockwise }
      PathLine { x: 0; y: gf.radius }
      PathArc { x: gf.radius; y: 0; radiusX: gf.radius; radiusY: gf.radius; direction: PathArc.Clockwise }
    }
  }
  Shape {                // the edge ring: outer minus inner, gradient from the top-left
    anchors.fill: parent
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
      fillRule: ShapePath.OddEvenFill
      strokeColor: "transparent"
      fillGradient: LinearGradient {
        // the light comes from the top-left whatever the shape: along the long side for a row, along the long side for a column
        x1: 0; y1: 0
        x2: (gf.tone === "family" || gf.tone === "frost" || gf.tone === "wave") ? 0 : (gf.width >= gf.height ? gf.width * 0.42 : gf.width * 1.7)
        y2: (gf.tone === "family" || gf.tone === "frost" || gf.tone === "wave") ? gf.height * (gf.width >= gf.height ? 0.9 : 0.25) : (gf.width >= gf.height ? gf.height * 1.7 : gf.height * 0.42)
        GradientStop { position: 0.0; color: gf.pal.edge }
        GradientStop { position: 0.45; color: gf.pal.edge2 }
        GradientStop { position: 1.0; color: "#08ffffff" }
      }
      startX: gf.radius; startY: 0
      PathLine { x: gf.width - gf.radius; y: 0 }
      PathArc { x: gf.width; y: gf.radius; radiusX: gf.radius; radiusY: gf.radius; direction: PathArc.Clockwise }
      PathLine { x: gf.width; y: gf.height - gf.radius }
      PathArc { x: gf.width - gf.radius; y: gf.height; radiusX: gf.radius; radiusY: gf.radius; direction: PathArc.Clockwise }
      PathLine { x: gf.radius; y: gf.height }
      PathArc { x: 0; y: gf.height - gf.radius; radiusX: gf.radius; radiusY: gf.radius; direction: PathArc.Clockwise }
      PathLine { x: 0; y: gf.radius }
      PathArc { x: gf.radius; y: 0; radiusX: gf.radius; radiusY: gf.radius; direction: PathArc.Clockwise }
      PathMove { x: gf.radius; y: 1 }
      PathLine { x: gf.width - gf.radius; y: 1 }
      PathArc { x: gf.width - 1; y: gf.radius; radiusX: gf.radius - 1; radiusY: gf.radius - 1; direction: PathArc.Clockwise }
      PathLine { x: gf.width - 1; y: gf.height - gf.radius }
      PathArc { x: gf.width - gf.radius; y: gf.height - 1; radiusX: gf.radius - 1; radiusY: gf.radius - 1; direction: PathArc.Clockwise }
      PathLine { x: gf.radius; y: gf.height - 1 }
      PathArc { x: 1; y: gf.height - gf.radius; radiusX: gf.radius - 1; radiusY: gf.radius - 1; direction: PathArc.Clockwise }
      PathLine { x: 1; y: gf.radius }
      PathArc { x: gf.radius; y: 1; radiusX: gf.radius - 1; radiusY: gf.radius - 1; direction: PathArc.Clockwise }
    }
  }
}
