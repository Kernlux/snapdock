pragma Singleton
// Which screen the user is working on, and where the clicked dock icon is: set by a dock click, read by every card / picker so a panel opens
// on the monitor that was clicked and right above the icon that opened it. Also the cards the user pinned (kept where they put them).
// Plain data - nothing runs here.
import QtQuick
import Quickshell

Singleton {
  property string screenName: ""
  property string edge: "bottom"          // which side of the screen the clicked dock is on
  property var primaryScreen: null        // set by shell.qml: function() -> the name of the primary screen
  property real anchorX: -1               // centre x (screen pixels) of the dock icon that opened the card; -1 = unknown (centre of the screen)
  property bool motion: false             // menus and cards slide out of the dock edge (Settings > Dock motion; needs Animations on, off in Lite mode)
  property string glassVariant: ""        // "" = classic menus; "a" arch, "b" lamp, "c" ring: the three glass looks
  readonly property real slotCX: 24       // glass rows: the centre of the little icon slot, from the row's leading edge
  readonly property real textX: 46        // glass rows: where the label starts
  property real menuW: 232                // the widest a menu / list panel that slides out of a dock may be: set by shell.qml from the dock it comes from (about 1.6 x the dock's thickness, 150 to 180 px)
  readonly property real rowH: 34         // glass rows are taller than classic (28)
  property bool rtl: false                // set by shell.qml: a right-to-left language / layout is on (glass rows mirror)
  property bool glassMenus: false         // Settings > Menus > Look = Glass: every menu and card wears the glass material and the gliding highlight
  property var pinned: ({})               // card id -> { x, y } as fractions 0..1 of the free space on the screen; loaded from settings
  property var saver: null                // set by shell.qml: function(obj) writes the pinned map through the settings helper
  function screen() {
    var sc = Quickshell.screens, want = screenName !== "" ? screenName : (primaryScreen ? primaryScreen() : "")
    for (var i = 0; i < sc.length; i++) if (sc[i].name === want) return sc[i]
    return sc.length ? sc[0] : null
  }
  // accept only a well-formed map: ids are plain words, x/y are numbers in 0..1
  function load(v) {
    var out = {}
    if (v && typeof v === "object") for (var k in v) {
      var p = v[k]
      if (/^[a-z][a-z0-9_-]{0,23}$/.test(k) && p && typeof p.x === "number" && typeof p.y === "number" && isFinite(p.x) && isFinite(p.y))
        out[k] = { x: Math.max(0, Math.min(1, p.x)), y: Math.max(0, Math.min(1, p.y)) }
    }
    pinned = out
  }
  function pin(id, fx, fy) { var o = JSON.parse(JSON.stringify(pinned)); o[id] = { x: fx, y: fy }; pinned = o; if (saver) saver(o) }
  function unpin(id) { var o = JSON.parse(JSON.stringify(pinned)); delete o[id]; pinned = o; if (saver) saver(o) }
}
