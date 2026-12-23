// One small line icon, drawn from an inline SVG so its colour can follow the look (no font, no theme, no image files).
import QtQuick

Image {
  id: g
  property string name: ""
  property color tint: "#ffffff"
  property int px: 20
  readonly property var paths: ({
    wifi: '<path d="M2 9a15 15 0 0 1 20 0M5.5 12.5a10 10 0 0 1 13 0M9 16a5 5 0 0 1 6 0"/><circle cx="12" cy="19.2" r="1.1" fill="currentColor"/>',
    wifioff: '<path d="M2 9a15 15 0 0 1 20 0M5.5 12.5a10 10 0 0 1 13 0M9 16a5 5 0 0 1 6 0M3 3l18 18"/>',
    eth: '<rect x="4" y="5" width="16" height="9" rx="2"/><path d="M8 14v3h8v-3M9 8v3M12 8v3M15 8v3"/>',
    vol: '<path d="M4 9.5v5h3.5L12 18.5v-13L7.5 9.5z" fill="currentColor" stroke="none"/><path d="M15.5 9a4.2 4.2 0 0 1 0 6M18 6.5a8 8 0 0 1 0 11"/>',
    volmute: '<path d="M4 9.5v5h3.5L12 18.5v-13L7.5 9.5z" fill="currentColor" stroke="none"/><path d="M16 9.5l5 5M21 9.5l-5 5"/>',
    bt: '<path d="M7 7.5l10 9-5 4.2V3.3l5 4.2-10 9"/>',
    bat: '<rect x="2.5" y="7.5" width="17" height="9" rx="2.6"/><path d="M21.5 10.5v3"/>',
    power: '<path d="M12 3v8.5"/><path d="M6.6 6.8a8 8 0 1 0 10.8 0"/>',
    grid: '<rect x="3.5" y="3.5" width="7" height="7" rx="2"/><rect x="13.5" y="3.5" width="7" height="7" rx="2"/><rect x="3.5" y="13.5" width="7" height="7" rx="2"/><rect x="13.5" y="13.5" width="7" height="7" rx="2"/>',
    lock: '<rect x="5" y="10.5" width="14" height="9.5" rx="2.5"/><path d="M8 10.5V8a4 4 0 0 1 8 0v2.5"/>',
    moon: '<path d="M20 14.5A8.5 8.5 0 0 1 9.5 4a8.5 8.5 0 1 0 10.5 10.5z"/>',
    restart: '<path d="M4 12a8 8 0 1 0 2.6-5.9M4 4v4.5h4.5"/>',
    exit: '<path d="M10 4H6.5A2.5 2.5 0 0 0 4 6.5v11A2.5 2.5 0 0 0 6.5 20H10M15 8l4 4-4 4M19 12H9"/>',
    fuel: '<path d=\"M4 17a8 8 0 1 1 16 0\"/><path d=\"M12 17l4-5\"/><circle cx=\"12\" cy=\"17\" r=\"1.3\" fill=\"currentColor\"/>',
    calendar: '<rect x=\"3.5\" y=\"5\" width=\"17\" height=\"15\" rx=\"2.5\"/><path d=\"M3.5 10h17M8 3v4M16 3v4\"/>',
    calc: '<rect x=\"5\" y=\"3\" width=\"14\" height=\"18\" rx=\"2.5\"/><path d=\"M8 7.5h8M8.5 12h1M12 12h1M15.5 12h.5M8.5 16h1M12 16h1M15.5 16h.5\"/>',
    notes: '<rect x=\"4.5\" y=\"3.5\" width=\"15\" height=\"17\" rx=\"2.5\"/><path d=\"M8 8.5h8M8 12h8M8 15.5h5\"/>',
    radio: '<rect x=\"3\" y=\"8\" width=\"18\" height=\"11\" rx=\"2.5\"/><circle cx=\"15\" cy=\"13.5\" r=\"2.6\"/><path d=\"M6.5 12h4M6.5 15h4M6 8l12-4.5\"/>',
    tv: '<rect x=\"3\" y=\"5\" width=\"18\" height=\"12\" rx=\"2.5\"/><path d=\"M9 20h6M12 17v3\"/>',
    wallpaper: '<rect x=\"3.5\" y=\"4.5\" width=\"17\" height=\"15\" rx=\"2.5\"/><circle cx=\"9\" cy=\"10\" r=\"1.6\"/><path d=\"M4 17l5-4.5 3.5 3L16 12l4 4\"/>',
    search: '<circle cx=\"10.5\" cy=\"10.5\" r=\"6\"/><path d=\"M15 15l5 5\"/>',
    shot: '<path d=\"M4 9V5.5A1.5 1.5 0 0 1 5.5 4H9M15 4h3.5A1.5 1.5 0 0 1 20 5.5V9M20 15v3.5a1.5 1.5 0 0 1-1.5 1.5H15M9 20H5.5A1.5 1.5 0 0 1 4 18.5V15\"/><circle cx=\"12\" cy=\"12\" r=\"2.8\"/>',
    snap: '<rect x=\"3.5\" y=\"4.5\" width=\"17\" height=\"15\" rx=\"2.5\"/><path d=\"M12 4.5v15M12 12h8.5\"/>',
    mouse: '<rect x=\"6.5\" y=\"3\" width=\"11\" height=\"18\" rx=\"5.5\"/><path d=\"M12 7v4\"/>',
    displays: '<rect x=\"3\" y=\"4.5\" width=\"18\" height=\"11.5\" rx=\"2\"/><path d=\"M8 20h8M12 16v4\"/>',
    settings: '<circle cx=\"12\" cy=\"12\" r=\"3\"/><path d=\"M12 3v3M12 18v3M3 12h3M18 12h3M5.6 5.6l2.1 2.1M16.3 16.3l2.1 2.1M18.4 5.6l-2.1 2.1M7.7 16.3l-2.1 2.1\"/>',
    clock: '<circle cx=\"12\" cy=\"12\" r=\"8.5\"/><path d=\"M12 7.5V12l3 2\"/>'
  })
  function hex(c) { return "#" + [c.r, c.g, c.b].map(function(v) { return ("0" + Math.round(v * 255).toString(16)).slice(-2) }).join("") }
  readonly property string svg: {
    var p = paths[name]
    if (!p) return ""
    var h = hex(tint)
    return "data:image/svg+xml;utf8," + encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 24 24" fill="none" stroke="' + h +
      '" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">' + p.replace(/currentColor/g, h) + '</svg>')
  }
  width: px; height: px
  sourceSize: Qt.size(48, 48)
  source: svg
  opacity: tint.a
  smooth: true; mipmap: true
  asynchronous: false
  cache: true
}
