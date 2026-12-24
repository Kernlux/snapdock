// The dock lens: ONE continuous magnifier driven by the pointer, with one easing loop for the whole dock.
//
// Technique after Animated Dock by Davedes83 (github.com/Davedes83/animated-dock, MIT): a Gaussian falloff of each icon's
// distance to the pointer, a single per-frame easing loop instead of per-icon animations, and a layout anchored under the pointer.
// This file is our own code written for SnapDock; nothing is copied from, installed from or bundled with that project.
//
//   scale_i = 1 + zoom * exp(-d_i^2 / (2 sigma^2)),   d_i = |centre_i - pointer|,   sigma = reach / 3  (reach = 3.8 icon slots)
//             (a boost under 1.5 % of its peak is clamped to nothing, so the lens has a finite reach)
//   layout  : the row is re-laid out with every icon at its scaled width. Each side of the pointer gives back its own extra width out
//             of its own gaps (mostly the far ones, a pixel or three each), so both ends of the dock and the point under the
//             pointer stay put while the icons near the pointer spread apart. The bar never grows.
//   easing  : cur += (target - cur) * k each frame (k = 0.3 at 60 Hz, corrected for the real frame time so the feel is the same at
//             50, 60 or 144 Hz). The loop runs ONLY while something still moves, then parks itself: an idle dock runs nothing.
//
// Each icon only applies a Translate + Scale transform (GPU); no layout property changes per frame.
import QtQuick

Item {
  id: lens
  visible: false
  property Item ref: null                  // coordinate space: the dock face. Cells' centres and the pointer are in it.
  property Item row: null                  // the Row whose visible children are the cells
  property real pointerX: -100000          // x in `ref`; < -9999 = pointer not on this dock
  property real zoom: 0                    // 0 = off; 0.2 / 0.4 / 0.6 => peak scale 1.2 / 1.4 / 1.6
  property real size: 60                   // icon size in px (sets the reach)
  property real reachSlots: 3.8            // lens half-width in icon slots (sigma = reach / 3: about 4 neighbours each side feel it)
  property real k: 0.3
  property real eps: 0.0006
  readonly property real slot: size * 1.2
  readonly property bool active: zoom > 0

  property var scales: []                  // current scale per cell
  property var shifts: []                  // current x shift per cell
  property int version: 0                  // bumps when the cell list is rebuilt (cells re-read their index)
  property bool moving: false
  signal relaid()                          // the dock changed its layout while the pointer was on it and the lens has re-read it: the dock re-reads the pointer

  // THE DOCK DOES RE-FLOW WHILE IT IS HOVERED: a window opens or closes (an icon appears or goes), the row shrinks its icons to fit the screen, a badge or the
  // weather changes a tile's width. The lens works from a snapshot of the resting layout, so a snapshot that is out of date moves every icon by the wrong
  // amount (icons drawn on top of each other, the dock "going left and right on its own", the ends out of reach). So the snapshot is re-read as soon as the live layout
  // differs from it: at once when the row's width or children change (after a short settle), and by a cheap check at most every 120 ms while the pointer moves.
  property double _lastCheck: 0
  function layoutChanged() {
    var kids = row ? row.children : [], k = 0
    for (var i = 0; i < kids.length; i++) {
      var it = kids[i]
      if (!it.visible || it.width <= 0) continue
      if (k >= _cells.length || _cells[k] !== it || Math.abs(it.width - _w0[k]) > 0.5 || Math.abs(restX(it) - _c0[k]) > 0.75) return true
      k++
    }
    return k !== _cells.length
  }
  function resnap() {
    if (_c0.length === 0 || pointerX < -9999 || !active) return
    snapshot()
    var t = compute(pointerX); _ts = t.s; _tx = t.x; wake(); relaid()
  }
  Timer { id: settleT; interval: 90; onTriggered: lens.resnap() }
  Connections {
    target: lens.row
    function onWidthChanged() { if (lens._c0.length) settleT.restart() }
    function onChildrenChanged() { if (lens._c0.length) settleT.restart() }
  }

  property var _cells: []
  property var _ts: []
  property var _tx: []
  property var _c0: []                     // resting centres in `ref`
  property var _w0: []
  property var _gap: []                    // resting gap after each cell

  function indexOf(item) { return _cells.indexOf(item) }
  function sOf(i) { return i >= 0 && i < scales.length ? scales[i] : 1 }
  function xOf(i) { return i >= 0 && i < shifts.length ? shifts[i] : 0 }

  // Where a cell RESTS (its layout slot), in `ref`. Never mapToItem(the cell): a separator or tile that carries its own sideways shift would report
  // the shifted place, and a snapshot taken while the lens is working would then be wrong.
  function restX(it) { return row.mapToItem(ref, it.x + it.width / 2, 0).x }

  // Read the resting geometry. Done once when the pointer arrives; the dock does not re-flow while it is hovered.
  function snapshot() {
    var kids = row ? row.children : [], cs = [], c = [], w = []
    for (var i = 0; i < kids.length; i++) {
      var it = kids[i]
      if (!it.visible || it.width <= 0) continue          // Repeater objects themselves are 0 wide: skipped
      cs.push(it); c.push(restX(it)); w.push(it.width)
    }
    var g = []
    for (var j = 0; j < cs.length; j++) g.push(j + 1 < cs.length ? (c[j + 1] - c[j]) - (w[j] + w[j + 1]) / 2 : 0)
    _cells = cs; _c0 = c; _w0 = w; _gap = g
    var a = [], b = []
    for (var q = 0; q < cs.length; q++) { a.push(1); b.push(0) }
    scales = a; shifts = b; _ts = a; _tx = b
    version++
  }

  // targets for a pointer x
  function compute(px) {
    var n = _c0.length, s = new Array(n), x = new Array(n), i
    var sigma = slot * reachSlots / 3
    for (i = 0; i < n; i++) {
      var d = c0d(i, px)
      var g = Math.exp(-(d * d) / (2 * sigma * sigma))
      s[i] = g > 0.015 ? 1 + zoom * g : 1
    }
    // Layout. Magnified icons are wider, so the row would grow past the bar. It must not, and the dock point under the pointer must
    // stay under the pointer. Both hold if EACH SIDE OF THE POINTER GIVES BACK ITS OWN EXTRA WIDTH out of its own resting gaps:
    //   extraL = how much wider the content LEFT of the pointer became, extraR the same on the right
    //   the gaps on the left shrink by extraL in total, the gaps on the right by extraR; the weights favour gaps far from the
    //   pointer, so near the pointer the icons spread apart and far away the gaps tighten by a pixel or three.
    // Everything is split by the FRACTION of it that lies left of the pointer (an icon or a gap under the pointer belongs to both
    // sides in proportion), so nothing jumps when the pointer crosses from an icon into a gap and back.
    // A side with no gaps to give from (the pointer is on the first or last icon) hands its extra to the other side, so the ends of
    // the bar still do not move; the point under the pointer then drifts by at most that shortfall.
    var fl = function(lo, hi) { return hi <= lo ? 0 : Math.max(0, Math.min(1, (px - lo) / (hi - lo))) }
    var extraL = 0, extraR = 0, w, f
    for (i = 0; i < n; i++) {
      w = _w0[i] * (s[i] - 1); f = fl(_c0[i] - _w0[i] / 2, _c0[i] + _w0[i] / 2)
      extraL += w * f; extraR += w * (1 - f)
    }
    var m = Math.max(0, n - 1), comp = new Array(m), wtL = new Array(m), wtR = new Array(m), capL = new Array(m), capR = new Array(m)
    var sumL = 0, sumR = 0
    for (i = 0; i < m; i++) {
      var gi = zoom > 0 ? Math.max(s[i] - 1, s[i + 1] - 1) / zoom : 0
      var wgt = Math.max(0.02, 1 - gi), cp = Math.max(0, _gap[i] - 1.5)
      f = fl(_c0[i] + _w0[i] / 2, _c0[i + 1] - _w0[i + 1] / 2)
      wtL[i] = wgt * f; wtR[i] = wgt * (1 - f); capL[i] = cp * f; capR[i] = cp * (1 - f); sumL += capL[i]; sumR += capR[i]
    }
    var gL = Math.min(extraL, sumL), gR = Math.min(extraR, sumR)
    if (extraL > sumL) gR = Math.min(extraR + (extraL - sumL), sumR)
    if (extraR > sumR) gL = Math.min(extraL + (extraR - sumR), sumL)
    var cL = new Array(m), cR = new Array(m)
    for (i = 0; i < m; i++) { cL[i] = 0; cR[i] = 0 }
    shareOut(cL, wtL, capL, 0, m - 1, gL)
    shareOut(cR, wtR, capR, 0, m - 1, gR)
    for (i = 0; i < m; i++) comp[i] = cL[i] + cR[i]
    var nc = new Array(n)
    nc[0] = _c0[0] - _w0[0] / 2 + (_w0[0] * s[0]) / 2
    for (i = 1; i < n; i++) nc[i] = nc[i - 1] + (_w0[i - 1] * s[i - 1] + _w0[i] * s[i]) / 2 + _gap[i - 1] - comp[i - 1]
    for (i = 0; i < n; i++) x[i] = nc[i] - _c0[i]
    return { s: s, x: x }
  }
  function c0d(i, px) { return Math.abs(_c0[i] - px) }
  // distribute `want` px over gaps from..to: comp[i] = min(cap[i], lambda * wt[i]), lambda found by bisection so the sum is want
  function shareOut(comp, wt, cap, from, to, want) {
    if (to < from || want <= 0) return
    var capSum = 0, i
    for (i = from; i <= to; i++) capSum += cap[i]
    var target = Math.min(want, capSum), lo = 0, hi = 1000
    for (var it = 0; it < 40; it++) {
      var lam = (lo + hi) / 2, tot = 0
      for (i = from; i <= to; i++) tot += Math.min(cap[i], lam * wt[i])
      if (tot < target) lo = lam; else hi = lam
    }
    for (i = from; i <= to; i++) comp[i] = Math.min(cap[i], hi * wt[i])
  }
  // where the resting point px is drawn in the scaled layout (nc = new centres, s = scales)
  function pointerMap(px, s, nc) {
    var n = _c0.length, i
    if (px <= _c0[0] - _w0[0] / 2) return nc[0] - (_w0[0] * s[0]) / 2 - (_c0[0] - _w0[0] / 2 - px)
    for (i = 0; i < n; i++) {
      var l = _c0[i] - _w0[i] / 2, r = _c0[i] + _w0[i] / 2
      if (px >= l && px <= r) return nc[i] + (px - _c0[i]) * s[i]
      if (i + 1 < n) {
        var l2 = _c0[i + 1] - _w0[i + 1] / 2
        if (px > r && px < l2) { var f = (px - r) / (l2 - r); var nr = nc[i] + (_w0[i] * s[i]) / 2, nl = nc[i + 1] - (_w0[i + 1] * s[i + 1]) / 2; return nr + f * (nl - nr) }
      }
    }
    return nc[n - 1] + (_w0[n - 1] * s[n - 1]) / 2 + (px - (_c0[n - 1] + _w0[n - 1] / 2))
  }

  function ones(n, v) { var a = new Array(n); for (var i = 0; i < n; i++) a[i] = v; return a }

  onPointerXChanged: {
    if (!active) return
    if (pointerX < -9999) {                                  // pointer left: every target back to rest, ease there, park
      if (_c0.length) { _ts = ones(_c0.length, 1); _tx = ones(_c0.length, 0); wake() }
      return
    }
    if (_c0.length === 0) snapshot()
    else { var now = Date.now(); if (now - _lastCheck > 120) { _lastCheck = now; if (layoutChanged()) { snapshot(); settleT.restart() } } }
    var t = compute(pointerX); _ts = t.s; _tx = t.x; wake()
  }
  onZoomChanged: { if (!active) reset() }
  function reset() {
    var n = _cells.length
    scales = ones(n, 1); shifts = ones(n, 0); _ts = ones(n, 1); _tx = ones(n, 0); moving = false; frame.running = false
    _cells = []; _c0 = []; _w0 = []; _gap = []; version++
  }
  function wake() { if (!frame.running) { frame.running = true; moving = true } }

  FrameAnimation {
    id: frame
    running: false
    onTriggered: {
      var dt = frameTime > 0 && frameTime < 0.2 ? frameTime : 1 / 60
      var kk = 1 - Math.pow(1 - lens.k, dt * 60)
      var n = lens.scales.length, s = new Array(n), x = new Array(n), md = 0
      for (var i = 0; i < n; i++) {
        var ts = lens._ts[i] === undefined ? 1 : lens._ts[i], tx = lens._tx[i] === undefined ? 0 : lens._tx[i]
        var ns = lens.scales[i] + (ts - lens.scales[i]) * kk, nx = lens.shifts[i] + (tx - lens.shifts[i]) * kk
        var ds = Math.abs(ns - lens.scales[i]), dx = Math.abs(nx - lens.shifts[i]) / 40
        if (ds > md) md = ds
        if (dx > md) md = dx
        s[i] = ns; x[i] = nx
      }
      if (md < lens.eps) {                                   // arrived: land exactly on the targets and stop the loop
        for (var j = 0; j < n; j++) { s[j] = lens._ts[j] === undefined ? 1 : lens._ts[j]; x[j] = lens._tx[j] === undefined ? 0 : lens._tx[j] }
        lens.scales = s; lens.shifts = x; lens.moving = false; frame.running = false
        if (lens.pointerX < -9999) { lens._cells = []; lens._c0 = []; lens.version++ }   // pointer gone: next arrival re-reads the layout
        return
      }
      lens.scales = s; lens.shifts = x
    }
  }
}
