.pragma library
// SnapDock snap engine: pure functions, no Quickshell, no Hyprland. Used by the dock (QML) and unit-tested with node.
//
// A monitor is the object `hyprctl monitors -j` gives, trimmed to what matters:
//   { name, x, y, width, height, scale, transform, reserved: [left, top, right, bottom] }
//   x,y         logical position in the global layout
//   width,height  the MODE in physical pixels, BEFORE rotation (a portrait panel is 1920x1080 with transform 1 or 3)
//   scale       fractional scale (1, 1.25, 1.5 ...)
//   transform   0 normal, 1 90deg, 2 180deg, 3 270deg, 4-7 the flipped versions (odd = sideways)
//   reserved    logical pixels bars/docks keep for themselves
// Everything here works in LOGICAL pixels, which is what window geometry uses.

function sideways(tr) { return tr === 1 || tr === 3 || tr === 5 || tr === 7 }

// logical size of a monitor after rotation and scale
function logicalSize(m) {
  var w = sideways(m.transform) ? m.height : m.width
  var h = sideways(m.transform) ? m.width : m.height
  var s = m.scale > 0 ? m.scale : 1
  return { w: Math.round(w / s), h: Math.round(h / s) }
}

function rectOf(m) { var s = logicalSize(m); return { x: m.x, y: m.y, w: s.w, h: s.h } }

// the area a window may use: the monitor minus what bars/docks reserve
function usable(m) {
  var r = rectOf(m), v = m.reserved || [0, 0, 0, 0]
  return { x: r.x + v[0], y: r.y + v[1], w: r.w - v[0] - v[2], h: r.h - v[1] - v[3] }
}

function shape(m) { var s = logicalSize(m); return s.h > s.w ? "portrait" : "landscape" }

// Which monitor does a window belong to? By the window's CENTRE; a centre outside every monitor (a window dragged half
// off-screen) goes to the nearest monitor edge. Never by index order and never by "first monitor".
function pickMonitor(mons, cx, cy) {
  var best = null, bd = 1e18
  for (var i = 0; i < mons.length; i++) {
    var r = rectOf(mons[i])
    var dx = cx < r.x ? r.x - cx : (cx >= r.x + r.w ? cx - (r.x + r.w - 1) : 0)
    var dy = cy < r.y ? r.y - cy : (cy >= r.y + r.h ? cy - (r.y + r.h - 1) : 0)
    var d = dx * dx + dy * dy
    if (d < bd) { bd = d; best = mons[i] }
  }
  return best
}

function monitorOfWindow(mons, win) {
  if (win && win.at && win.size) return pickMonitor(mons, win.at[0] + win.size[0] / 2, win.at[1] + win.size[1] / 2)
  return mons.length ? mons[0] : null
}

// n equal slices of [a, a+len) with shared integer edges: neighbours touch exactly, nothing overlaps, nothing is lost to rounding
function edge(a, len, k, n) { return a + Math.round(len * k / n) }
function slice(a, len, k, n) { var e0 = edge(a, len, k, n), e1 = edge(a, len, k + 1, n); return [e0, e1 - e0] }

// zone ids -> [colFrom, colTo, rowFrom, rowTo] on a grid of (cols x rows); one grid per zone family
var GRIDS = {
  left:   [0, 1, 2, 0, 1, 1],   // [c0,c1,cols, r0,r1,rows]
  right:  [1, 2, 2, 0, 1, 1],
  top:    [0, 1, 1, 0, 1, 2],
  bottom: [0, 1, 1, 1, 2, 2],
  tl:     [0, 1, 2, 0, 1, 2],
  tr:     [1, 2, 2, 0, 1, 2],
  bl:     [0, 1, 2, 1, 2, 2],
  br:     [1, 2, 2, 1, 2, 2],
  // thirds follow the LONG side: columns on a landscape screen, rows on a portrait one
  third1: "third", third2: "third", third3: "third",
  twothirdsA: "twothirds", twothirdsB: "twothirds"
}

function gridRect(u, g) {
  var xs = slice(u.x, u.w, g[0], g[2]), xe = slice(u.x, u.w, g[1] - 1, g[2])
  var ys = slice(u.y, u.h, g[3], g[5]), ye = slice(u.y, u.h, g[4] - 1, g[5])
  return { x: xs[0], y: ys[0], w: xe[0] + xe[1] - xs[0], h: ye[0] + ye[1] - ys[0] }
}

// The rectangle for a named zone on a monitor. "max" / "full" are not rectangles (they are compositor states): they return the
// usable area so callers can still draw a preview.
function zoneRect(m, zone) {
  var u = usable(m), land = shape(m) === "landscape"
  if (zone === "max" || zone === "full" || zone === "maximize") return { x: u.x, y: u.y, w: u.w, h: u.h }
  var g = GRIDS[zone]
  if (g === "third") {
    var k = zone === "third1" ? 0 : zone === "third2" ? 1 : 2
    return land ? gridRect(u, [k, k + 1, 3, 0, 1, 1]) : gridRect(u, [0, 1, 1, k, k + 1, 3])
  }
  if (g === "twothirds") {
    var first = zone === "twothirdsA"
    if (land) return first ? gridRect(u, [0, 2, 3, 0, 1, 1]) : gridRect(u, [1, 3, 3, 0, 1, 1])
    return first ? gridRect(u, [0, 1, 1, 0, 2, 3]) : gridRect(u, [0, 1, 1, 1, 3, 3])
  }
  if (!g) return null
  return gridRect(u, g)
}

var ZONES = ["left", "right", "top", "bottom", "tl", "tr", "bl", "br", "third1", "third2", "third3", "twothirdsA", "twothirdsB"]

// Layout presets offered by the pickers, per screen shape. Each zone is NORMALISED [x, y, w, h] inside the usable area.
// Landscape: side-by-side first. Portrait: stacked first, and the "bottom row of two".
function layouts(m) {
  var land = shape(m) === "landscape"
  if (land) return [
    { id: "halves",    name: "Halves",       z: [[0, 0, .5, 1], [.5, 0, .5, 1]] },
    { id: "wideside",  name: "Wide + side",  z: [[0, 0, 2/3, 1], [2/3, 0, 1/3, 1]] },
    { id: "sidewide",  name: "Side + wide",  z: [[0, 0, 1/3, 1], [1/3, 0, 2/3, 1]] },
    { id: "thirds",    name: "Thirds",       z: [[0, 0, 1/3, 1], [1/3, 0, 1/3, 1], [2/3, 0, 1/3, 1]] },
    { id: "mainstack", name: "Main + stack", z: [[0, 0, .5, 1], [.5, 0, .5, .5], [.5, .5, .5, .5]] },
    { id: "quarters",  name: "Quarters",     z: [[0, 0, .5, .5], [.5, 0, .5, .5], [0, .5, .5, .5], [.5, .5, .5, .5]] },
    { id: "rows",      name: "Top + bottom", z: [[0, 0, 1, .5], [0, .5, 1, .5]] },
    { id: "full",      name: "Full",         z: [[0, 0, 1, 1]] }
  ]
  return [
    { id: "rows",      name: "Top + bottom",   z: [[0, 0, 1, .5], [0, .5, 1, .5]] },
    { id: "thirds",    name: "Thirds",         z: [[0, 0, 1, 1/3], [0, 1/3, 1, 1/3], [0, 2/3, 1, 1/3]] },
    { id: "topbottom2", name: "Top + 2 below", z: [[0, 0, 1, .5], [0, .5, .5, .5], [.5, .5, .5, .5]] },
    { id: "bottom2top", name: "2 above + bottom", z: [[0, 0, .5, .5], [.5, 0, .5, .5], [0, .5, 1, .5]] },
    { id: "tallshort", name: "Tall + short",   z: [[0, 0, 1, 2/3], [0, 2/3, 1, 1/3]] },
    { id: "quarters",  name: "Quarters",       z: [[0, 0, .5, .5], [.5, 0, .5, .5], [0, .5, .5, .5], [.5, .5, .5, .5]] },
    { id: "halves",    name: "Side by side",   z: [[0, 0, .5, 1], [.5, 0, .5, 1]] },
    { id: "full",      name: "Full",           z: [[0, 0, 1, 1]] }
  ]
}

// normalised zone -> pixel rect inside a monitor's usable area, with shared integer edges
function normRect(m, z) {
  var u = usable(m)
  var x0 = u.x + Math.round(u.w * z[0]), x1 = u.x + Math.round(u.w * (z[0] + z[2]))
  var y0 = u.y + Math.round(u.h * z[1]), y1 = u.y + Math.round(u.h * (z[1] + z[3]))
  return { x: x0, y: y0, w: x1 - x0, h: y1 - y0 }
}

// Drag-to-edge: where is the pointer, and what would releasing here do?  Thresholds are in logical px from the MONITOR edge.
//   top edge (middle)  -> "max"      top-left / top-right corner -> tl / tr      bottom corners -> bl / br
//   left / right edge  -> left / right (landscape) or left / right too on portrait (side by side)
//   bottom edge (middle) on a PORTRAIT screen -> "bottom" (the bottom half); on landscape -> nothing (the dock lives there)
function edgeZone(m, px, py, edgePx, cornerPx) {
  var r = rectOf(m)
  if (px < r.x || py < r.y || px >= r.x + r.w || py >= r.y + r.h) return null
  var dl = px - r.x, dr = r.x + r.w - 1 - px, dt = py - r.y, db = r.y + r.h - 1 - py
  var nl = dl <= edgePx, nr = dr <= edgePx, nt = dt <= edgePx, nb = db <= edgePx
  var cl = dl <= cornerPx, cr = dr <= cornerPx, ct = dt <= cornerPx, cb = db <= cornerPx
  if ((nt && cl) || (nl && ct)) return "tl"
  if ((nt && cr) || (nr && ct)) return "tr"
  if ((nb && cl) || (nl && cb)) return "bl"
  if ((nb && cr) || (nr && cb)) return "br"
  if (nt) return "max"
  if (nl) return "left"
  if (nr) return "right"
  if (nb && shape(m) === "portrait") return "bottom"
  return null
}

// every zone a monitor offers, with its rect: used for previews and by the tests as one source of truth
function allZones(m) {
  var out = {}
  for (var i = 0; i < ZONES.length; i++) out[ZONES[i]] = zoneRect(m, ZONES[i])
  return out
}

function describe(m) {
  var s = logicalSize(m), u = usable(m)
  return m.name + " " + s.w + "x" + s.h + " " + shape(m) + " usable " + u.x + "," + u.y + " " + u.w + "x" + u.h
}

// ---------------------------------------------------------------------------------------------------------------------------
// The drag-time layout picker (Windows-11 style): a dark panel that drops from the top-centre of the monitor under the pointer,
// one thumbnail per layout, each zone of a thumbnail is a drop target. All maths here; the QML only draws it.
//   pickerGeom(m)      -> { x, y, w, h, cols, rows, items: [{ id, name, x, y, w, h, zones: [{ x, y, w, h, norm }] }] }  (global px)
//   pickerHit(g, x, y) -> { li, id, spot, norm } | null     the zone under the pointer (nearest zone inside a thumbnail)
//   pickerOver(g, x, y, margin) -> bool                     pointer is inside the panel (plus a margin)
function pickerGeom(m) {
  var L = layouts(m), land = shape(m) === "landscape", r = rectOf(m)
  var tw = land ? 84 : 48, th = land ? 52 : 82, gap = 10, pad = 12, top = 8
  var cols = Math.max(1, Math.min(L.length, Math.floor((r.w * 0.8 - 2 * pad + gap) / (tw + gap))))
  var rows = Math.ceil(L.length / cols)
  var w = cols * tw + (cols - 1) * gap + 2 * pad, h = rows * th + (rows - 1) * gap + 2 * pad
  var x = r.x + Math.round((r.w - w) / 2), y = r.y + top
  var items = []
  for (var i = 0; i < L.length; i++) {
    var c = i % cols, rw = Math.floor(i / cols)
    var ix = x + pad + c * (tw + gap), iy = y + pad + rw * (th + gap)
    var zs = []
    for (var k = 0; k < L[i].z.length; k++) {
      var z = L[i].z[k]
      var x0 = ix + 2 + Math.round(z[0] * (tw - 4)), x1 = ix + 2 + Math.round((z[0] + z[2]) * (tw - 4))
      var y0 = iy + 2 + Math.round(z[1] * (th - 4)), y1 = iy + 2 + Math.round((z[1] + z[3]) * (th - 4))
      zs.push({ x: x0, y: y0, w: x1 - x0, h: y1 - y0, norm: z })
    }
    items.push({ id: L[i].id, name: L[i].name, x: ix, y: iy, w: tw, h: th, zones: zs })
  }
  return { x: x, y: y, w: w, h: h, cols: cols, rows: rows, items: items }
}
function pickerOver(g, px, py, margin) {
  margin = margin || 0
  return px >= g.x - margin && px < g.x + g.w + margin && py >= g.y - margin && py < g.y + g.h + margin
}
function pickerHit(g, px, py) {
  for (var i = 0; i < g.items.length; i++) {
    var it = g.items[i]
    // inside the thumbnail's cell (a few px of slack so the thin gaps between zones are not dead)
    if (px < it.x - 3 || px >= it.x + it.w + 3 || py < it.y - 3 || py >= it.y + it.h + 3) continue
    var best = -1, bd = 1e9
    for (var k = 0; k < it.zones.length; k++) {
      var z = it.zones[k]
      var dx = px < z.x ? z.x - px : (px >= z.x + z.w ? px - (z.x + z.w - 1) : 0)
      var dy = py < z.y ? z.y - py : (py >= z.y + z.h ? py - (z.y + z.h - 1) : 0)
      var d = dx * dx + dy * dy
      if (d < bd) { bd = d; best = k }
    }
    if (best >= 0) return { li: i, id: it.id, spot: best, norm: it.zones[best].norm }
  }
  return null
}
