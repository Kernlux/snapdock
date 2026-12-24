// SnapDock 4.0 - Phase 3 widgets on the Phase 2 core. Event-driven window model over Hyprland IPC
// (no polling, no hyprctl subprocesses in the hot path), window controls + snap
// zones driven with live hl.dsp dispatches (never a full reload), canonical app
// identity, favorites/pins + web shortcuts, focus mode, animation off-switch.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

ShellRoot {
  id: root
  readonly property string home: Quickshell.env("HOME")
  readonly property string cfgDir: (Quickshell.env("XDG_CONFIG_HOME") || home + "/.config") + "/snapdock"
  readonly property string bin: Quickshell.env("SNAPDOCK_BIN") || (ownBin + "/sd-settings")
  property var pins: []
  property int iconSize: 48
  property bool identifyOn: false          // Settings > Displays > Identify: a number on every screen for a moment
  property bool animations: true
  // ---- light mode (old / weak computers) ----
  // setting lite = auto | on | off. In auto the dock asks `sd-hw probe` ONCE at start (read-only, no network).
  // Lite: no animations, flat icons only, no clock/weather/fuel polling until their card opens, no extra layers.
  property string liteSetting: "auto"
  property var hw: null
  readonly property bool lite: liteSetting === "on" || (liteSetting !== "off" && hw !== null && hw.lite_recommended === true)
  readonly property string liteWhy: liteSetting === "on" ? "switched on in Settings" : (hw && hw.lite_recommended ? hw.lite_reasons.join("; ") : "")
  readonly property bool voiceOk: hw !== null && hw.voice_ok === true
  readonly property bool fx: animations && !lite
  Binding { target: Where; property: "motion"; value: root.fx && root.menus === "slide" }
  // the width every dock-sourced menu / list panel may have: about 1.6 x the thickness of the dock it comes from (see `menuW` in the dock window)
  function menuWOf(name) { for (var i = 0; i < root.dockWins.length; i++) if (root.dockWins[i].modelData.name === name) return root.dockWins[i].menuW; return root.dockWins.length ? root.dockWins[0].menuW : 180 }
  Binding { target: Where; property: "menuW"; value: root.menuWOf(Where.screenName) }
  Binding { target: Tr; property: "code"; value: Tr.pick(root.language, Quickshell.env("LC_ALL") || Quickshell.env("LC_MESSAGES") || Quickshell.env("LANG") || "") }
  Binding { target: Where; property: "glassMenus"; value: root.menuStyle !== "classic" }
  Binding { target: Where; property: "glassVariant"; value: root.menuStyle === "glassA" ? "a" : root.menuStyle === "glassB" ? "b" : root.menuStyle === "glassC" ? "c" : "" }
  // the dock wave: icons lift and settle like a wave following the cursor. Off in light mode and when animations are off.
  // ---- update count for the Omarchy Store icon. ONE unprivileged, read-only check (bin/sd-updates: `checkupdates`, plus `yay|paru -Qua` if installed).
  // It never installs, never opens a terminal, never uses root. Off in Light mode and by the Settings switch. No badge on any failure.
  property bool updatesBadge: true
  property int updatesHours: 6
  property int updatesCount: 0
  readonly property bool updatesOn: updatesBadge && !lite && settingsLoaded
  readonly property string storeId: canon("com.omarchystore.Store")
  function badgeFor(item) { return (updatesOn && updatesCount > 0 && item && item.id === storeId) ? (updatesCount > 99 ? "99+" : String(updatesCount)) : "" }
  property string waveMode: "normal"      // off | subtle | normal | strong (Settings)
  // lens strength: peak icon scale 1.2 / 1.4 / 1.6 (zoom 0.2 / 0.4 / 0.6). 0 = off. Off automatically in Light mode / Animations off.
  readonly property real lensZoom: !fx ? 0 : ({ subtle: 0.2, normal: 0.4, strong: 0.6 })[waveMode] || 0
  readonly property real waveAmp: lensZoom
  property bool snapPickerOn: true            // the layout panel when dragging a window to the top edge (Settings)
  property bool snapAssist: true              // after a snap, offer the other windows for the empty spots (Settings)
  property string language: "auto"          // auto = the computer's language, or one of SnapDock's own list (see Tr.codes); English where a text has no translation
  property string menuStyle: "classic"      // classic | glassA | glassB | glassC: the material of every menu and card (and the gliding highlight in their rows)
  property string menus: "off"              // menus / cards: off | slide (they slide out of the dock edge, away from the screen edge)
  property string dockStyle: "classic"      // classic | glassA | glassB | glassC | glassD: what lights the focused / hovered app in the dock (Settings > Dock look)
  readonly property string glideMode: dockStyle !== "classic" ? "tab" : glide   // a glass dock look needs the gliding pill machinery
  readonly property string glassEff: dockStyle !== "classic" && glass === "off" ? (dockStyle === "wave" ? "wave" : dockStyle === "neon" ? "family" : "frost") : glass   // the glass looks come with the glass bar surface
  property string glide: "off"              // gliding pills behind the focused app and under the pointer: off | tab | plate (Settings: Dock motion)
  property string expand: "off"             // the expand handle on the dock's inner edge: off | on (Settings: Dock motion)
  property bool dockExpanded: false         // the dock shows the names of its items (grown away from the screen edge)
  readonly property bool expandOn: expand === "on"
  property bool rtlForce: false             // QA only: lay the handle out as a right-to-left language does
  readonly property bool rtl: rtlForce || Tr.rtl || Qt.application.layoutDirection === Qt.RightToLeft
  onRtlChanged: Where.rtl = root.rtl
  // the name shown beside an icon while the dock is expanded: the app's own name, else the last part of its id ("org.gnome.TextEditor" -> "TextEditor")
  function niceName(it) { var n = (it && it.name) || ""; if (n) return n; var id = (it && it.id) || ""; var k = id.split("."); var s = k[k.length - 1] || id; return s.charAt(0).toUpperCase() + s.slice(1) }
  function toggleExpanded() { settingsCmd(["set", "dockExpanded", dockExpanded ? "false" : "true"]) }
  property string glass: "off"              // dock material: off (our usual finish) | cobalt | smoke (Settings: Dock material)
  property bool marqueeGlow: true           // the soft breathing light behind the Marquee Socials icon (Settings: Marquee glow)
  property bool sendFollow: true            // Ctrl+Super+Shift+N sends the window AND goes with it (like Omarchy's Super+Shift+N); false = it goes alone
  property bool snapKeys: true               // Ctrl+Alt+digit / M / N / B snap keys, registered at runtime (hyprctl eval hl.bind), never written to a file
  property bool winControls: true           // the per-window control pill + drag-to-edge (Settings: Window controls)     // every decorative animation asks this one flag
  property var focusMode: []        // canonical app ids; [] = show everything (full strip)
  property var webShortcuts: []     // [{id,name,url,icon}]
  property var zones: ({})          // { monitorName: [{x,y,w,h} normalized] }
  property var dockStates: ({})     // { monitorName: {visible: bool} } - per-monitor dock state
  property bool clock24h: false
  readonly property var clockFaces: [ { id: "neon", name: "Neon" }, { id: "flip", name: "Flip" }, { id: "digital", name: "Digital" }, { id: "analog", name: "Analog" }, { id: "minimal", name: "Minimal" }, { id: "classic", name: "Classic" }, { id: "aqua", name: "Aqua" }, { id: "crystal", name: "Crystal" }, { id: "ring", name: "Glass ring" } ]
  function clockFaceName(id) { for (var i = 0; i < clockFaces.length; i++) if (clockFaces[i].id === id) return clockFaces[i].name; return id }
  function lookName(id) { var m = ({ classic: "Classic", glassA: "Glass A", glassB: "Glass B", glassC: "Glass C", glassD: "Glass D", wave: "WAVE", neon: "Neon ring" }); return m[id] || "" }
  // The one-time "New dock looks" card after an update: shown once (the flag is saved the moment it opens), only when bin/snapdock run set SNAPDOCK_NOTICE (the real service), never in a test tree.
  function noticeScreenName() { var sc = Quickshell.screens; for (var i = 0; i < sc.length; i++) if (screenOn(sc[i])) return sc[i].name; return primaryName() }
  function maybeShowLooksNotice() {
    if (!settingsLoaded || settingsRaw.looksNoticeSeen === true) return
    if (Quickshell.env("SNAPDOCK_NOTICE") !== "1") return
    settingsCmd(["set", "looksNoticeSeen", "true"])
    looksCard.notice = true
    toggleCard("looks", noticeScreenName())
    log("looks notice shown")
  }
  Timer { interval: 12000; running: true; repeat: false; onTriggered: root.maybeShowLooksNotice() }
  function openClockFaces(sn) { if (!clockCard.open) toggleCard("clock", sn); clockCard.showFaces() }
  property string clockStyle: "neon"   // analog | digital | flip | minimal | neon (the 3.x default)
  property var settingsRaw: ({})
  function settingValue(k) { return settingsRaw[k] }
  property bool autoHalves: true     // new window opening over one big window pairs with it (left|right)
  property var worldZones: []
  // helpers live next to the shell: <install>/bin. Do NOT depend on SNAPDOCK_BIN being set by whoever started us
  // (a dock started any other way found no sd-fuel/sd-weather, so the gauge and weather were empty).
  readonly property string ownBin: Qt.resolvedUrl("../bin").toString().replace(/^file:\/\//, "")
  readonly property string binDir: bin.indexOf("/") >= 0 ? bin.substring(0, bin.lastIndexOf("/")) : ownBin
  property alias wid: widgets
  property var dockWin: null
  property string toast: ""         // transient refusal/notice message
  property var items: []            // [{id,name,icon,entry,web,wins:[HyprlandToplevel],pinned}]
  property var minSrc: ({})         // unused here; restore-source lives in Hypr.qml
  property string menuFor: ""       // canonical id of the item whose window menu is open
  property bool settingsLoaded: false
  property bool defaultsApplied: false

  // The log is for finding problems, not a diary: an identical line repeated is written once and counted, and at most 60 lines a minute are written
  // (the rest are counted). 4.0.0-26 wrote the same "slots(16)" line 52,000 times and grew its log to 21 MB.
  readonly property var _lg: ({ last: "", rep: 0, t0: 0, n: 0, drop: 0 })
  function log(m) {
    var g = _lg, now = Date.now()
    if (m === g.last) { g.rep++; return }
    if (g.rep > 0) { console.log("[snapdock] (the line above was repeated " + g.rep + " more times)"); g.rep = 0 }
    if (now - g.t0 > 60000) { if (g.drop > 0) console.log("[snapdock] (" + g.drop + " log lines skipped in the last minute)"); g.t0 = now; g.n = 0; g.drop = 0 }
    if (++g.n > 60) { g.drop++; return }
    g.last = m
    console.log("[snapdock] " + m)
  }

  // ---- canonical identity (keep in sync with sd-settings ALIASES) ----
  readonly property var aliases: ({
    "hermes": "com.nousresearch.hermes",
    "hermes-desktop": "com.nousresearch.hermes",
    "com.nousresearch.hermes": "com.nousresearch.hermes",
    // Telegram's window reports appId "org.telegram" while its desktop id is
    // "org.telegram.desktop": without this fold the dock draws a SECOND, unpinned
    // Telegram icon next to the pinned one as soon as the app runs.
    "org.telegram": "org.telegram.desktop"
  })
  // canon() only normalises case/whitespace and folds known aliases. It must NOT strip ".desktop":
  // Quickshell's entry.id already has the one filename suffix removed, so an app whose id itself
  // ends in ".desktop" (org.telegram.desktop, file org.telegram.desktop.desktop) would be cut to
  // "org.telegram" and collide with / shadow a different app. The filename form is handled at
  // lookup time instead (lookupKey), where the index can arbitrate.
  function canon(s) {
    s = (s || "").toLowerCase().trim()
    return aliases[s] || s
  }
  property var entryIndex: ({})
  function rebuildIndex() {
    var idx = {}, apps = DesktopEntries.applications.values
    try {
      for (var i = 0; i < apps.length; i++) {
        var e = apps[i]
        idx[canon(e.id)] = e
        if (e.startupClass) idx[canon(e.startupClass)] = idx[canon(e.startupClass)] || e
      }
    } catch (err) { log("rebuildIndex error at " + i + ": " + err) }
    entryIndex = idx
  }
  // index key for a raw id (pin string, window class, launcher id or .desktop filename), or "".
  // Exact id wins; only if that misses is a trailing ".desktop" read as a filename suffix.
  function lookupKey(raw) {
    var k = canon(raw)
    if (entryIndex[k]) return k
    if (k.endsWith(".desktop")) { var b = canon(k.slice(0, -8)); if (entryIndex[b]) return b }
    return ""
  }
  function entryFor(cls) {
    var k = lookupKey(cls)
    if (k) return entryIndex[k]
    var h = DesktopEntries.heuristicLookup(cls)
    return h || null
  }
  // the one slot id every spelling of an app folds onto (the entry's own id when it resolves)
  function idFor(cls) { var k = lookupKey(cls); return k ? canon(entryIndex[k].id) : canon(cls) }

  // ---- legacy pin migration -------------------------------------------------------------------
  // 3.x canon() stripped ".desktop" when it STORED a pin, so an app whose id ends in ".desktop"
  // (org.telegram.desktop) was saved as "org.telegram" and the icon was dead forever. A pin that
  // resolves to nothing but resolves once ".desktop" is put back is that corruption: rewrite it on
  // disk (via sd-settings - the dock never writes settings itself). One-way and idempotent: after the
  // rewrite nothing is unresolved. A pin that resolves, or whose "+.desktop" form does not exist, is
  // never touched. Each old->new pair is attempted once per process so a failing write cannot loop.
  property bool migrateTried: false
  property var healTried: ({})
  function healLegacyPins() {
    if (!settingsLoaded || DesktopEntries.applications.values.length === 0) return
    var fix = {}, n = 0
    for (var i = 0; i < pins.length; i++) {
      var p = pins[i]
      if (entryFor(p)) continue                       // resolves: a real pin, leave it
      var cand = canon(p) + ".desktop"
      if (!entryIndex[cand] || healTried[p]) continue
      fix[p] = entryIndex[cand].id; healTried[p] = true; n++
    }
    if (n === 0) return
    log("healing legacy pins " + JSON.stringify(fix))
    settingsCmd(["heal-pins", JSON.stringify(fix)])
  }

  // ---- Hyprland window model (event-driven; the ONLY window source) ----
  // Window operations live in Hypr.qml (shared with the test harness) so a
  // snap / minimize / close / maximize is verified by running the exact code
  // the dock runs. Thin wrappers keep the menu call sites unchanged.
  Hypr { id: hy }
  property alias hy: hy
  function closeWin(t)      { return hy.closeWin(t) }
  function minimizeWin(t)   { return hy.minimizeWin(t) }
  function restoreWin(t)    { return hy.restoreWin(t) }
  function focusWin(t)      { return hy.focusWin(t) }
  function isMinimized(t)   { return hy.isMinimized(t) }
  function isMaximized(t)   { return hy.isMaximized(t) }
  function maximizeWin(t)   { return hy.maximizeWin(t) }
  function unmaximizeWin(t) { return hy.unmaximizeWin(t) }
  function snapWin(t, x, y, w, h) { return hy.snapWin(t, x, y, w, h) }
  function snapZone(t, zone, mon) { return hy.snapZone(t, zone, mon) }

  // ---- model: pins (+ web shortcuts) in order, then running-but-unpinned ----
  function rebuild() {
    var byId = {}, order = []
    function slot(id) {
      if (!byId[id]) {
        var e = entryIndex[id] || null
        byId[id] = { id: id, entry: e, name: e ? e.name : id, icon: e ? e.icon : "", web: null, wins: [], pinned: false }
        order.push(id)
      }
      return byId[id]
    }
    for (var i = 0; i < pins.length; i++) { slot(idFor(pins[i])).pinned = true }
    for (var j = 0; j < webShortcuts.length; j++) {
      var w = webShortcuts[j], wid = w.id || ""
      if (!wid) continue
      var s = slot(wid); s.web = w; s.name = w.name || wid; s.pinned = true
    }
    var ts = Hyprland.toplevels.values
    for (var k = 0; k < ts.length; k++) {
      var t = ts[k]
      var appId = t.wayland ? t.wayland.appId : ""
      if (!appId) continue
      slot(idFor(appId)).wins.push(t)
    }
    var out = []
    // focus mode: a non-empty list filters to those apps; an empty list is "no
    // opinion" (full strip). The fixed controls always render, so the dock is
    // never empty.
    var focusSet = {}, focusActive = focusMode.length > 0
    for (var f = 0; f < focusMode.length; f++) focusSet[idFor(focusMode[f])] = true
    for (var m = 0; m < order.length; m++) {
      var it = byId[order[m]]
      if (focusActive && !focusSet[it.id]) continue
      out.push(it)
    }
    items = out
    log("slots(" + out.length + (focusActive ? ", focus" : "") + "): " + out.map(function(x) { return x.id + "[" + x.wins.length + "]" }).join(", "))
  }
  Timer { id: debounce; interval: 120; onTriggered: root.rebuild() }
  Connections { target: Hyprland.toplevels; function onValuesChanged() { debounce.restart() } }
  // auto-halves: openwindow >> "ADDRESS,WORKSPACE,CLASS,TITLE". Wait for the toplevel list to catch up
  // (one refresh, then evaluate) - event-driven, nothing runs while idle.
  property string newWinAddr: ""
  property string lastAutoHalve: ""
  Timer { id: autoHalveGo; interval: 220; onTriggered: root.runAutoHalve() }
  function runAutoHalve() {
    if (!autoHalves || !newWinAddr) return
    var a = newWinAddr; newWinAddr = ""
    lastAutoHalve = hy.autoHalve(a, Hyprland.toplevels.values)
    log("autoHalve " + a + ": " + lastAutoHalve)
  }
  // monitor data (incl. the space bars/docks reserve) goes stale when screens or layer-shell panels appear;
  // refresh it on those events only (debounced) so usable() is right for the 2nd/3rd monitor too
  Timer { id: monRefresh; interval: 250; onTriggered: Hyprland.refreshMonitors() }
  Connections { target: Hyprland; function onRawEvent(ev) { if (["monitoradded", "monitoraddedv2", "monitorremoved", "monitorremovedv2", "openlayer", "closelayer", "configreloaded", "activewindowv2", "workspacev2", "focusedmon"].indexOf(ev.name) >= 0) monRefresh.restart() } }
  // a window that closes or opens must not inherit a remembered place from an earlier window that had the same address
  Connections { target: Hyprland; function onRawEvent(ev) { if (ev.name === "closewindow" || ev.name === "openwindow") hy.dropMemory(String(ev.data).split(",")[0]) } }
  Connections { target: Hyprland; function onRawEvent(ev) { if (ev.name === "openwindow" && root.autoHalves) { root.newWinAddr = "0x" + String(ev.data).split(",")[0]; Hyprland.refreshToplevels(); autoHalveGo.restart() } } }
  Connections { target: Hyprland; function onRawEvent(ev) { if (["openwindow", "closewindow", "movewindow", "movewindowv2", "activewindow", "activewindowv2", "windowtitle", "windowtitlev2", "changefloatingmode", "urgent"].indexOf(ev.name) >= 0) debounce.restart() } }
  Connections { target: DesktopEntries.applications; function onValuesChanged() { root.rebuildIndex(); root.healLegacyPins(); debounce.restart() } }

  // ---- snap keys: Ctrl+Alt+1..0 / M / N / B, registered with the RUNNING compositor (a Lua `hl.bind` through hyprctl eval; nothing is written to any file).
  // A key that is already bound to anything is left alone (never overrides your own or Omarchy's keys), and a config reload forgets runtime binds, so they are set again then.
  // Fixed strings only: the key names and the action list below, and this dock's own bin folder when it is a plain path.
  readonly property var snapKeyMap: ({ "1": "third1", "2": "third2", "3": "third3", "4": "left", "5": "right", "6": "top", "B": "bottom", "7": "tl", "8": "tr", "9": "bl", "0": "br", "M": "togglemax", "N": "min" })
  property var snapKeysDone: ({})
  function registerSnapKeys() {
    if (!snapKeys || !/^[A-Za-z0-9_\/.-]+$/.test(binDir)) return
    keysQuery.running = true
  }
  Process {
    id: keysQuery
    command: ["hyprctl", "-j", "binds"]
    stdout: StdioCollector { onStreamFinished: {
      var have = {}, b = []
      try { b = JSON.parse(text) } catch (e) { b = [] }
      for (var i = 0; i < b.length; i++) if (b[i].modmask === 12) have[String(b[i].key).toUpperCase()] = true
      var parts = [], names = []
      for (var k in root.snapKeyMap) { if (have[k]) continue; parts.push('hl.bind("CTRL + ALT + ' + k + '", hl.dsp.exec_cmd("' + root.binDir + '/snapdock win ' + root.snapKeyMap[k] + '"))'); names.push(k) }
      // Ctrl+Super+Shift+1..0 = send the focused window to workspace N (Omarchy's own Super+Shift+N stays as it is). Keys are the digit KEYCODES 10..19, like Omarchy's.
      var haveSend = {}
      for (var q = 0; q < b.length; q++) if (b[q].modmask === 69) haveSend[String(b[q].keycode !== undefined && b[q].keycode > 0 ? b[q].keycode : b[q].key)] = true
      var sent = []
      for (var n = 1; n <= 10; n++) { var kc = 9 + n; if (haveSend[String(kc)] || haveSend["code:" + kc]) continue; parts.push('hl.bind("CTRL + SUPER + SHIFT + code:' + kc + '", hl.dsp.exec_cmd("' + root.binDir + '/snapdock win ws' + n + '"))'); sent.push(n % 10) }
      if (sent.length) names.push("(+ Ctrl+Super+Shift+" + sent.join(",") + " = send to workspace)")
      if (!parts.length) { root.log("snap keys: nothing to add (all already bound)"); return }
      keysCtl.command = ["hyprctl", "eval", parts.join("; ")]; keysCtl.running = true
      root.log("snap keys registered: Ctrl+Alt+" + names.join(","))
    } }
  }
  Timer { id: keysT; interval: 900; onTriggered: root.registerSnapKeys() }
  Process { id: keysCtl; stderr: StdioCollector { onStreamFinished: if (text.length) root.log("snap keys: " + text.trim()) } }
  Connections { target: Hyprland; function onRawEvent(ev) { if (ev.name === "configreloaded" && root.snapKeys) keysT.restart() } }

  // ---- settings: watch the file (inotify), read-only here; writes go through sd-settings
  FileView {
    id: sf
    path: root.cfgDir + "/settings.json"
    watchChanges: true
    onFileChanged: reload()
    onLoaded: root.applySettings(text())
    // A failed read NEVER means "start with default pins" (that is how a pin used to be forgotten after a crash). The helper decides:
    // restored from a backup / file fine -> reload; true first start (no file AND no backup) -> seed the defaults; unreadable -> change nothing.
    onLoadFailed: function(err) { root.log("settings not loaded (" + err + "): asking the helper to recover"); recoverCmd.running = true }
  }
  Process {
    id: recoverCmd
    command: [root.bin, "recover"]
    stdout: StdioCollector { onStreamFinished: {
      var r = {}; try { r = JSON.parse(text) } catch (e) {}
      root.log("settings recover: " + JSON.stringify(r))
      if (r.state === "ok" || r.state === "restored") sf.reload()
      else if (r.state === "first_start") root.firstStart = true
      else { root.settingsFailed = true; root.log("settings are unreadable and no backup exists: nothing is written, no defaults are applied") }
    } }
    stderr: StdioCollector { onStreamFinished: if (text.length) root.log("sd-settings: " + text.trim()) }
  }
  // The SnapDock top bar is its own program with its own service. The dock only switches that service on and off with the setting (never touches the
  // stock bar itself: the service does that, and gives it back whenever the bar stops). At dock start we only ever START it, never stop it.
  property int barState: -1                 // -1 = not seen yet, 0 = off, 1 = on
  function syncBar(want) {
    var n = want ? 1 : 0
    if (barState === n) return
    var first = barState < 0
    barState = n
    if (first) { if (!want) { barCtl.command = [binDir + "/snapdock-bar", "restore"]; barCtl.running = true }; return }   // at login only give back a stock bar a crash may have left hidden; never install or remove a bar by itself   // bar off at login: give back a stock bar a crash or a power cut may have left hidden (only ever undoes what SnapDock itself hid)
    // The SnapDock top bar IS the SnapDock Bar plugin inside Omarchy's shell (one bar, all your plugins). The switch installs / removes it; the old separate bar program is never started.
    log("top bar: " + (want ? "use SnapDock Bar" : "back to Omarchy's bar"))
    barRun([want ? "ensure" : "ensure-off"], want ? "Switching to SnapDock Bar ..." : "Going back to Omarchy's bar ...")
  }
  // ---- SnapDock's own update (top of Settings). NEVER automatic: nothing is fetched until you press "Check for update". The check reads ONE small data file
  // (newest version + sha256, 4 KiB at most; data only). "Update now" opens a VISIBLE terminal that shows every step, checks the sha256 before anything is
  // installed, and lets pacman ask for YOUR password; then the dock restarts itself. Fixed commands only: `sd-update status|check|term`.
  property string updCurrent: ""
  property string updState: "idle"        // idle | checking | uptodate | newer | error | opened
  property string updLatest: ""
  property string updMsg: ""
  function updRefresh() { if (!updStatusP.running) updStatusP.running = true }
  function updCheck() { if (updCheckP.running) return; updState = "checking"; updMsg = ""; updCheckP.running = true }
  function updRun() { if (updTermP.running) return; updTermP.running = true }
  Process { id: updStatusP; command: [binDir + "/sd-update", "status"]
    stdout: StdioCollector { onStreamFinished: { var t = String(text).trim(); if (/^[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}-[0-9]{1,4}$/.test(t)) root.updCurrent = t; else root.updCurrent = "" } } }
  Process { id: updCheckP; command: [binDir + "/sd-update", "check"]
    stdout: StdioCollector { onStreamFinished: {
      var d = null
      try { d = JSON.parse(text) } catch (e) { d = null }
      if (!d || d.ok !== true) { root.updState = "error"; root.updMsg = "Could not reach the update page."; return }
      if (typeof d.latest === "string" && /^[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}-[0-9]{1,4}$/.test(d.latest)) root.updLatest = d.latest
      root.updState = d.newer === true ? "newer" : "uptodate"
    } } }
  Process { id: updTermP; command: [binDir + "/sd-update", "term"]
    stdout: StdioCollector { onStreamFinished: { if (String(text).trim() === "opened") root.updState = "opened"; else { root.updState = "error"; root.updMsg = "Could not open a terminal window." } } }
    onExited: function(c) { if (c !== 0) { root.updState = "error"; root.updMsg = "Could not open a terminal window." } } }
  // ---- the top bar controls in Settings: every press shows what is happening and then the real result (or the real error), and the state shown is READ BACK
  // from Omarchy's shell (is the bar plugin really loaded?), never just what a switch says. All commands are fixed: `snapdock omarchy-bar <word>`.
  property var barInfo: null
  property bool barBusy: false
  property string barMsg: ""
  property bool barMsgOk: true
  function refreshBarState() { if (!barStateP.running) barStateP.running = true }
  function barRun(args, doing) {
    if (barOp.running) return false
    barBusy = true; barMsg = doing; barMsgOk = true
    barOp.command = [binDir + "/snapdock", "omarchy-bar"].concat(args)
    barOp.running = true
    return true
  }
  function barUse() { return barRun(["install"], "Switching to SnapDock Bar ... a few seconds, your bar may blink once") }
  function barBack() { return barRun(["remove"], "Going back to Omarchy's built-in bar ...") }
  Process { id: barStateP; command: [binDir + "/snapdock", "omarchy-bar", "state"]
    stdout: StdioCollector { onStreamFinished: { try { var d = JSON.parse(text); if (d && typeof d === "object") root.barInfo = d } catch (e) {} } } }
  Process { id: barOp
    property int code: 0
    stdout: StdioCollector { id: barOut }
    stderr: StdioCollector { id: barErr }
    onExited: function(c) { code = c; barDone.restart() } }
  Timer { id: barDone; interval: 350
    onTriggered: {
      var lastLine = function(t) { var a = String(t || "").split("\n").map(function(x) { return x.trim() }).filter(function(x) { return x.length > 0 }); return a.length ? a[a.length - 1] : "" }
      var ok = barOp.code === 0
      var line = ok ? (String(barOut.text || "").split("\n").map(function(x) { return x.trim() }).filter(function(x) { return x.length > 0 })[0] || "Done.") : (lastLine(barErr.text) || lastLine(barOut.text) || ("it failed (code " + barOp.code + ")"))
      root.barBusy = false; root.barMsgOk = ok
      root.barMsg = (ok ? "" : "Could not do it: ") + line.substring(0, 320)
      root.log("top bar: " + (ok ? "ok: " : "FAILED: ") + root.barMsg)
      root.sayToast(root.barMsg)
      root.refreshBarState()
    } }
  // Omarchy's own app dock: turned off with Omarchy's own setting (`snapdock omarchy-dock hide`) while "Hide the Omarchy dock" is on, and given back when it is
  // switched off or when the dock service stops (the unit's ExecStopPost runs `snapdock omarchy-dock show`). Fixed commands only.
  property int omarchyDockState: -1
  function syncOmarchyDock(want) {
    var n = want ? 1 : 0
    if (omarchyDockState === n) return
    var first = omarchyDockState < 0
    omarchyDockState = n
    if (first && !want) return               // never touch Omarchy's dock unless you asked for it
    log("Omarchy dock: " + (want ? "hide" : "show"))
    omarchyDockCtl.command = [binDir + "/snapdock", "omarchy-dock", want ? "hide" : "show"]
    omarchyDockCtl.running = true
  }
  Process { id: omarchyDockCtl; stdout: StdioCollector { onStreamFinished: if (text.length) root.log("omarchy dock: " + text.trim()) } stderr: StdioCollector { onStreamFinished: if (text.length) root.log("omarchy dock: " + text.trim()) } }
  // Desktop widgets are their own program with their own service, started while at least one widget is switched on (started, never stopped, at dock start)
  property int widgetsState: -1
  function syncWidgets(want) {
    var n = want ? 1 : 0
    if (widgetsState === n) return
    var first = widgetsState < 0
    widgetsState = n
    if (first && !want) return
    log("desktop widgets: " + (want ? "start" : "stop") + " the service")
    widgetsCtl.command = ["systemctl", "--user", want ? "start" : "stop", "snapdock-widgets.service"]
    widgetsCtl.running = true
  }
  Process { id: widgetsCtl; stderr: StdioCollector { onStreamFinished: if (text.length) root.log("widgets service: " + text.trim()) } }
  readonly property var widgetKinds: [ { id: "crypto", name: "Crypto prices" }, { id: "stocks", name: "Stock prices" }, { id: "flights", name: "Flight tracker" },
                                       { id: "sports", name: "Sports scores" }, { id: "weather", name: "Weather" }, { id: "fuel", name: "AI fuel gauge" }, { id: "clock", name: "Clock" } ]
  function widgetsOn() { var w = settingsRaw["widgets"]; return Array.isArray(w) ? w : [] }
  function hasWidget(k) { return widgetsOn().indexOf(k) >= 0 }
  // turn one widget on or off. Turning a price/score widget on also switches its source on (with a starter list the first time), because a widget with no source is empty.
  function toggleWidget(k) {
    var cur = widgetsOn().slice(), i = cur.indexOf(k)
    if (i >= 0) cur.splice(i, 1)
    else {
      cur.push(k)
      var tkOn = { crypto: "crypto", stocks: "stocks", flights: "flights", sports: "sports" }[k]
      if (tkOn) {
        var t = (settingsRaw.ticker && typeof settingsRaw.ticker === "object") ? JSON.parse(JSON.stringify(settingsRaw.ticker)) : {}
        t[tkOn] = true
        if (k === "crypto" && !(Array.isArray(t.coins) && t.coins.length)) t.coins = ["bitcoin", "ethereum", "ripple"]
        if (k === "stocks" && !(Array.isArray(t.symbols) && t.symbols.length)) t.symbols = ["AAPL", "MSFT", "TSLA"]
        if (k === "sports" && !(Array.isArray(t.leagues) && t.leagues.length)) t.leagues = ["nba", "nfl", "nhl", "epl"]
        settingsCmd(["set", "ticker", JSON.stringify(t)])
      }
    }
    settingsCmd(["set", "widgets", JSON.stringify(cur)])
    sayToast((i >= 0 ? "Widget removed: " : "Widget on your desktop: ") + k)
  }
  Process { id: barCtl; stderr: StdioCollector { onStreamFinished: if (text.length) root.log("top bar service: " + text.trim()) }
    onExited: function(code) { if (code !== 0) root.sayToast("The SnapDock top bar could not " + (command[2] === "start" ? "start" : "stop") + ": see the log") } }
  property bool firstStart: false          // set only when the helper says: no settings file and no backup
  property bool settingsFailed: false      // unreadable and no backup: the dock runs without pins and writes nothing
  onFirstStartChanged: if (firstStart) defaultsTimer.restart()
  function applySettings(t) {
    try {
      var d = JSON.parse(t)
      settingsRaw = d
      Where.load(d.cardpins)
      // the file is data anyone who can write to your home folder can change: keep only well-formed ids (same rule as the settings helper), at most 500
      pins = (Array.isArray(d.pins) ? d.pins : []).filter(function(x) { return typeof x === "string" && /^[A-Za-z0-9][A-Za-z0-9._:@+-]{0,119}$/.test(x) && x.indexOf("..") < 0 }).slice(0, 500)
      iconSize = d.iconSize || 48
      // 4.0 first shipped with 60 px as the default, which is bigger than 3.5.7's medium (48): that default is moved to 48 once; a size you chose yourself is never touched
      if (d.iconSize === 60 && d.iconSizeV4 !== true) { iconSize = 48; settingsCmd(["set", "iconSize", "48"]); settingsCmd(["set", "iconSizeV4", "true"]) }
      animations = d.animations !== false
      waveMode = d.wave || "normal"
      syncBar(d.bar === true)
      syncOmarchyDock(d.hideOmarchyDock === true)
      syncWidgets(Array.isArray(d.widgets) && d.widgets.length > 0)
      virtualDocks = d.virtualDocks === true
      // once: docks an earlier build had switched off come back (see sd-settings docks-all-on); after that, your choice stands
      if (d.docksRestored30 !== true && !docksRestoreAsked) { docksRestoreAsked = true; settingsCmd(["docks-all-on"]) }
      updatesBadge = d.updatesBadge !== false
      updatesHours = Math.max(1, Math.min(48, parseInt(d.updatesHours) || 6))
      winControls = d.winControls !== false
      language = typeof d.language === "string" ? d.language : "auto"
      snapKeys = d.snapKeys !== false
      sendFollow = d.sendFollow !== false
      if (snapKeys) keysT.restart()
      marqueeGlow = d.marqueeGlow !== false
      menus = d.menus === "slide" ? "slide" : "off"
      menuStyle = (d.menuStyle === "glassA" || d.menuStyle === "glassB" || d.menuStyle === "glassC") ? d.menuStyle : "classic"
      dockStyle = (d.dockStyle === "glassA" || d.dockStyle === "glassB" || d.dockStyle === "glassC" || d.dockStyle === "glassD" || d.dockStyle === "wave" || d.dockStyle === "neon") ? d.dockStyle : "classic"
      glide = (d.glide === "tab" || d.glide === "plate") ? d.glide : "off"
      glass = (d.glass === "cobalt" || d.glass === "smoke") ? d.glass : "off"
      expand = d.expand === "on" ? "on" : "off"
      dockExpanded = d.dockExpanded === true
      snapPickerOn = d.snapPicker !== false
      snapAssist = d.snapAssist !== false
      liteSetting = (d.lite === "on" || d.lite === "off") ? d.lite : "auto"
      focusMode = d.focusMode || []
      webShortcuts = d.webShortcuts || []
      zones = d.zones || {}
      dockStates = d.dockStates || {}
      clock24h = d.clock24h === true
      clockStyle = d["clock.style"] || d.clockStyle || "neon"
      autoHalves = d.autoHalves !== false
      worldZones = d.worldZones || ["Europe/London", "Asia/Tokyo"]
    } catch (e) {
      // The file could be READ but is empty or not JSON (a crash or a bad write left it so). That is exactly the "forgotten pins" situation:
      // never carry on with nothing, ask the helper to restore the newest valid backup (it also logs what it did), then reload.
      log("settings parse error: " + e + " - asking the helper to recover")
      if (!recoverCmd.running) recoverCmd.running = true
      return
    }
    if (!d || typeof d !== "object" || Array.isArray(d) || Object.keys(d).length === 0) {
      log("settings are empty - asking the helper to recover")
      if (!recoverCmd.running) recoverCmd.running = true
      return
    }
    settingsLoaded = true
    if (d.migrated3x !== true && !migrateTried && (d["dock.off.DP-1"] !== undefined || d.shortcuts !== undefined || d.size !== undefined || d["order"] !== undefined)) { migrateTried = true; log("importing 3.x settings"); settingsCmd(["migrate-3x"]) }
    rebuildIndex(); rebuild(); healLegacyPins()
  }
  function applyDefaults() {
    if (settingsLoaded || !firstStart) return   // ONLY on a true first start (helper confirmed: no settings and no backup); never after a failed read
    if (DesktopEntries.applications.values.length === 0) { defaultsTimer.restart(); return }   // not enumerated yet; try again
    rebuildIndex()
    var want = ["foot", "chromium", "org.gnome.nautilus", "nautilus"], got = []
    for (var i = 0; i < want.length; i++) if (entryIndex[want[i]]) got.push(want[i])
    defaultsApplied = true
    pins = got
    log("first start: defaults -> pins " + JSON.stringify(got))
    settingsCmd(["seed"].concat(got))        // written at once through the helper; the file watcher then reloads it
    rebuild()
  }
  Timer { id: defaultsTimer; interval: 600; onTriggered: root.applyDefaults() }
  Component.onCompleted: {
    rebuildIndex(); rebuild(); Hyprland.refreshToplevels(); Hyprland.refreshMonitors()
    // every card learns its plain-word id (used to remember where the user pinned it); pinned spots are written through the settings helper
    var cm = cardMap(); for (var ck in cm) if (cm[ck] && cm[ck].cardId !== undefined) cm[ck].cardId = ck
    Where.primaryScreen = function() { return root.primaryName() }
    Where.rtl = root.rtl
    Where.saver = function(o) { settingsCmd(["set", "cardpins", JSON.stringify(o)]) }
  }

  Process {
    id: hwProbe
    command: [root.binDir + "/sd-hw", "probe"]
    running: true
    stdout: StdioCollector { onStreamFinished: { try { root.hw = JSON.parse(text); root.log("hardware: lite=" + root.lite + " voice=" + root.voiceOk + (root.liteWhy ? " (" + root.liteWhy + ")" : "")) } catch (e) { root.log("sd-hw: unreadable output, running the full look") } } }
    stderr: StdioCollector { onStreamFinished: if (text.length) root.log("sd-hw: " + text.trim()) }
  }
  // Every settings change is one call of the helper (the ONLY writer). They are QUEUED: a command issued while another is still running used to
  // be dropped (a Process that is already running ignores running = true), which could silently lose a second pin made right after the first.
  property var writeQueue: []
  Process {
    id: writer
    property var args: []
    // The helper is started through `sh` with TERM/HUP/INT/PIPE already ignored (ignored signals survive exec). When the dock crashes, systemd
    // stops the whole unit and sends SIGTERM to every process in it; a helper still starting up (python needs ~15 ms) used to die before it could
    // protect itself, and the pin it was writing was lost. Now it cannot be stopped by a polite signal; only the end-of-timeout SIGKILL (90 s) can.
    command: ["/bin/sh", "-c", 'trap "" TERM HUP INT PIPE; exec "$0" "$@"', root.bin].concat(args)
    stderr: StdioCollector { onStreamFinished: if (text.length) root.log("sd-settings: " + text) }
    onExited: function(code) {
      if (code !== 0) root.log("sd-settings exit " + code + " for " + JSON.stringify(writer.args).substring(0, 120))
      if (root.writeQueue.length > 0) { var q = root.writeQueue.slice(); writer.args = q.shift(); root.writeQueue = q; writer.running = true }
    }
  }
  function settingsCmd(a) {
    if (writer.running) { var q = writeQueue.slice(); q.push(a); writeQueue = q; return }
    writer.args = a; writer.running = true
  }
  function settingsQueueLen() { return writeQueue.length + (writer.running ? 1 : 0) }

  // ---- per-monitor dock state (feature 8) ----
  // A monitor is remembered by what it IS, not by the connector it happens to be on today: DP-2 becomes DP-3 after a replug,
  // a KVM or a different port, and a state keyed by that name is silently lost (the dock then "comes back" on a screen you
  // turned off). id = model|serial; if the monitor reports no serial, model|connector (so two identical panels stay apart);
  // no model at all (virtual outputs) -> the connector name.
  function screenByName(name) {
    var sc = Quickshell.screens
    for (var i = 0; i < sc.length; i++) if (sc[i].name === name) return sc[i]
    return null
  }
  // The serial comes from Hyprland (Quickshell's own screen object has the model but an empty serial on Wayland).
  function hyprInfo(name) {
    var ms = Hyprland.monitors.values
    for (var i = 0; i < ms.length; i++) if (ms[i].name === name && ms[i].lastIpcObject) return ms[i].lastIpcObject
    return null
  }
  function monId(s) {
    if (!s) return ""
    var h = hyprInfo(s.name)
    var m = ((h && h.model) || s.model || "").trim(), sn = ((h && h.serial) || "").trim()
    if (m && sn) return "id:" + m + "|" + sn
    if (m) return "id:" + m + "|@" + s.name
    return "name:" + s.name
  }
  // wait (briefly) for Hyprland's monitor list so the id is the real one; never longer than 3 s, then go with what we have
  property bool monWaited: false
  Timer { interval: 3000; running: true; onTriggered: root.monWaited = true }
  readonly property bool monsReady: monWaited || (Quickshell.screens.length > 0 && Quickshell.screens.every(function(s) { return hyprInfo(s.name) !== null }))
  function stateOf(s) {            // stored state for a screen: by id first, then by the old name-only key
    if (!s) return null
    return dockStates[monId(s)] || dockStates[s.name] || null
  }
  // Until settings.json has been read every screen would look "on": that is the flash of a dock on a screen you turned off.
  // So nothing is drawn before the file is read (or has failed to load and defaults were applied).
  readonly property bool dockStateKnown: (settingsLoaded || defaultsApplied || settingsFailed) && monsReady
  // A screen the compositor made up (a headless / virtual output: remote desktop, test bench) has no maker, model, serial or description. It gets NO dock
  // unless you switch "Dock on virtual screens" on, or turn a dock on for that screen yourself.
  property bool virtualDocks: false
  property bool docksRestoreAsked: false
  function isVirtual(s) {
    var h = hyprInfo(s.name)
    if (!h) return false
    if (/^(eDP|DP|HDMI|DVI|VGA|LVDS|DSI|Composite|S-Video|TV|Unknown)-/i.test(s.name)) return false     // a real connector with no readable identity (some adapters, dummy plugs) is still a real screen
    return !String(h.make || "").trim() && !String(h.model || "").trim() && !String(h.serial || "").trim() && !String(h.description || "").trim() && !String(s.model || "").trim()
  }
  function screenOn(s) {
    if (!dockStateKnown || !s) return false
    var st = stateOf(s)
    if (st) return st.visible !== false
    return virtualDocks || !isVirtual(s)
  }
  function dockVisible(name) { return screenOn(screenByName(name)) }
  function visibleDockCount() {
    var sc = Quickshell.screens, n = 0
    for (var i = 0; i < sc.length; i++) if (screenOn(sc[i])) n++
    return n
  }
  // Safety net, never saved: if EVERY connected screen is switched off (the screen that has the dock was unplugged, a KVM
  // switched away), show the dock on ONE screen so the user is not left with none. It disappears again as soon as a screen
  // that is switched on comes back.
  function fallbackScreenName() {
    var sc = Quickshell.screens
    if (!dockStateKnown || sc.length === 0 || visibleDockCount() > 0) return ""
    var f = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : ""
    return screenByName(f) ? f : sc[0].name
  }
  function dockShown(s) { return screenOn(s) || (!!s && fallbackScreenName() === s.name) }
  function sayToast(msg) { toast = msg; toastTimer.restart() }
  Timer { id: toastTimer; interval: 2600; onTriggered: root.toast = "" }
  property var dockWins: []
  readonly property bool radioBarShown: radioBar.visible
  function radioBarDock(screenName) { radioBar.dockHere(screenName) }
  // ---- where each dock lives and what it shows (Settings > Monitors & dock) ----
  // docklayout = { "<monitor id>": { edge: bottom|top|left|right, role: full|compact } },  dockprimary = "<monitor id>"
  // Nothing chosen: a narrow portrait screen gets a COMPACT dock (the tools you need, so Settings is always reachable) at the bottom;
  // every other screen gets the full dock at the bottom, exactly as before.
  readonly property var dockLayoutMap: settingsRaw.docklayout && typeof settingsRaw.docklayout === "object" ? settingsRaw.docklayout : ({})
  function layoutOf(s) {
    var e = (s && dockLayoutMap[monId(s)]) || ({}), narrow = !!s && s.height > s.width && s.width < 1400
    var edge = (e.edge === "top" || e.edge === "left" || e.edge === "right" || e.edge === "bottom") ? e.edge : "bottom"
    var role = (e.role === "compact" || e.role === "full") ? e.role : (narrow ? "compact" : "full")
    var size = (typeof e.size === "number" && isFinite(e.size)) ? Math.max(28, Math.min(128, Math.round(e.size))) : 0
    return { edge: edge, role: role, size: size, chosenEdge: e.edge !== undefined, chosenRole: e.role !== undefined }
  }
  readonly property real maxShare: 0.8      // a dock never takes more than 80% of the screen along its edge
  readonly property var sizeSteps: [32, 40, 48, 56, 64, 76, 88, 100, 112, 128]
  function sizeNow(s) { var z = layoutOf(s).size; return z > 0 ? z : iconSize }
  function stepSize(s, dir) {
    var cur = sizeNow(s), steps = sizeSteps, pick = cur
    if (dir > 0) { for (var i = 0; i < steps.length; i++) if (steps[i] > cur) { pick = steps[i]; break } if (pick === cur) pick = steps[steps.length - 1] }
    else { for (var j = steps.length - 1; j >= 0; j--) if (steps[j] < cur) { pick = steps[j]; break } if (pick === cur) pick = steps[0] }
    setSize(s, pick)
  }
  function setSize(s, px) {
    var m = JSON.parse(JSON.stringify(dockLayoutMap)), id = monId(s), cur = m[id] || ({})
    if (px > 0) cur.size = Math.max(28, Math.min(128, Math.round(px))); else delete cur.size
    m[id] = cur; settingsCmd(["set", "docklayout", JSON.stringify(m)])
  }
  readonly property string primaryId: typeof settingsRaw.dockprimary === "string" ? settingsRaw.dockprimary : ""
  function isPrimary(s) { var sc = Quickshell.screens; if (!s) return false; if (primaryId !== "") { for (var i = 0; i < sc.length; i++) if (monId(sc[i]) === primaryId) return monId(s) === primaryId } return sc.length > 0 && sc[0] === s }
  function primaryName() { var sc = Quickshell.screens; for (var i = 0; i < sc.length; i++) if (isPrimary(sc[i])) return sc[i].name; return sc.length ? sc[0].name : "" }
  function setLayout(s, edge, role) {
    var m = JSON.parse(JSON.stringify(dockLayoutMap)), id = monId(s), cur = m[id] || ({})
    if (edge) cur.edge = edge
    if (role) cur.role = role
    m[id] = cur; settingsCmd(["set", "docklayout", JSON.stringify(m)])
  }
  function setPrimary(s) { settingsCmd(["set", "dockprimary", monId(s)]) }
  function edgeOfName(n) { return layoutOf(screenByName(n)).edge }
  function closeDock(name) {
    if (visibleDockCount() <= 1) {
      sayToast("Refusing to close the last dock")
      log("closeDock(" + name + ") refused: it is the last dock")
      return
    }
    var s = screenByName(name)
    log("closeDock(" + name + ") id=" + monId(s))
    settingsCmd(["dock", monId(s) || name, "off", name, s ? (s.model || "") : ""])
  }
  function openDock(name) { var s = screenByName(name); settingsCmd(["dock", monId(s) || name, "on", name, s ? (s.model || "") : ""]) }
  function closedMonitors() {
    var sc = Quickshell.screens, out = []
    for (var i = 0; i < sc.length; i++) if (!screenOn(sc[i])) out.push(sc[i].name)
    return out
  }

  function openCard(name) {
    var c = cardMap()[name]
    if (!c) { log("openCard: unknown " + name); return false }
    c.open = true; log("openCard " + name); return true
  }
  function showDesktop() { return hy.showDesktop() }
  // open a web shortcut through sd-open: it starts the real browser directly. The dock never uses the system
  // URL-opener wrappers, which looped into themselves and ran a desktop out of memory.
  function launchUrl(url) {
    if (!/^https?:\/\//.test(url)) { sayToast("Not a web address: " + url); log("launchUrl: refused " + url); return }
    log("launchUrl " + url); Quickshell.execDetached([binDir + "/sd-open", url])
  }
  function activate(item) {
    if (item.web) { launchUrl(item.web.url); return }
    if (item.wins.length > 0) {
      // minimize when the already-focused window is clicked again; otherwise cycle/raise
      var front = item.wins.find(function(x) { return x.activated })
      if (front) { minimizeWin(front); return }
      var w = item.wins[0]
      if (isMinimized(w)) restoreWin(w); else focusWin(w)
    } else if (item.entry) Quickshell.execDetached([binDir + "/sd-launch", String(item.entry.id)])   // own scope: never inside the dock's memory budget
    else log("cannot launch " + item.id + ": no desktop entry")
  }
  function iconPath(item, bk) {
    var b = bk || bucket
    if (item.id === "foot") return Qt.resolvedUrl("icons/" + (fx ? "foot-nocursor" : "foot") + "@" + b + ".png")   // blink layer is drawn by DockIcon
    if (item.id === "com.nousresearch.hermes") return Qt.resolvedUrl("icons/hermes@" + b + ".png")
    if (item.id === "rabbit-ears") return Qt.resolvedUrl("icons/rabbit-ears@" + b + ".png")
    if (item.web) { var h = (item.id || "").replace("web:", ""); if (webIcons.indexOf(h) >= 0) return Qt.resolvedUrl("icons/web-" + h + "@" + b + ".png")
      var wb = brandFor(h, true); if (wb) return Qt.resolvedUrl("icons/" + wb + "@" + b + ".png") }
    else { var ab = brandFor(item.id || "", false); if (ab) return Qt.resolvedUrl("icons/" + ab + "@" + b + ".png") }
    var p = item.icon ? Quickshell.iconPath(item.icon, true) : ""
    return p !== "" ? p : Qt.resolvedUrl("icons/app@" + b + ".png")
  }
  // real brand marks ported from 3.5.7 (glossy @48..128 PNGs). Apps: exact desktop id. Web shortcuts: the site's host.
  readonly property var brandApps: ({ "google-chrome": "chrome", "chromium": "chromium", "org.telegram.desktop": "telegram", "telegram": "telegram",
    "spotify": "spotify", "whatsapp": "whatsapp", "discord": "discord", "github-desktop": "github", "netflix": "netflix",
    "org.gnome.nautilus": "files", "claude": "claude", "com.openai.chatgpt": "chatgpt",
    "marquee-socials": "marquee-socials",
    "com.omarchystore.store": "omarchy-store", "omarchy-store": "omarchy-store", "omarchy-store-desktop": "omarchy-store" })
  readonly property var brandHosts: ({ "github.com": "github", "chatgpt.com": "chatgpt", "chat.openai.com": "chatgpt", "open.spotify.com": "spotify",
    "www.netflix.com": "netflix", "netflix.com": "netflix", "web.whatsapp.com": "whatsapp", "web.telegram.org": "telegram", "www.perplexity.ai": "perplexity",
    "perplexity.ai": "perplexity", "grok.com": "grok", "copilot.microsoft.com": "copilot", "maps.google.com": "google-maps", "www.google.com": "chrome" })
  function brandFor(id, isWeb) { var k = String(id).toLowerCase(); var m = isWeb ? brandHosts : brandApps; return m[k] || "" }
  readonly property var webIcons: ["www.youtube.com", "www.instagram.com", "www.tiktok.com", "x.com", "discord.com", "claude.ai", "gemini.google.com", "mail.google.com", "chat.deepseek.com"]
  // every card the dock can open, by id (cards the build does not have yet are simply absent)
  function cardMap() { return ({ clock: clockCard, fuel: fuelCard, radio: radioCard, weather: weatherCard, tv: tvCard, power: powerMenu, launchpad: launchpad, shot: shot, zones: zonesEditor, snap: snapPicker, settings: settingsCard, calc: calcCard, notes: notesCard, calendar: calendarCard, wallpaper: wallCard, displays: displaysCard, saver: saverCard, themes: themesCard, lanmouse: lanMouseCard, help: helpCard, looks: looksCard }) }
  readonly property int bucket: iconSize <= 48 ? 48 : iconSize <= 64 ? 64 : iconSize <= 96 ? 96 : 128

  // window menu state
  // ---- right-click menu for the dock's own tools (clock, weather, fuel, radio, shot, trash ...) ----
  property string toolMenuFor: ""
  property string toolMenuTitle: ""
  property var toolMenuEntries: []
  property var lastToolEntries: []     // QA only: survives the popup closing itself when it loses focus
  // where the popup menus open: the item (or point) the user clicked, in the dock window's coordinates
  property rect popAnchor: Qt.rect(0, 0, 40, 40)
  function anchorAt(item) { if (!item) return; var p = item.mapToItem(null, 0, 0); popAnchor = Qt.rect(p.x, p.y, item.width, item.height) }
  function anchorPoint(item, x, y) { var p = item.mapToItem(null, x, y); popAnchor = Qt.rect(p.x - 1, p.y - 1, 2, 2) }
  function openToolMenu(id, title, screenName) {
    Where.screenName = screenName
    toolMenuTitle = title; toolMenuEntries = toolEntries(id); lastToolEntries = toolMenuEntries; toolMenuFor = id
  }
  // a click on one of the three bar looks in Settings. A look is only visible while the SnapDock bar is on, so choosing one also switches the bar on.
  function pickBarLook(v) {
    // SnapDock Bar is the bar: choosing a look saves it and makes the bar wear it now (a few seconds; Omarchy reloads the bar plugin)
    barRun(["look", String(v) === "b" || String(v) === "c" ? String(v) : "a"], "Look " + String(v).toUpperCase() + " ... a few seconds, your bar may blink once")
  }
  function closeToolMenu() { toolMenuFor = ""; toolMenuEntries = [] }
  function openIn(id, screenName) { return function() { toggleCard(id, screenName) } }
  function toolEntries(id) {
    var sn = Where.screenName
    var open = function(c) { return { label: Tr.t("Open"), run: function() { toggleCard(c, sn) } } }
    var set = function(k, v) { return function() { settingsCmd(["set", k, JSON.stringify(v)]) } }
    var hideDock = { label: Tr.t("Hide the dock on this screen"), run: function() { closeDock(sn) } }
    var sepL = { sep: true }
    var settingsE = { label: Tr.t("SnapDock settings…"), run: function() { toggleCard("settings", sn) } }
    var wg = function(k, nm) { return { label: hasWidget(k) ? "Remove the " + nm + " widget from the desktop" : Tr.t("Make this a desktop widget"), sub: hasWidget(k) ? "\u2713" : "", run: function() { toggleWidget(k) } } }
    if (id === "dock") {
      var scr = screenByName(sn), lay = layoutOf(scr)
      var edgeE = function(e, t) { return { label: Tr.t("Move the dock to the ") + t, sub: lay.edge === e ? "\u2713" : "", run: function() { setLayout(scr, e, "") } } }
      return [ { label: Tr.t("Dock looks\u2026"), sub: lookName(dockStyle), run: function() { toggleCard("looks", sn) } },
               { label: Tr.t("Themes\u2026"), sub: Tr.t("every theme on this computer"), run: function() { toggleCard("themes", sn) } },
               { label: Tr.t("Screens\u2026"), sub: Tr.t("arrange up/down, align"), run: function() { toggleCard("displays", sn) } },
               { sep: true },
               { label: Tr.t("Bigger icons"), sub: sizeNow(scr) + " px", run: function() { stepSize(scr, 1) } },
               { label: Tr.t("Smaller icons"), run: function() { stepSize(scr, -1) } },
               { label: Tr.t("Icon size: automatic"), sub: lay.size === 0 ? "\u2713" : "", run: function() { setSize(scr, 0) } },
               { sep: true },
               edgeE("bottom", "bottom"), edgeE("top", "top"), edgeE("left", "left"), edgeE("right", "right"),
               { sep: true },
               { label: Tr.t("Show everything on this dock"), sub: lay.role === "full" ? "\u2713" : "", run: function() { setLayout(scr, "", "full") } },
               { label: Tr.t("Compact: essentials only"), sub: lay.role === "compact" ? "\u2713" : "", run: function() { setLayout(scr, "", "compact") } },
               { label: isPrimary(scr) ? Tr.t("This is the primary screen") : Tr.t("Make this the primary screen"), disabled: isPrimary(scr), run: function() { setPrimary(scr) } },
               { sep: true },
               { label: Tr.t("SnapDock settings\u2026"), run: function() { toggleCard("settings", sn) } } ]
    }
    if (id === "clock") return [wg("clock", "clock"), { label: hasWidget("weather") ? Tr.t("Remove the weather widget from the desktop") : Tr.t("Make the weather a desktop widget"), sub: hasWidget("weather") ? "\u2713" : "", run: function() { toggleWidget("weather") } }, sepL, open("clock"), { label: Tr.t("Refresh the weather"), run: function() { widgets.weatherRefresh(true) } }, sepL,
      { label: Tr.t("24-hour time"), sub: clock24h ? "✓" : "", run: set("clock24h", !clock24h) }, sepL,
      { label: Tr.t("Clock face…"), sub: clockFaceName(clockStyle), run: function() { openClockFaces(sn) } }]
    if (id === "scroller") {
      var rows = widgetKinds.map(function(w) { return { label: w.name, sub: hasWidget(w.id) ? Tr.t("on the desktop \u2713") : Tr.t("put on desktop"), run: function() { toggleWidget(w.id) } } })
      return rows.concat([sepL, { label: Tr.t("Choose coins, stocks, flights, teams\u2026"), run: function() { settingsCard.pickKind = ""; settingsCard.openSection = "scroller"; toggleCard("settings", sn) } }])
    }
    if (id === "fuel") return [wg("fuel", "fuel gauge"), sepL, open("fuel"), { label: Tr.t("Refresh now"), run: function() { widgets.fuelRefresh(true) } }, sepL, settingsE]
    if (id === "radio") return [open("radio"),
      { label: Tr.t("Play / pause"), run: function() { widgets.radioDo(["toggle"]) } },
      { label: Tr.t("Stop the radio"), run: function() { widgets.radioDo(["stop"]) } },
      { label: Tr.t("Mute / unmute"), run: function() { widgets.radioDo(["mute"]) } }]
    if (id === "shot") return [{ label: Tr.t("Screenshot: area"), run: function() { shot.rec = false; shot.take("area") } },
      { label: Tr.t("Screenshot: window"), run: function() { shot.rec = false; shot.take("window") } },
      { label: Tr.t("Screenshot: full screen"), run: function() { shot.rec = false; shot.take("full") } },
      { label: Tr.t("Screenshot in 3 seconds"), run: function() { shot.rec = false; shot.take("timer") } }, sepL,
      { label: shot.recording ? Tr.t("Stop recording") : Tr.t("Record the screen"), run: function() { if (shot.recording) shot.stopRecording(); else { shot.rec = true; shot.take("full") } } },
      { label: Tr.t("Open the Pictures folder"), run: function() { Quickshell.execDetached([binDir + "/sd-launch", "--path", Quickshell.env("HOME") + "/Pictures"]) } }]
    if (id === "trash") return [{ label: Tr.t("Open the trash"), run: function() { runAction([binDir + "/sd-launch", "--path", "trash:///"]) } },
      { label: Tr.t("Empty the trash…"), danger: true, run: function() { toolMenuTitle = "Empty the trash? This cannot be undone"; toolMenuEntries = [
          { label: Tr.t("Yes, empty it for good"), danger: true, run: function() { runAction(["gio", "trash", "--empty"]) } },
          { label: Tr.t("No, keep my files"), run: function() {} } ]; toolMenuFor = "trash" } }]
    if (id === "rabbit-ears") return [{ label: Tr.t("Open Rabbit Ears"), run: function() { openRabbitEars() } }]
    if (id === "lock") return [{ label: Tr.t("Lock the screen"), run: function() { runAction(["omarchy-system-lock"]) } }]
    if (id === "desktop") return [{ label: Tr.t("Show the desktop / bring windows back"), run: function() { hy.showDesktop() } }]
    if (id === "wallpaper") return [open(id), { label: Tr.t("Themes\u2026"), run: function() { toggleCard("themes", sn) } }, settingsE]
    if (id === "settings") return [open(id), { label: Tr.t("Screens\u2026 (arrange up/down, align)"), run: function() { toggleCard("displays", sn) } }, settingsE]
    if (id === "calendar" || id === "calc" || id === "notes" || id === "saver" || id === "lanmouse")
      return [open(id), settingsE]
    if (id === "snap") return [{ label: Tr.t("Snap layouts…"), run: function() { snapPicker.openFor(Where.screen(), null) } },
      { label: Tr.t("Auto-pair a new window"), sub: autoHalves ? "✓" : "", run: set("autoHalves", !autoHalves) }]
    if (id === "zones") return [open("zones"), settingsE]
    if (id === "launchpad" || id === "search") return [{ label: Tr.t("Open"), run: function() { toggleCard(id, sn) } }]
    if (id === "power") return [{ label: Tr.t("Lock"), run: function() { runAction(["omarchy-system-lock"]) } },
      { label: Tr.t("Open the power menu"), run: function() { toggleCard("power", sn) } }]
    return [open(id), settingsE]
  }
  property var menuItem: null
  property var hoveredWin: null
  function openMenu(item) { menuItem = item; hoveredWin = null; menuFor = item ? item.id : "" }
  function closeMenu() { menuFor = ""; menuItem = null; hoveredWin = null; updMenuFor = "" }

  // ---- the dock: one panel per connected screen. Icons shrink to fit THAT screen (portrait / 3rd monitor) ----
  readonly property var toolsLeft: [
    { id: "search",    icon: "search",       tip: Tr.t("Search") },
    { id: "launchpad", icon: "launchpad",    tip: Tr.t("All apps") },
    { id: "shot",      icon: "screenshot",   tip: Tr.t("Screenshot") },
    { id: "snap",      icon: "snap",         tip: Tr.t("Snap layouts") },
    { id: "zones",     icon: "displays",     tip: Tr.t("Custom layouts (1-4 zones per screen)") }
  ]
  readonly property var toolsMid: [
    { id: "calc",      icon: "calculator",   tip: Tr.t("Calculator") },
    { id: "notes",     icon: "notes",        tip: Tr.t("Notes") },
    { id: "radio",     icon: "radio",        tip: Tr.t("1UP Radio") },
    { id: "scroller",  icon: "scroller",     tip: Tr.t("Desktop widgets: crypto, stocks, flights, sports") },
    { id: "rabbit-ears", icon: "rabbit-ears", tip: Tr.t("Rabbit Ears") },
    { id: "wallpaper", icon: "wallpaper",    tip: Tr.t("Wallpapers") },
    { id: "saver",     icon: "screensaver",  tip: Tr.t("Screensavers") },
    { id: "desktop",   icon: "show-desktop", tip: Tr.t("Show desktop") },
    { id: "lock",      icon: "lock",         tip: Tr.t("Lock screen") },
    { id: "trash",     icon: "trash",        tip: Tr.t("Trash") },
    { id: "lanmouse",  icon: "lanmouse",     tip: Tr.t("Share mouse & keyboard") }
  ]
  readonly property var toolsRight: [
    { id: "calendar",  icon: "calendar",     tip: Tr.t("Calendar") },
    { id: "settings",  icon: "settings",     tip: Tr.t("Settings") },
    { id: "power",     icon: "power",        tip: Tr.t("Power") }
  ]
  property string hoverTip: ""
  function cardObj(id) { return cardMap()[id] || null }
  function toggleCard(id, screenName, cx) {
    Where.screenName = screenName
    Where.edge = edgeOfName(screenName)
    Where.anchorX = (typeof cx === "number" && isFinite(cx)) ? cx : -1
    if (id === "search") { launchpad.open = true; launchpad.focusSearch(); return }
    if (id === "scroller") { openToolMenu("scroller", "Desktop widgets", screenName); return }
    if (id === "snap") { snapPicker.openFor(Where.screen(), null); return }
    if (id === "desktop") { hy.showDesktop(); return }
    if (id === "lock") { runAction(["omarchy-system-lock"]); return }
    if (id === "trash") { runAction([binDir + "/sd-launch", "--path", "trash:///"]); return }
    if (id === "rabbit-ears") { openRabbitEars(); return }
    if (id === "shot" && shot.recording) { shot.stopRecording(); return }   // click the camera while recording = stop
    var c = cardObj(id)
    if (!c) { sayToast(id + " is not available in this build"); log("toggleCard: no card " + id); return }
    // one card at a time: close the others first so panels never stack on each other
    var all = cardMap(), k
    for (k in all) if (all[k] && all[k] !== c && all[k].open === true && all[k].pinned !== true) all[k].open = false
    c.open = !c.open
    log("toggleCard " + id + " on " + screenName + " -> " + (c.open ? "open" : "closed"))
  }
  // Rabbit Ears is its own app (the free-TV player). Click only: focus it if it is open, else start it.
  // Never launched by the dock on its own. Not installed -> one honest line, nothing else.
  function openRabbitEars() {
    // focus the window if Rabbit Ears is already open, else let sd-rabbit start the NEW app (2.0 or newer). It never opens an older one.
    var ts = Hyprland.toplevels.values
    for (var i = 0; i < ts.length; i++) {
      var id = ts[i].wayland ? (ts[i].wayland.appId || "") : ""
      if (id.toLowerCase().indexOf("rabbit") >= 0) { focusWin(ts[i]); return }
    }
    rabbitCmd.run(["sd-rabbit", "launch"])
  }
  Cmd { id: rabbitCmd; root: root; tag: "rabbit-ears"
    onDone: function(d, ok) { if (ok && d && d.ok) log("rabbit-ears " + d.version + ": started on click"); else sayToast((d && d.msg) ? d.msg : "Rabbit Ears could not be started") } }
  Process { id: actionRunner; stderr: StdioCollector { onStreamFinished: if (text.length) root.log("action stderr: " + text.trim()) } }
  function runAction(cmd) { actionRunner.command = cmd; actionRunner.running = true }

  // A screen whose dock you switched off keeps a small, quiet handle at the bottom edge: point at it and "Show the dock here" appears, click and the dock is
  // back. (Before this, a dock switched off by one stray click in Settings left nothing on that screen to bring it back.)
  function dockOffByUser(s) { var st = stateOf(s); return dockStateKnown && !!st && st.visible === false }
  Variants {
    model: Quickshell.screens
    PanelWindow {
      id: dh
      required property var modelData
      screen: modelData
      visible: root.dockOffByUser(modelData)
      anchors { bottom: true }
      implicitWidth: 240; implicitHeight: 40
      exclusionMode: ExclusionMode.Ignore
      color: "transparent"
      WlrLayershell.namespace: "snapdock-dock-handle"
      WlrLayershell.layer: WlrLayer.Top
      mask: Region { item: hit }
      Item { id: hit; anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; width: 200; height: 34
        Rectangle {
          id: pill
          anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 4
          width: ma.containsMouse ? 180 : 56; height: ma.containsMouse ? 28 : 6; radius: height / 2
          color: ma.containsMouse ? "#e61c2236" : "#40ffffff"; border.width: ma.containsMouse ? 1 : 0; border.color: "#334c9bff"
          Behavior on width { NumberAnimation { duration: 120 } }
          Behavior on height { NumberAnimation { duration: 120 } }
          Text { visible: ma.containsMouse; anchors.centerIn: parent; text: Tr.t("Show the dock here"); color: "#ffffff"; font.pixelSize: 12; font.weight: Font.Medium }
        }
        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.openDock(dh.modelData.name) }
      }
    }
  }

  Variants {
    model: Quickshell.screens
    PanelWindow {
      id: win
      required property var modelData
      screen: modelData
      visible: root.dockShown(modelData)
      readonly property bool portrait: modelData.height > modelData.width
      readonly property var lay: root.layoutOf(modelData)
      readonly property string edge: lay.edge
      readonly property bool vert: edge === "left" || edge === "right"
      readonly property bool compact: lay.role === "compact"
      // a compact dock keeps what you need on a narrow screen: pinned apps that are open, the main tools, the clock and Settings/Power
      readonly property var keepTools: ["search", "launchpad", "shot", "snap", "radio", "calendar", "settings", "power", "desktop", "lock"]
      readonly property var hiddenBtn: Array.isArray(root.settingsRaw["dockHidden"]) ? root.settingsRaw["dockHidden"] : []
      function tools(list) { var l = list.filter(function(t) { return hiddenBtn.indexOf(t.id) < 0 || t.id === "settings" }); return compact ? l.filter(function(t) { return keepTools.indexOf(t.id) >= 0 }) : l }
      readonly property var appsShown: compact ? root.items.filter(function(i) { return !i.pinned || (i.wins && i.wins.length > 0) || i.id === root.storeId }) : root.items
      readonly property var tL: tools(root.toolsLeft)
      readonly property var tM: tools(root.toolsMid)
      readonly property var tR: tools(root.toolsRight)
      readonly property int count: appsShown.length + tL.length + tM.length + tR.length + (compact ? 2 : 3)
      // How many icon-widths the whole row needs: every icon is 1.2 wide (the icon + its gap); on top of that the clock block (clock + weather +
      // temperature, about 3.7), the fuel gauge (1.2, full docks only) and the dividers. The old estimate counted the clock block as ONE icon, so
      // on a crowded screen the first and last icons ended up outside the screen.
      readonly property real rowSlots: (appsShown.length + tL.length + tM.length + tR.length) * 1.2 + (compact ? 4.9 : 6.4)
      readonly property real along: vert ? modelData.height : modelData.width
      // shrink to fit this screen along the dock's own axis (never longer than the screen); the user's size is the ceiling. The floor is 22 px: at 30 a
      // forced FULL dock with 5+ running apps on a 1080 px portrait screen was 3 px wider than the screen (found on the Dell 4 Dec).
      readonly property int sz: Math.max(22, Math.min(root.sizeNow(modelData), Math.floor((along * root.maxShare - 72) / rowSlots)))
      // Which PNG size to load: the physical pixels the biggest drawn copy needs (icon size x peak lens scale x the screen's
      // pixel ratio), rounded UP to a size that exists, so the GPU only ever shrinks an icon, never stretches one (stretching is
      // what made a magnified icon soft). Light mode keeps the small sizes only (memory). Missing big files fall back inside
      // DockIcon, so an icon that has no @192/@256/@512 yet still shows.
      readonly property real physNeed: sz * (1 + root.lensZoom) * (modelData.devicePixelRatio || 1)
      readonly property int bk: root.lite ? (sz <= 48 ? 48 : sz <= 64 ? 64 : sz <= 96 ? 96 : 128)
                                          : (physNeed <= 48 ? 48 : physNeed <= 64 ? 64 : physNeed <= 96 ? 96 : physNeed <= 128 ? 128 : physNeed <= 192 ? 192 : physNeed <= 256 ? 256 : 512)
      anchors { bottom: edge === "bottom"; top: edge === "top"; left: edge === "left"; right: edge === "right" }
      margins { bottom: edge === "bottom" ? 8 : 0; top: edge === "top" ? 34 : 0; left: edge === "left" ? 8 : 0; right: edge === "right" ? 8 : 0 }
      implicitWidth: vert ? faceH + 300 : Math.min(row.implicitWidth + 24, Math.max(120, modelData.width - 24))
      // a column dock is as thick as its widest cell (the clock block) needs, never thinner than the icons need
      // Every panel that slides out of this dock (menus, the Updates list, the expanded dock with names) is as wide as the DOCK allows, about 1.6 x its
      // thickness (150 to 180 px; 140 to 160 on a portrait screen): long words wrap, they never make the panel wider.
      readonly property real menuW: Math.round(portrait ? Math.min(160, Math.max(140, 1.6 * faceH)) : Math.min(180, Math.max(150, 1.6 * faceH)))
      readonly property real extraV: Math.max(60, menuW + 10 - faceH)      // the expanded column dock: names beside the icons
      readonly property real extraH: 32                                    // the expanded row dock: names (up to two lines) above / below the icons
      readonly property real labelW: vert ? extraV - 6 : 0
      readonly property int faceH: vert ? Math.max(sz + 22, Math.ceil(row.width) + 14) : sz + 22
      readonly property int waveRise: vert ? 0 : Math.round(root.lensZoom * (sz + 10)) + 2    // headroom for the biggest scaled icon (row docks only; the lens is for rows)
      onWaveXChanged: if (waveX < -9999) glideState.lastPill = null
      property real waveX: -100000          // the cursor x on THIS dock (one input for the whole dock); < -9999 = not over it
      implicitHeight: vert ? Math.min(row.implicitHeight + 24, Math.max(120, modelData.height - 80)) : faceH + 40 + waveRise
      // The space the dock reserves must NOT change when apps open or close: every snap zone is computed from it, so a reserve that
      // drifts by a pixel per new window moves the zones under windows already snapped. It is sized from the PINNED icons only
      // (the stable part of the row); running-only icons may squeeze the row, but never the reserved band.
      readonly property int pinnedCount: { var n = 0; if (!compact) for (var i = 0; i < root.items.length; i++) if (root.items[i].pinned) n++; return n + tL.length + tM.length + tR.length + (compact ? 2 : 3) }
      readonly property int szStable: Math.max(22, Math.min(root.sizeNow(modelData), Math.floor((along * root.maxShare - 72) / (pinnedCount * 1.2 + (compact ? 3.9 : 3.4)))))
      exclusiveZone: Math.max(faceH, szStable + 22) + 8
      mask: Region { item: dockFace; Region { item: expandHandle } }
      color: "transparent"
      WlrLayershell.namespace: "snapdock"
      // QA: where the open menus are (window coordinates of this dock's layer) and what their gliding highlight is doing
      function qaMenuGeom() {
        var out = {}
        function one(name, p, col, gl) {
          if (!p || !p.visible) return
          var rows = []
          for (var i = 0; i < col.children.length; i++) { var c = col.children[i]; if (c.visible && c.height > 4) rows.push({ y: c.y + col.y, h: c.height, x: col.x, w: c.width }) }
          var g = p.contentItem.mapToGlobal(0, 0)
          out[name] = { rx: p.relativeX, ry: p.relativeY, gx: Math.round(g.x), gy: Math.round(g.y), wx: Math.round(p.contentItem.Window.window ? p.contentItem.Window.window.x : -1), wy: Math.round(p.contentItem.Window.window ? p.contentItem.Window.window.y : -1), w: p.width, h: p.height, pad: p.pad, p: Math.round(p.p * 100) / 100, face: [p.pad, p.pad, p.contentW, p.contentH], rows: rows,
                        glide: gl ? { hot: gl.hot !== null, top: Math.round(gl.topE), bot: Math.round(gl.botE), arrive: Math.round(gl.arrive * 100) / 100, shown: Math.round(gl.shown * 100) / 100, wf: Math.round(gl.wf * 100) / 100 } : null }
        }
        one("tool", toolPopup, tcol, tglide); one("win", menuPopup, menuCol, wglide); one("upd", updPopup, updMenu.col0 ? updMenu.col0 : menuCol, null)
        return JSON.stringify(out)
      }
      Component.onCompleted: { if (!root.dockWin) root.dockWin = win; root.dockWins = root.dockWins.concat([win]) }
      Component.onDestruction: root.dockWins = root.dockWins.filter(function(x) { return x !== win })

      // centre x of a dock item in screen pixels (the dock is centred on its screen), so a card can open right above the icon that was clicked
      function iconCx(item) { if (vert) { var q = item.mapToItem(dockFace, 0, item.height / 2); return (modelData.height - height) / 2 + q.y } var p = item.mapToItem(dockFace, item.width / 2, 0); return (modelData.width - width) / 2 + p.x }
      property alias face: dockFace
      // ---- expand: the face grows away from the screen edge (width for a column, height for a row), THEN the names fade in, 20 ms apart ----
      readonly property bool expanded: root.expandOn && root.dockExpanded
      property bool growOn: false
      property bool labelsOn: false
      property real growT: growOn ? 1 : 0
      Behavior on growT { enabled: root.fx; NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
      readonly property real extra: growT * (vert ? extraV : extraH)
      onExpandedChanged: { if (expanded) { shrinkT.stop(); growOn = true; lblT.restart() } else { lblT.stop(); labelsOn = false; shrinkT.restart() } }
      Timer { id: lblT; interval: root.fx ? 200 : 0; onTriggered: win.labelsOn = true }
      Timer { id: shrinkT; interval: root.fx ? 170 : 0; onTriggered: win.growOn = false }
      property alias glideA: gpA
      property alias glideH: gpH
      property alias rowItem: row
      property alias lensRef: dockLens
      property alias wideGrab: wideGrab
      ShaderEffectSource {   // QA only (waveShot): the face plus 44 px of headroom, so a picture shows the full lift
        id: wideGrab
        sourceItem: dockFace; sourceRect: Qt.rect(0, -win.waveRise - 6, dockFace.width, dockFace.height + win.waveRise + 6)
        width: dockFace.width; height: dockFace.height + win.waveRise + 6; visible: false; live: false
      }
      Rectangle {
        id: dockFace
        // placed by x / y, NOT by anchors: switching a dock's edge live toggled the anchors and left the face at the old edge's size
        // (an empty slab, found in the motion lab; the same on the shipped build)
        width: win.vert ? win.faceH + win.extra : parent.width
        height: win.vert ? parent.height : win.faceH + win.extra
        x: win.edge === "right" ? parent.width - width : 0
        y: win.edge === "bottom" ? parent.height - height : 0
        radius: 20
        color: root.glassEff === "off" ? (win.growOn ? "#f212141c" : "#cc12141c") : "transparent"; border.color: root.glassEff === "off" ? "#33ffffff" : "transparent"; border.width: 1
        Loader { anchors.fill: parent; active: root.glassEff !== "off"; sourceComponent: GlassFace { tone: root.glassEff; radius: 20 } }
        // ONE pointer input for the whole dock (not per icon). Disabled when the wave is off, so it costs nothing then.
        HoverHandler {
          id: waveHover
          enabled: (root.lensZoom > 0 || root.glideMode !== "off") && !win.vert && !win.growOn
          onPointChanged: { var x = Math.round(point.position.x); if (x !== win.waveX) win.waveX = x }
          onHoveredChanged: if (!hovered) win.waveX = -100000
        }
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.RightButton; onClicked: function(m) { root.anchorPoint(dockFace, m.x, m.y); root.openToolMenu("dock", "Dock on " + win.modelData.name, win.modelData.name) } }
        DockLens { id: dockLens; ref: dockFace; row: row; pointerX: win.waveX; onRelaid: { if (waveHover.hovered) { var px = Math.round(waveHover.point.position.x); if (px !== win.waveX) win.waveX = px } } zoom: (win.vert || win.growOn) ? 0 : root.lensZoom; size: win.sz }
        // gliding pills (off unless Settings > Dock motion is on): one behind the focused app, one that follows the pointer
        // Which icon the pointer is over, for the gliding highlight and the label, taken from the ONE dock-wide pointer input and the icons' RESTING cells.
        // (The per-icon mouse areas follow the magnifier: while the wave moves the icons under a pointer that has stopped, Qt does not re-send "entered",
        // so the dock lost the hovered icon and the highlight stayed behind or vanished. 6 of 14 fast sweeps on the Dell ended with no hover at all.)
        function iconAtX(x) {
          if (x < -9999) return null
          var best = null, bd = 1e9
          for (var i = 0; i < row.children.length; i++) {
            var c = row.children[i]
            if (!c || c.glide === undefined || !c.visible || c.width <= 0) continue
            var d = Math.abs(x - (row.x + c.x + c.width / 2))
            if (d < bd) { bd = d; best = c }
          }
          if (best && bd <= best.width * 0.75) return best
          // not over an app / tool icon: over the clock, the weather or the gauge (tiles that are not icons)? the pill goes to THAT tile, it never jumps away
          for (var j = 0; j < row.children.length; j++) {
            var t = row.children[j]
            if (!t || !t.visible || t.width <= 2 || t.height <= 2) continue
            var l = row.x + t.x
            if (x >= l && x <= l + t.width) return t
          }
          return null
        }
        QtObject { id: glideState; property Item hoverItem: null; property Item focusItem: null; property real toolAlong: -1
          readonly property Item pillItem: (root.glideMode !== "off" && waveHover.enabled) ? dockFace.iconAtX(win.waveX) : hoverItem
          // the last thing the pointer was on while it is still on the dock: between two icons the pill stays where it was instead of running back to the focused app
          property Item lastPill: null
          onPillItemChanged: if (pillItem) lastPill = pillItem }   // toolAlong: position along the dock of a hovered clock / weather / gauge (they are not DockIcons), -1 = none
        HoverHandler { id: faceHover }
        // the expand handle: a small nub on the dock's inner edge near its start; tooltip "Expand" / "Collapse"
        Rectangle {
          id: expandHandle; objectName: "expandHandle"
          visible: root.expandOn
          readonly property real thin: 14
          readonly property real len: 40
          width: !root.expandOn ? 0 : win.vert ? thin : len; height: !root.expandOn ? 0 : win.vert ? len : thin
          radius: 6; color: handleHover.hovered ? "#d92c3447" : "#a62c3447"; border.width: 1; border.color: "#66ffffff"
          x: win.vert ? (win.edge === "left" ? dockFace.width - 2 : -thin + 2) : (root.rtl ? dockFace.width - len - 18 : 18)
          y: win.vert ? 18 : (win.edge === "bottom" ? -thin + 2 : dockFace.height - 2)
          opacity: (faceHover.hovered || handleHover.hovered || win.expanded) ? 1 : 0.45
          Behavior on opacity { enabled: root.fx; NumberAnimation { duration: 160 } }
          Text {
            anchors.centerIn: parent; color: "#f2ffffff"; font.pixelSize: 8
            text: { var out = win.edge === "bottom" ? "\u25B2" : win.edge === "top" ? "\u25BC" : win.edge === "left" ? "\u25B6" : "\u25C0"
                    var back = win.edge === "bottom" ? "\u25BC" : win.edge === "top" ? "\u25B2" : win.edge === "left" ? "\u25C0" : "\u25B6"
                    return win.expanded ? back : out }
          }
          HoverHandler { id: handleHover; onHoveredChanged: root.hoverTip = hovered ? (win.expanded ? "Collapse" : "Expand") : "" }
          MouseArea { anchors.fill: parent; anchors.margins: -4; onClicked: root.toggleExpanded() }
        }
        NeonRim { anchors.fill: parent; z: 0; edge: win.edge; visible: root.dockStyle === "wave" && !gpA.shown }
        NeonRingRim { anchors.fill: parent; z: 0; visible: root.dockStyle === "neon" }
        GlidePill {
          anchors.fill: parent; z: 0
          id: gpA
          kind: "active"; railInner: root.dockStyle !== "wave"; look: root.dockStyle === "glassA" ? "a" : root.dockStyle === "glassB" ? "b" : root.dockStyle === "glassC" ? "c" : root.dockStyle === "glassD" ? "d" : root.dockStyle === "wave" ? "e" : root.dockStyle === "neon" ? "f" : (root.glide === "plate" ? "plate" : "tab"); edge: win.edge; vert: win.vert
          target: root.glideMode !== "off" ? (root.dockStyle === "wave" ? (glideState.pillItem || (win.waveX > -9999 ? glideState.lastPill : null) || glideState.focusItem) : glideState.focusItem) : null; row: row; animate: root.fx
          faceW: dockFace.width; faceH: dockFace.height; span: win.growOn
          tabTop: root.glass === "smoke" ? "#e6ffffff" : root.glass === "cobalt" ? "#f0ffffff" : "#d9ffffff"
          tabBot: root.glass === "smoke" ? "#b3d3dff5" : root.glass === "cobalt" ? "#bfcfe3ff" : "#a6dfeaff"
        }
        GlidePill {
          anchors.fill: parent; z: 0
          id: gpH
          kind: "hover"; look: root.dockStyle === "classic" ? "plate" : "a"; edge: win.edge; vert: win.vert
          target: (root.glideMode !== "off" && root.dockStyle !== "wave" && glideState.pillItem !== glideState.focusItem) ? glideState.pillItem : null; row: row; animate: root.fx
          faceW: dockFace.width; faceH: dockFace.height; span: win.growOn
        }
        Flow {
          id: row
          flow: win.vert ? Flow.TopToBottom : Flow.LeftToRight
          // the icons stay where they are relative to the screen edge while the face grows on its inner side
          anchors.horizontalCenter: parent.horizontalCenter; anchors.verticalCenter: parent.verticalCenter
          anchors.horizontalCenterOffset: win.vert ? (win.edge === "left" ? -win.extra / 2 : win.extra / 2) : 0
          anchors.verticalCenterOffset: win.vert ? 0 : (win.edge === "bottom" ? win.extra / 2 : -win.extra / 2)
          spacing: Math.max(4, Math.round(win.sz * 0.2))
          // ---- apps: pinned + running ----
          Repeater {
            model: win.appsShown
            delegate: DockIcon {
              id: di
              required property var modelData
              size: win.sz; bucket: win.bk; animations: root.fx; lens: dockLens
              label: root.niceName(modelData); labelsOn: win.labelsOn; dockEdge: win.edge; dockVert: win.vert; labelW: win.labelW
              glide: glideState; focused: root.glideMode !== "off" && modelData.wins.some(function(w) { return w.activated })
              badge: root.badgeFor(modelData); badgeId: modelData.id || ""
              glow: (root.marqueeGlow && modelData.id === "marquee-socials") ? "marquee-socials-glow" : ""
              icon: ""
              cursorSrc: modelData.id === "foot" && root.fx ? Qt.resolvedUrl("icons/foot-cursor@" + win.bk + ".png") : ""
              // a web shortcut with no brand art draws only its lettered disc (no generic window glyph underneath)
              source: (modelData.web && root.webIcons.indexOf((modelData.id || "").replace("web:", "")) < 0 && root.brandFor((modelData.id || "").replace("web:", ""), true) === "") ? Qt.resolvedUrl("icons/blank.png") : root.iconPath(modelData, win.bk)
              running: modelData.wins.length > 0
              onLeft: function() { Where.screenName = win.modelData.name; root.activate(modelData) }
              onRight: function() { root.anchorAt(di); Where.screenName = win.modelData.name; if (modelData.id === root.storeId && root.updatesOn) { root.updMenuFor = win.modelData.name } else root.openMenu(modelData) }
              onHovered: function(o) { root.hoverTip = o ? (modelData.name || modelData.id) : "" }
              Rectangle {   // web shortcut without a brand mark: the site's first letter on a chrome-rimmed disc
                visible: modelData.web ? root.webIcons.indexOf((modelData.id || "").replace("web:", "")) < 0 : false
                anchors.centerIn: parent; width: win.sz - 6; height: win.sz - 6; radius: width / 2
                gradient: Gradient { GradientStop { position: 0; color: "#3a4259" } GradientStop { position: 1; color: "#12151f" } }
                border.color: "#c9d2e6"; border.width: 2
                Text { textFormat: Text.PlainText; anchors.centerIn: parent; text: ((modelData.name || (modelData.id || "").replace("web:", "").replace("www.", "")).charAt(0) || "?").toUpperCase()
                  color: "#4CC2FF"; font { pixelSize: Math.round(win.sz * 0.5); bold: true } }
              }
            }
          }
          Rectangle { id: sep1; visible: !win.compact || 1 === 2 ; width: win.vert ? win.sz : 1; height: win.vert ? 1 : win.sz; color: "#33ffffff"; y: win.vert ? 0 : 4; transform: Translate { x: lfs1.x }
            LensFollow { id: lfs1; host: sep1; lens: dockLens } }
          Repeater {
            model: win.tL
            delegate: DockIcon {
              id: di
              required property var modelData
              size: win.sz; bucket: win.bk; animations: root.fx; lens: dockLens; glide: glideState
              label: modelData.tip || ""; labelsOn: win.labelsOn; dockEdge: win.edge; dockVert: win.vert; labelW: win.labelW
              icon: modelData.icon; active: { var c = root.cardObj(modelData.id); return c ? c.open === true : false }
              onHovered: function(o) { root.hoverTip = o ? modelData.tip : "" }
              onLeft: function() { root.toggleCard(modelData.id, win.modelData.name, win.iconCx(di)) }
              onRight: function() { root.anchorAt(di); root.openToolMenu(modelData.id, modelData.tip, win.modelData.name) }
            }
          }
          Rectangle { id: sep2; visible: !win.compact || 2 === 2 ; width: win.vert ? win.sz : 1; height: win.vert ? 1 : win.sz; color: "#33ffffff"; y: win.vert ? 0 : 4; transform: Translate { x: lfs2.x }
            LensFollow { id: lfs2; host: sep2; lens: dockLens } }
          Repeater {
            model: win.tM
            delegate: DockIcon {
              id: di
              required property var modelData
              size: win.sz; bucket: win.bk; animations: root.fx; lens: dockLens; glide: glideState
              label: modelData.tip || ""; labelsOn: win.labelsOn; dockEdge: win.edge; dockVert: win.vert; labelW: win.labelW
              icon: modelData.icon; active: { var c = root.cardObj(modelData.id); return c ? c.open === true : false }
              running: modelData.id === "radio" && widgets.radio && widgets.radio.playing === true
              onHovered: function(o) { root.hoverTip = o ? modelData.tip : "" }
              onLeft: function() { root.toggleCard(modelData.id, win.modelData.name, win.iconCx(di)) }
              onRight: function() { root.anchorAt(di); root.openToolMenu(modelData.id, modelData.tip, win.modelData.name) }
            }
          }
          Rectangle { id: sep3; visible: !win.compact || 3 === 2 ; width: win.vert ? win.sz : 1; height: win.vert ? 1 : win.sz; color: "#33ffffff"; y: win.vert ? 0 : 4; transform: Translate { x: lfs3.x }
            LensFollow { id: lfs3; host: sep3; lens: dockLens } }
          // ---- widgets: clock + weather, AI fuel gauge ----
          // The clock and the weather are TWO dock items (not one block): each has its own place in the row, its own lens cell, its own highlight and its own tooltip.
          Item {
            id: ctlClock
            readonly property real lensX: lfClock.x      // what a gliding pill needs from its target, like a DockIcon
            readonly property real lensS: lfClock.s
            visible: win.hiddenBtn.indexOf("clock") < 0
            width: Math.max(win.sz, clockFace.implicitWidth + 8); height: win.sz + 10
            LensFollow { id: lfClock; host: ctlClock; lens: dockLens }
            transform: [ Translate { x: lfClock.x }, Scale { origin.x: ctlClock.width / 2; origin.y: ctlClock.height; xScale: lfClock.s; yScale: lfClock.s } ]
            Item {
              id: clockCell; width: clockFace.implicitWidth; height: win.sz; anchors.centerIn: parent
              ClockFace { id: clockFace; objectName: "clockFace"; anchors.centerIn: parent; size: win.sz; style: root.clockStyle; h24: root.clock24h; now: widgets.now }
            }
            MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton; hoverEnabled: true
              onEntered: { root.hoverTip = "Clock"; glideState.toolAlong = win.vert ? mapToItem(dockFace, 0, height / 2).y : mapToItem(dockFace, width / 2, 0).x }
              onExited: { root.hoverTip = ""; glideState.toolAlong = -1 }
              onClicked: function(m) { if (m.button === Qt.RightButton) { root.anchorAt(ctlClock); root.openToolMenu("clock", "Clock & weather", win.modelData.name) } else root.toggleCard("clock", win.modelData.name, win.iconCx(ctlClock)) } }
          }
          Item {
            id: ctlWx
            readonly property real lensX: lfWx.x
            readonly property real lensS: lfWx.s
            visible: win.hiddenBtn.indexOf("clock") < 0
            width: Math.max(win.sz, wxGlyph.implicitWidth + 8); height: win.sz + 10
            LensFollow { id: lfWx; host: ctlWx; lens: dockLens }
            transform: [ Translate { x: lfWx.x }, Scale { origin.x: ctlWx.width / 2; origin.y: ctlWx.height; xScale: lfWx.s; yScale: lfWx.s } ]
            Item {
              id: wxCell; width: wxGlyph.implicitWidth; height: win.sz; anchors.centerIn: parent
              WeatherGlyph { id: wxGlyph; anchors.centerIn: parent; showTemp: !win.vert; size: Math.round(win.sz * 1.3)
                code: widgets.wxCode; isDay: widgets.wxIsDay; temp: widgets.weatherText; stale: widgets.weather ? widgets.weather.stale === true : false }
            }
            MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton; hoverEnabled: true
              onEntered: { root.hoverTip = widgets.weatherTip; glideState.toolAlong = win.vert ? mapToItem(dockFace, 0, height / 2).y : mapToItem(dockFace, width / 2, 0).x }
              onExited: { root.hoverTip = ""; glideState.toolAlong = -1 }
              onClicked: function(m) { if (m.button === Qt.RightButton) { root.anchorAt(ctlWx); root.openToolMenu("clock", "Clock & weather", win.modelData.name) } else root.toggleCard("weather", win.modelData.name, win.iconCx(ctlWx)) } }
          }
          Item {
            id: ctlFuel
            readonly property real lensX: lfFuel.x
            readonly property real lensS: lfFuel.s
            visible: !win.compact && win.hiddenBtn.indexOf("fuel") < 0
            width: win.sz; height: win.sz + 10
            LensFollow { id: lfFuel; host: ctlFuel; lens: dockLens }
            transform: [ Translate { x: lfFuel.x }, Scale { origin.x: ctlFuel.width / 2; origin.y: ctlFuel.height; xScale: lfFuel.s; yScale: lfFuel.s } ]
            FuelDial { size: win.sz; level: widgets.fuelLevel; animate: root.fx }
            MouseArea { anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton; onEntered: { root.hoverTip = "AI fuel gauge"; glideState.toolAlong = win.vert ? mapToItem(dockFace, 0, height / 2).y : mapToItem(dockFace, width / 2, 0).x }
              onExited: { root.hoverTip = ""; glideState.toolAlong = -1 }
              onClicked: function(m) { if (m.button === Qt.RightButton) { root.anchorAt(ctlFuel); root.openToolMenu("fuel", "AI fuel gauge", win.modelData.name) } else root.toggleCard("fuel", win.modelData.name, win.iconCx(ctlFuel)) } }
          }
          Repeater {
            model: win.tR
            delegate: DockIcon {
              id: di
              required property var modelData
              size: win.sz; bucket: win.bk; animations: root.fx; lens: dockLens; glide: glideState
              label: modelData.tip || ""; labelsOn: win.labelsOn; dockEdge: win.edge; dockVert: win.vert; labelW: win.labelW
              icon: modelData.icon; active: { var c = root.cardObj(modelData.id); return c ? c.open === true : false }
              onHovered: function(o) { root.hoverTip = o ? modelData.tip : "" }
              onLeft: function() { root.toggleCard(modelData.id, win.modelData.name, win.iconCx(di)) }
              onRight: function() { root.anchorAt(di); root.openToolMenu(modelData.id, modelData.tip, win.modelData.name) }
            }
          }
        }
        // hover label on the side of the dock that faces the screen (away from the screen edge), centred on the hovered item
        // (placed by x / y from the item's drawn position; the first version used anchors and came out with a negative size)
        Rectangle {
          id: tipBox
          objectName: "hoverTip"
          readonly property Item hi: glideState.pillItem
          readonly property bool ok: root.hoverTip !== "" && root.toast === "" && !win.growOn
          visible: ok
          width: tipText.implicitWidth + 16; height: tipText.implicitHeight + 10; radius: 8
          color: "#e61a1c26"; border.color: "#33ffffff"; border.width: 1
          readonly property real along: {
            var h = hi
            if (root.glideMode === "off") return (win.vert ? dockFace.height : dockFace.width) / 2
            if (!h) return glideState.toolAlong >= 0 ? glideState.toolAlong : (win.vert ? dockFace.height : dockFace.width) / 2
            var v = win.vert ? row.y + h.y + h.height / 2 : row.x + h.x + h.width / 2 + h.lensX
            return Math.max(10, Math.min((win.vert ? dockFace.height : dockFace.width) - 10, v))
          }
          x: win.vert ? (win.edge === "left" ? dockFace.width + 10 : -width - 10) : Math.max(0, Math.min(parent.width - width, along - width / 2))
          y: win.vert ? Math.max(0, Math.min(parent.height - height, along - height / 2)) : (win.edge === "bottom" ? -height - 6 - win.waveRise : dockFace.height + 6)
          Text { textFormat: Text.PlainText; id: tipText; anchors.centerIn: parent; text: root.hoverTip; color: "#ffffff"; font.pixelSize: 12 }
        }
        // transient toast (refusal / notice)
        Text {
          anchors { horizontalCenter: win.vert ? undefined : parent.horizontalCenter; verticalCenter: win.vert ? parent.verticalCenter : undefined
            bottom: win.edge === "bottom" ? parent.top : undefined; top: win.edge === "top" ? parent.bottom : undefined
            left: win.edge === "left" ? parent.right : undefined; right: win.edge === "right" ? parent.left : undefined
            bottomMargin: 6 + win.waveRise; topMargin: 6; leftMargin: 10; rightMargin: 10 }
          visible: root.toast !== ""
          text: root.toast; color: "#ffffff"; font.pixelSize: 12
          Rectangle { anchors.fill: parent; anchors.margins: -5; z: -1; radius: 8; color: "#dd2a1f24"; border.color: "#44ff6666"; border.width: 1 }
        }
      }

      // ---- right-click menu for the dock's tools ----
      SlidePopup {
        id: toolPopup
        want: root.toolMenuFor !== "" && Where.screenName === win.modelData.name
        motion: Where.motion
        edge: win.edge; target: root.popAnchor
        anchor.window: win
        grabFocus: true
        contentW: win.menuW
        contentH: tcol.implicitHeight + 16
        onVisibleChanged: if (!visible) root.closeToolMenu()
        Rectangle {
          anchors.fill: parent; radius: 12; color: Where.glassMenus ? "transparent" : "#f4181a24"; border.color: "#44ffffff"; border.width: Where.glassMenus ? 0 : 1
          LayoutMirroring.enabled: root.rtl && Where.glassMenus; LayoutMirroring.childrenInherit: true
          MenuGlass { anchors.fill: parent; visible: Where.glassMenus; edge: win.edge; z: -1 }
          MenuGlide { id: tglide; visible: Where.glassMenus; rtl: root.rtl }
          Column {
            id: tcol
            x: 6; y: 8; width: parent.width - 12; spacing: 2
            Text { textFormat: Text.PlainText; width: parent.width; horizontalAlignment: Text.AlignLeft; leftPadding: (Where.glassMenus && root.rtl) ? 0 : (Where.glassMenus ? Where.textX : 8); rightPadding: (Where.glassMenus && root.rtl) ? Where.textX : 0; bottomPadding: 4; wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight; text: root.toolMenuTitle; color: "#99ffffff"; font { pixelSize: 11; weight: Font.DemiBold } }
            Repeater {
              model: root.toolMenuFor !== "" ? root.toolMenuEntries : root.lastToolEntries
              delegate: Item {
                id: trow
                required property var modelData
                required property int index
                opacity: toolPopup.rowAmt(index + 1)
                width: tcol.width; height: modelData.sep === true ? 9 : Math.max(Where.glassMenus ? Where.rowH : 28, tml.need)
                Rectangle { visible: modelData.sep === true; anchors.centerIn: parent; width: parent.width - 16; height: 1; color: "#22ffffff" }
                readonly property bool lit: Where.glassMenus && tglide.hot === trow
                Rectangle { visible: modelData.sep !== true; anchors.fill: parent; radius: 8; color: tm.containsMouse && !Where.glassMenus ? (modelData.danger ? "#55ff5555" : "#2a3346") : "transparent" }
                MenuLabel { id: tml; visible: modelData.sep !== true; anchors.fill: parent; lead: Where.glassMenus ? Where.textX : 10; label: modelData.label || ""; sub: modelData.sub || ""; danger: modelData.danger === true
                  labelOpacity: Where.glassMenus ? (trow.lit ? 0.92 + 0.08 * tglide.arrive : 0.92) : 1; subOpacity: Where.glassMenus ? (trow.lit ? 0.64 + 0.36 * tglide.arrive : 0.64) : 1 }
                MenuGlyph { visible: Where.glassMenus && modelData.sep !== true; anchors { left: parent.left; leftMargin: Where.slotCX - 9; verticalCenter: parent.verticalCenter } lit: trow.lit; checked: (modelData.sub || "").indexOf("\u2713") >= 0; danger: modelData.danger === true }
                MouseArea { id: tm; visible: modelData.sep !== true; anchors.fill: parent; hoverEnabled: true
                  onContainsMouseChanged: if (Where.glassMenus) { if (containsMouse) tglide.enter(trow, modelData.danger === true); else tglide.leave(trow) }
                  onClicked: { var f = modelData.run, before = root.toolMenuEntries; root.closeToolMenu(); if (f) { try { f() } catch (e) { root.log("menu action failed: " + e) } } } }
              }
            }
          }
        }
      }

      // ---- window menu (minimize / maximize / close / snap zones) ----
      SlidePopup {   // the Store icon's updates menu (right-click on the Omarchy Store icon)
        id: updPopup
        want: root.updMenuFor === win.modelData.name && root.updatesOn
        motion: Where.motion
        edge: win.edge; target: root.popAnchor
        anchor.window: win
        grabFocus: true
        contentW: win.menuW
        contentH: updMenu.implicitHeight
        // closing the popup (click elsewhere / Esc) clears the state. A QA call keeps it so the open state can be read in a locked session
        // where the popup's focus grab is refused and it closes at once.
        onVisibleChanged: if (!visible && root.updMenuFor === win.modelData.name && !root.qaKeepMenu) root.updMenuFor = ""
        UpdatesMenu { id: updMenu; root: root; width: win.menuW; opacity: updPopup.rowAmt(0) }
      }
      SlidePopup {
        id: menuPopup
        want: root.menuFor !== "" && root.menuItem !== null && root.updMenuFor === "" && Where.screenName === win.modelData.name
        motion: Where.motion
        edge: win.edge; target: root.popAnchor
        anchor.window: win
        grabFocus: true
        contentW: win.menuW
        contentH: menuCol.implicitHeight + 16
        onVisibleChanged: if (!visible) root.closeMenu()
        Rectangle {
          anchors.fill: parent; radius: 14
          color: Where.glassMenus ? "transparent" : "#ee1a1c26"; border.color: "#33ffffff"; border.width: Where.glassMenus ? 0 : 1
          LayoutMirroring.enabled: root.rtl && Where.glassMenus; LayoutMirroring.childrenInherit: true
          MenuGlass { anchors.fill: parent; visible: Where.glassMenus; edge: win.edge; z: -1 }
          MenuGlide { id: wglide; visible: Where.glassMenus; rtl: root.rtl }
          Column {
            id: menuCol
            opacity: menuPopup.rowAmt(0)
            x: 8; y: 8; width: parent.width - 16; spacing: 6
            Text {   // header
              width: parent.width; elide: Text.ElideRight; color: "#ffffff"; horizontalAlignment: Text.AlignLeft; leftPadding: (Where.glassMenus && Where.rtl) ? 0 : (Where.glassMenus ? Where.textX : 0); rightPadding: (Where.glassMenus && Where.rtl) ? Where.textX : 0
              font.pixelSize: 13; font.weight: Font.DemiBold
              text: root.menuItem ? root.menuItem.name : ""
            }
            Repeater {
              model: root.menuItem ? root.menuItem.wins : []
              delegate: Item {
                required property var modelData
                id: wrow
                width: menuCol.width; height: 8 + wtitle.implicitHeight + 6 + 30 + 8      // the window's name (wraps, two lines at most), then its three buttons under it
                Rectangle { anchors.fill: parent; radius: 8; color: modelData === root.hoveredWin && !Where.glassMenus ? "#2a3346" : "transparent" }
                Text {
                  id: wtitle
                  textFormat: Text.PlainText
                  anchors { left: parent.left; leftMargin: Where.glassMenus ? Where.textX : 8; right: parent.right; rightMargin: 8; top: parent.top; topMargin: 8 }
                  wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight; horizontalAlignment: Text.AlignLeft;
                  color: modelData.activated ? "#ffffff" : "#99ffffff"; font.pixelSize: 12
                  text: (root.isMinimized(modelData) ? "– " : "") + (modelData.title || modelData.wayland.appId)
                }
                MenuGlyph { visible: Where.glassMenus && true; anchors { left: parent.left; leftMargin: Where.slotCX - 9; top: parent.top; topMargin: 6 } lit: wglide.hot === wrow; checked: modelData.activated === true; danger: false }
                Row {
                  z: 2   // above the row's own mouse area (declared below it): otherwise a click on minimize / maximize / close only focuses the window
                  anchors.left: parent.left; anchors.leftMargin: 0; anchors.right: parent.right; anchors.rightMargin: 0; anchors.bottom: parent.bottom; anchors.bottomMargin: 8; spacing: 6
                  readonly property real bw: Math.floor((width - 12) / 3)
                  MenuBtn { width: parent.bw; sym: "–"; tip: Tr.t("minimize"); onClicked: { root.minimizeWin(modelData); root.closeMenu() } }
                  MenuBtn { width: parent.bw; sym: root.isMaximized(modelData) ? "❐" : "▢"; tip: Tr.t("maximize/restore"); onClicked: { root.isMaximized(modelData) ? root.unmaximizeWin(modelData) : root.maximizeWin(modelData); root.closeMenu() } }
                  MenuBtn { width: parent.bw; sym: "✕"; tip: Tr.t("close"); onClicked: { root.closeWin(modelData); root.closeMenu() } }
                }
                MouseArea {   // focus / select the window
                  anchors.fill: parent; hoverEnabled: true
                  onContainsMouseChanged: if (Where.glassMenus) { if (containsMouse) wglide.enter(wrow, false); else wglide.leave(wrow) }
                  onEntered: root.hoveredWin = modelData
                  onClicked: { root.focusWin(modelData); root.closeMenu() }
                }
              }
            }
            Text {   // snap row label
              visible: root.menuItem && root.menuItem.wins.length > 0
              width: parent.width; color: "#77ffffff"; font.pixelSize: 11; horizontalAlignment: Text.AlignLeft; leftPadding: (Where.glassMenus && Where.rtl) ? 0 : (Where.glassMenus ? Where.textX : 0); rightPadding: (Where.glassMenus && Where.rtl) ? Where.textX : 0
              text: Tr.t("Snap to zone")
            }
            Flow {   // the zone buttons wrap onto a second line instead of making the panel wider
              visible: root.menuItem && root.menuItem.wins.length > 0
              width: parent.width; spacing: 6
              readonly property real bw: Math.floor((width - 12) / 3)
              MenuBtn { width: parent.bw; sym: "◧"; tip: Tr.t("left half"); onClicked: { var t = root.hoveredWin || root.menuItem.wins[0]; root.snapZone(t, "left"); root.closeMenu() } }
              MenuBtn { width: parent.bw; sym: "◨"; tip: Tr.t("right half"); onClicked: { var t = root.hoveredWin || root.menuItem.wins[0]; root.snapZone(t, "right"); root.closeMenu() } }
              MenuBtn { width: parent.bw; sym: "▤"; tip: Tr.t("top half"); onClicked: { var t = root.hoveredWin || root.menuItem.wins[0]; root.snapZone(t, "top"); root.closeMenu() } }
              MenuBtn { width: parent.bw; sym: "▥"; tip: Tr.t("bottom half"); onClicked: { var t = root.hoveredWin || root.menuItem.wins[0]; root.snapZone(t, "bottom"); root.closeMenu() } }
              MenuBtn { width: parent.bw; sym: "⛶"; tip: Tr.t("maximize"); onClicked: { var t = root.hoveredWin || root.menuItem.wins[0]; root.snapZone(t, "maximize"); root.closeMenu() } }
              MenuBtn { width: parent.bw; sym: "↺"; tip: Tr.t("restore"); onClicked: { var t = root.hoveredWin || root.menuItem.wins[0]; root.snapZone(t, "restore"); root.closeMenu() } }
            }
            Item { width: 1; height: 4; visible: root.menuItem && root.menuItem.wins.length > 0 }
            Row {
              width: parent.width; spacing: 6
              readonly property real bw: Math.floor((width - 6) / 2)
              MenuBtn { width: parent.bw; sym: root.menuItem && root.menuItem.pinned ? "★" : "☆"; tip: root.menuItem && root.menuItem.pinned ? Tr.t("unpin") : Tr.t("pin"); onClicked: { root.settingsCmd([root.menuItem.pinned ? "unpin" : "pin", root.menuItem.id]); root.closeMenu() } }
              MenuBtn { width: parent.bw; sym: "▶"; tip: Tr.t("launch new"); onClicked: { if (root.menuItem && root.menuItem.entry) Quickshell.execDetached([root.binDir + "/sd-launch", String(root.menuItem.entry.id)]); root.closeMenu() } }
            }
            Repeater {   // re-open a dock closed on another monitor
              model: root.closedMonitors()
              delegate: Item {
                required property var modelData
                width: menuCol.width; height: Math.max(28, sdt.implicitHeight + 14)
                Rectangle { anchors.fill: parent; radius: 8; color: "#1c1f2b"; border.color: "#33ffffff"; border.width: 1 }
                Text { id: sdt; textFormat: Text.PlainText; anchors { verticalCenter: parent.verticalCenter; left: parent.left; leftMargin: 10; right: parent.right; rightMargin: 8 } wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight; horizontalAlignment: Text.AlignLeft; color: "#ffffff"; font.pixelSize: 12; text: Tr.t("Show dock on ") + modelData }
                MouseArea { anchors.fill: parent; onClicked: { root.openDock(modelData); root.closeMenu() } }
              }
            }
          }
        }
      }
    }
  }

  // ---- windows shared by the fixed controls ----
  Launchpad { id: launchpad; root: root }
  Shot { id: shot; root: root }
  Zones { id: zonesEditor; root: root }
  SnapPicker { id: snapPicker; root: root }
  property string shotPath: ""
  // QA: frames actually rendered while the sweeper runs (FrameAnimation fires once per rendered frame of the window)
  property var glideSamples: []
  // QA only: runs only while a trace was asked for
  FrameAnimation {
    id: glideRec
    property real t0: 0
    property real dur: 0
    running: false
    onTriggered: {
      var w = root.dockWin; if (!w) { running = false; return }
      var t = Date.now() - t0
      var s = root.glideSamples; s.push([t, Math.round(w.glideA.a0 * 10) / 10, Math.round(w.glideA.a1 * 10) / 10, Math.round(w.glideA.tA0 * 10) / 10, Math.round(w.glideA.tA1 * 10) / 10]); root.glideSamples = s
      if (t > dur) running = false
    }
  }
  property var frameStats: ({ n: 0, sum: 0, max: 0, over20: 0, over33: 0, secs: 0 })
  FrameAnimation {
    id: frameCounter
    running: sweeper.running
    onTriggered: {
      var ms = frameTime * 1000, f = root.frameStats
      if (ms <= 0 || ms > 1000) return
      f.n++; f.sum += ms; f.secs += ms / 1000; if (ms > f.max) f.max = ms; if (ms > 20) f.over20++; if (ms > 33.4) f.over33++
    }
  }
  Timer { id: shotTimer; interval: 40; onTriggered: { if (root.dockWin) { var p = root.shotPath; root.dockWin.wideGrab.grabToImage(function(r) { r.saveToFile(p) }) } } }
  Timer {   // QA sweep driver: runs only while waveSweep is active
    id: sweeper
    property real a: 0; property real b: 0; property real dur: 1000; property int passes: 1; property real t0: 0
    interval: 16; repeat: true
    onTriggered: {
      var t = (Date.now() - t0) / dur, k = Math.floor(t)
      if (k >= passes * 2) { running = false; if (root.dockWin) root.dockWin.waveX = -100000; return }
      var f = t - k; if (k % 2 === 1) f = 1 - f
      if (root.dockWin) root.dockWin.waveX = Math.round(a + (b - a) * f)
    }
  }
  // updData = the last sd-updates answer: {groups:{store,apps,system}, total, ok, apps:[...], system:[...], store:{...}}. The bubble shows `total` ONLY
  // when it is above 0 and the last check worked; a failure, an offline check or the switch being off means NO bubble (silent).
  property bool qaKeepMenu: false               // QA only
  property string updMenuFor: ""               // screen name of the dock whose Store icon was right-clicked ("" = menu closed)
  property var updData: ({})
  property bool updChecking: false
  property string updCheckingGroup: ""
  Cmd { id: updCmd; root: root; tag: "updates"
    onDone: function(d, ok) {
      root.updChecking = false
      if (ok && d && d.ok === true) { root.updData = d; root.updatesCount = Math.max(0, parseInt(d.total) || 0) }
      else if (ok && d && d.skipped) { /* battery / metered: keep what we knew */ }
      else { root.updatesCount = 0; if (ok && d) root.updData = d }
    } }
  Cmd { id: updOpen; root: root; tag: "updates-open"; wantJson: false }
  function checkUpdates(force) { if (updatesOn && !updChecking) { updChecking = true; updCheckingGroup = ""; updCmd.run(force ? ["sd-updates", "check", "--force"] : ["sd-updates", "check"]) } }
  // from the menu: re-check one group ("store" | "apps" | "system") or everything (""), always now
  function checkUpdatesGroup(g) { if (!updChecking) { updChecking = true; updCheckingGroup = g; updCmd.run(g === "" ? ["sd-updates", "check", "--force"] : ["sd-updates", "check", "--force", "--group", g]) } }
  function openStoreUpdates() { updOpen.run(["sd-updates", "open"]); closeMenu() }
  Timer {   // the only thing that ever starts a check by itself: once shortly after the dock starts, then every `updatesHours` hours; runs only while the bubble is on
    id: updTimer
    interval: root.updatesHours * 3600 * 1000; repeat: true; running: root.updatesOn
    onTriggered: root.checkUpdates(false)
  }
  Timer { id: updFirst; interval: 25000; running: root.updatesOn; onTriggered: root.checkUpdates(false) }          // not at the first frame: the dock's own start-up comes first
  onUpdatesOnChanged: if (!updatesOn) { updatesCount = 0; updData = ({}) }
  WindowControls { id: winCtl; root: root; picker: snapPicker }
  SettingsCard { id: settingsCard; root: root }
  DisplaysCard { id: displaysCard; root: root }
  Identify { id: identify; root: root }
  // put the layout the owner asked SnapDock to remember back in place once at start (does nothing when nothing is remembered or nothing drifted)
  Cmd { id: dispEnsure; root: root; tag: "displays-ensure"; onDone: function(d, ok) { if (ok && d && d.changed && d.changed.length) root.log("displays: " + JSON.stringify(d.changed)) } }
  Timer { interval: 6000; running: true; onTriggered: dispEnsure.run(["sd-displays", "ensure"]) }
  // a screen plugged in / out, or Hyprland reloading its config (a theme change does that), can move the screens back to where the config puts them:
  // three seconds after the last such event the remembered layout for exactly this set of screens is put back (only screens that drifted; nothing when
  // the Displays card is open and being edited). One cheap read of the screen list when nothing drifted.
  Timer { id: dispEnsureAgain; interval: 3000; onTriggered: if (!displaysCard.open && !displaysCard.pend) dispEnsure.run(["sd-displays", "ensure"]) }
  Connections { target: Hyprland; function onRawEvent(ev) { if (["monitoradded", "monitoraddedv2", "monitorremoved", "monitorremovedv2", "configreloaded"].indexOf(ev.name) >= 0) dispEnsureAgain.restart() } }
  CalcCard { id: calcCard; root: root }
  NotesCard { id: notesCard; root: root }
  CalendarCard { id: calendarCard; root: root }
  WallpaperCard { id: wallCard; root: root }
  ScreensaverCard { id: saverCard; root: root }
  ThemesCard { id: themesCard; root: root }
  TvCard { id: tvCard; root: root }
  LanMouseCard { id: lanMouseCard; root: root }
  HelpCard { id: helpCard; root: root }
  Widgets { id: widgets; root: root }
  ClockCard { id: clockCard; root: root }
  LooksCard { id: looksCard; root: root }
  FuelCard { id: fuelCard; root: root }
  WeatherCard { id: weatherCard; root: root }
  RadioCard { id: radioCard; root: root }
  RadioBar { id: radioBar; root: root; card: radioCard }
  PowerMenu { id: powerMenu; root: root }

  // local control socket (quickshell ipc): `snapdock card clock|fuel|radio|power|launchpad|shot|zones`
  IpcHandler {
    target: "snapdock"
    function openCard(name: string): string {
      settingsCard.pickKind = ""
      if (name.indexOf("settings:") === 0) { var sec = name.slice(9); name = "settings"; if (/^[a-z]{2,12}$/.test(sec)) settingsCard.openSection = sec }
      // "pick:crypto" (or stocks / flights / sports): Settings opens showing ONLY that choice, so the coins / stocks / teams are right there
      else if (/^pick:(crypto|stocks|flights|sports)$/.test(name)) { settingsCard.pickKind = name.slice(5); settingsCard.openSection = "scroller"; name = "settings" }
      var c = root.cardMap()[name]
      if (!c) return "unknown card " + name
      c.open = true
      return name + " open"
    }
    function card(name: string): string {
      // "settings:bar" opens Settings with that section unfolded (a link from anywhere, e.g. from the top bar, straight to the right page)
      if (name.indexOf("settings:") === 0) { var sec = name.slice(9); name = "settings"; if (/^[a-z]{2,12}$/.test(sec)) settingsCard.openSection = sec }
      var c = root.cardMap()[name]
      if (!c) return "unknown card " + name
      c.open = !c.open
      root.log("ipc card " + name + " -> " + (c.open ? "open" : "closed"))
      return name + (c.open ? " open" : " closed")
    }
    // render a card (or the dock) offscreen to a PNG - used for visual QA, independent of what covers the screen
    function grab(name: string, path: string): string {
      var c = name === "dock" ? root.dockWin : root.cardMap()[name]
      if (!c) return "unknown " + name
      c.face.grabToImage(function(r) { root.log("grab " + name + " -> " + path + " saved=" + r.saveToFile(path)) })
      return "grabbing"
    }
    // headless search: runs the real Launchpad search path and reports what it rendered
    function search(q: string): string { launchpad.open = true; launchpad.query = q; launchpad.onQuery(); return "searching" }
    function results(): string { return JSON.stringify({ open: launchpad.open, q: launchpad.query, mode: launchpad.mode, why: launchpad.modeWhy, n: launchpad.resultCount, rows: launchpad.rows.map(function(r) { return r.head ? "# " + r.title : r.section + ": " + r.item.title }) }) }
    // ---- QA probes (read-only except launchSlot): drive the REAL canon()/entryIndex/activate path ----
    // how a raw id (pin string, window class, launcher id) resolves through canon() + the index
    function resolve(raw: string): string {
      var e = root.entryFor(raw)
      return JSON.stringify({ raw: raw, canon: root.canon(raw), entry: e ? e.id : null, slot: root.idFor(raw) })
    }
    // every pinned (non-web) slot as the dock built it: entry null = a button that cannot launch
    function pinned(): string {
      return JSON.stringify(root.items.filter(function(i) { return i.pinned && !i.web }).map(function(i) { return { id: i.id, entry: i.entry ? i.entry.id : null } }))
    }
    // Quickshell's own lookup with a RAW id - the call Launchpad/search make (bypasses canon)
    function rawById(id: string): string { var e = DesktopEntries.byId(id); return JSON.stringify({ raw: id, entry: e ? e.id : null }) }
    // click a slot exactly as the dock does; reports which branch ran instead of only logging it
    function launchSlot(id: string): string {
      var it = root.items.find(function(x) { return x.id === id })
      if (!it) return "no slot " + id
      if (!it.web && it.wins.length === 0 && !it.entry) { root.activate(it); return "cannot launch: no desktop entry" }
      root.activate(it); return "activated"
    }
    function lastAutoHalve(): string { return root.lastAutoHalve }
    // ---- snap picker QA: drive the REAL picker code headlessly ----
    function pickerOpen(addr: string): string { var w = addr ? snapPicker.findWin(addr) : null; snapPicker.openFor(Quickshell.screens[0], w); return snapPicker.target ? "open target " + addr : "open (no target)" }
    function pickerPick(li: int, zi: int): string { return snapPicker.pick(li, zi) }
    function pickerAssist(addr: string): string { var w = snapPicker.findWin(addr); return w ? snapPicker.assist(w) : "no window " + addr }
    function pickerState(): string { return JSON.stringify({ open: snapPicker.open, stage: snapPicker.stage, next: snapPicker.nextZone, cands: snapPicker.cands.length, placed: snapPicker.placed, assistOnly: snapPicker.assistOnly, layout: snapPicker.layout ? snapPicker.layout.id : '', mon: snapPicker.screenObj ? snapPicker.screenObj.name : '' }) }
    // ---- multi-monitor QA: snap a window / fill a screen's zones exactly as the dock does ----
    // KEYBOARD / command line: `snapdock win <action>` acts on the FOCUSED window, whatever program it belongs to. Only the actions below exist;
    // anything else is refused. Bind it to keys in your own Hyprland config if you like (SnapDock never edits that file).
    function winKey(action: string): string {
      var A = String(action)
      var zones = ["left", "right", "top", "bottom", "tl", "tr", "bl", "br", "third1", "third2", "third3", "twothirdsA", "twothirdsB"]
      if (A === "unminimize") {
        var ts = Hyprland.toplevels.values, best = null
        for (var i = 0; i < ts.length; i++) if (hy.isMinimized(ts[i])) best = ts[i]
        if (!best) return "nothing minimized"
        hy.restoreWin(best); return "restored"
      }
      var t = Hyprland.activeToplevel
      if (!t) {   // right after the dock (re)started no focus event has arrived yet: the compositor's own "most recently focused" window is the one
        var all = Hyprland.toplevels.values
        for (var q = 0; q < all.length; q++) { var io = all[q].lastIpcObject; if (io && io.mapped === true && io.focusHistoryID === 0) { t = all[q]; break } }
      }
      if (!t || !t.lastIpcObject || t.lastIpcObject.mapped !== true) return "no window"
      if (/^ws([1-9]|10)$/.test(A)) return hy.sendToSlot(t, "", parseInt(A.substring(2)), root.sendFollow)
      if (A === "min") { hy.minimizeWin(t); return "minimized" }
      if (A === "max") { hy.maximizeWin(t); return "maximized" }
      if (A === "restore") { hy.unmaximizeWin(t); return "restored" }
      if (A === "togglemax") return snapPicker.toggleMax()
      if (zones.indexOf(A) >= 0) { Hyprland.refreshToplevels(); hy.snapZone(t, A, ""); return "snapped " + A }
      return "unknown action (ws1..ws10 min max restore togglemax unminimize left right top bottom tl tr bl br third1..3 twothirdsA twothirdsB)"
    }
    function snapAddr(addr: string, zone: string): string { var w = snapPicker.findWin(addr); if (!w) return "no window"; Hyprland.refreshToplevels(); hy.snapZone(w, zone, ""); return "snapped " + zone + " on " + (w.monitor ? w.monitor.name : "?") }
    // QA / scripting: snap a window to a zone of a NAMED monitor (empty = the window's own), or pick a layout spot, or send it to another monitor
    function snapOn(addr: string, zone: string, mon: string): string { var w = snapPicker.findWin(addr); if (!w) return "no window"; Hyprland.refreshToplevels(); hy.snapZone(w, zone, mon); return "ok" }
    function layoutPick(addr: string, mon: string, layoutId: string, spot: int): string {
      var w = snapPicker.findWin(addr); if (!w) return "no window"
      var m = hy.monitorByName(mon); if (!m) return "no monitor " + mon
      var L = hy.layoutsFor(m).filter(function(l) { return l.id === layoutId })[0]
      if (!L || spot < 0 || spot >= L.z.length) return "no such spot"
      Hyprland.refreshToplevels(); hy.snapNorm(w, L.z[spot], mon); return "ok"
    }
    // QA: what would releasing a drag at this global pointer position do? (monitor picked by the pointer, zone by that monitor's edges)
    function dragZoneAt(px: int, py: int): string { var m = hy.pickMonitorAt(px, py); if (!m) return "none"; var z = hy.edgeZoneAt(m, px, py); return z ? z : "none" }
    // QA / scripting for the window-control pill: the same functions the pointer calls
    function winctl(): string { return winCtl.qa.info() }
    function pillGeom(): string { return winCtl.qa.pillGeom() }
    function winHandles(): string { return winCtl.qa.handles() }
    function trInfo(): string { return JSON.stringify({ setting: root.language, code: Tr.code, rtl: Tr.rtl, entries: Object.keys(Tr.table).length, sample: Tr.t("Language"), env: Quickshell.env("LANG") }) }
    function wsStrip(mon: string): string { return winCtl.qa.wsStripAt(mon) }
    function sendWs(addr: string, mon: string, slot: int, follow: bool): string { var w = snapPicker.findWin(addr); if (!w) return "no window"; return hy.sendToSlot(w, mon, slot, follow) }
    function winSpot(id: string, idx: int): string { return winCtl.qa.spot(id, idx) }
    function winSpotKeys(): string { return winCtl.qa.spotKeys() }
    function winButtons(): string { return winCtl.qa.buttons() }
    function winHover(addr: string): string { return winCtl.qa.hover(addr) }
    function snapKeysRegister(): string { registerSnapKeys(); return "ok" }
    function pickerGeom(mon: string): string { return winCtl.pickerGeomJson(mon) }
    function winctlDo(what: string, a: string, b: int): string {
      if (what === "layout") return winCtl.pickLayout(a, b)
      if (what === "max") { winCtl.doToggleMax(); return "ok" }
      if (what === "target") { winCtl.qaTl = (a === "-") ? null : snapPicker.findWin(a); return winCtl.qaTl ? "ok" : "no such window" }
      if (what === "restore") { if (winCtl.tl) hy.unmaximizeWin(winCtl.tl); return "ok" }
      if (what === "min") { winCtl.doMinimize(); return "ok" }
      if (what === "flyout") { winCtl.flyoutOn = (a === "on"); return "ok" }
      if (what === "dragbegin") { var p = a.split(","); return winCtl.dragBegin(parseInt(p[0]), parseInt(p[1])) ? "ok" : "no window" }
      if (what === "dragmove") { var q = a.split(","); winCtl.dragMove(parseInt(q[0]), parseInt(q[1])); return winCtl.qa.info() }
      if (what === "dragend") { var r = a.split(","); return winCtl.dragEnd(parseInt(r[0]), parseInt(r[1]), false) }
      return "unknown"
    }
    // QA (a locked test session delivers no pointer input): set the cursor x the dock wave follows, exactly as the dock's own
    // HoverHandler does. x < 0 = pointer left the dock.
    function waveAt(x: int): string { if (!root.dockWin) return "no dock"; root.dockWin.waveX = x < 0 ? -100000 : x; return "ok" }
    // QA: sweep the cursor x from a to b and back `passes` times at ~60 Hz (16 ms steps), then leave. Used to measure CPU.
    function waveStats(): string { var f = root.frameStats; return JSON.stringify({ frames: f.n, fps: f.secs > 0 ? Math.round(f.n / f.secs * 10) / 10 : 0, avg_ms: f.n ? Math.round(f.sum / f.n * 100) / 100 : 0, max_ms: Math.round(f.max * 10) / 10, over_20ms: f.over20, over_33ms: f.over33 }) }
    function waveStatsReset(): string { root.frameStats = { n: 0, sum: 0, max: 0, over20: 0, over33: 0, secs: 0 }; return "ok" }
    function waveSweep(a: int, b: int, ms: int, passes: int): string { sweeper.a = a; sweeper.b = b; sweeper.dur = Math.max(100, ms); sweeper.passes = Math.max(1, passes); sweeper.t0 = Date.now(); sweeper.running = true; return "sweeping" }
    // QA: save a picture of the whole first dock panel (icons, lift and all) to a file
    function waveShot(path: string): string { if (!root.dockWin) return "no dock"; root.dockWin.wideGrab.scheduleUpdate(); shotPath = path; shotTimer.restart(); return "saving" }

    // QA: the wave on the first dock: [{lift px, scale}] for every icon, left to right, plus the cursor x it is following
    // QA: how many dock icons loaded, which PNG sizes they use, and whether any failed
    function iconStats(): string {
      var w = root.dockWin; if (!w) return "{}"
      var n = 0, ready = 0, err = 0, sizes = {}
      function walk(it) { for (var i = 0; i < it.children.length; i++) { var c = it.children[i]; if (c.shownBucket !== undefined) { n++; if (c.imgState === 1) ready++; else if (c.imgState === 3) err++; sizes[c.shownBucket] = (sizes[c.shownBucket] || 0) + 1 } else if (c.children && c.children.length) walk(c) } }
      walk(w.face)
      return JSON.stringify({ icons: n, ready: ready, error: err, sizes: sizes, want: w.bk, dpr: w.screen ? w.screen.devicePixelRatio : 0, sz: w.sz })
    }
    function settingsPin(id: string): string { root.settingsCmd(["pin", id]); return "queued " + root.settingsQueueLen() }
    function settingsUnpin(id: string): string { root.settingsCmd(["unpin", id]); return "queued " + root.settingsQueueLen() }
    function settingsState(): string { return JSON.stringify({ loaded: root.settingsLoaded, firstStart: root.firstStart, failed: root.settingsFailed, defaultsApplied: root.defaultsApplied, pins: root.pins }) }
    function updatesInfo(): string { return JSON.stringify({ groups: (root.updData.groups || null), menuOpen: root.updMenuFor, checking: root.updChecking, on: root.updatesOn, count: root.updatesCount, store: root.storeId, hours: root.updatesHours, badge: root.badgeFor({ id: root.storeId }), timerRunning: updTimer.running, checking: updCmd.busy }) }
    function updatesCheck(): string { root.checkUpdates(true); return "started" }
    function updatesMenu(open: bool, screen: string): string { root.qaKeepMenu = open; root.updMenuFor = open ? screen : ""; return "ok" }
    // QA: how many bubble ITEMS exist in the dock (a Loader that is not active creates none), and the Store icon's size vs another icon's
    function iconBubbleItems(): string {
      var w = root.dockWin; if (!w) return "{}"
      var n = 0
      function walk(it) { for (var i = 0; i < it.children.length; i++) { var c = it.children[i]; if (c.bubbleExists !== undefined) { if (c.bubbleExists) n++ } else if (c.children && c.children.length) walk(c) } }
      walk(w.face)
      return JSON.stringify({ count: n })
    }
    function iconGeom(): string {
      var w = root.dockWin; if (!w) return "{}"
      var store = null, other = null
      function walk(it) { for (var i = 0; i < it.children.length; i++) { var c = it.children[i]; if (c.badgeId !== undefined && c.size !== undefined) { if (c.badgeId === root.storeId) store = c; else if (!other && c.badgeId) other = c } else if (c.children && c.children.length) walk(c) } }
      walk(w.face)
      return JSON.stringify({ store: store ? [store.width, store.height, store.badge !== "" || store.active === true] : [0, 0, false], other: other ? [other.width, other.height] : [0, 0] })
    }
    function updatesCheckGroup(g: string): string { root.checkUpdatesGroup(g); return "started" }
    // QA: which dock icons currently draw a badge bubble, and its text
    function iconBadges(): string {
      var w = root.dockWin; if (!w) return "{}"
      var ids = [], texts = []
      function walk(it) { for (var i = 0; i < it.children.length; i++) { var c = it.children[i]; if (c.badge !== undefined && c.size !== undefined && c.badge !== "") { ids.push(c.badgeId || ""); texts.push(c.badge) } else if (c.children && c.children.length) walk(c) } }
      walk(w.face)
      return JSON.stringify({ withBadge: ids, texts: texts, store: root.storeId })
    }
    // QA: where the gliding pills are now (face coordinates) and whether the focused/hover target is set
    // QA: one named dock's geometry and the drawn pills (face coordinates), and the app icons' centres on that dock (window coordinates)
    // QA: where each clock-face picture is on the screen (the picker in the open clock card)
    function settingsScroll(dy: int): string { var f = settingsCard.flick; f.contentY = Math.max(0, Math.min(Math.max(0, f.contentHeight - f.height), f.contentY + dy)); return String(Math.round(f.contentY)) }   // QA: scroll the settings list
    function dockLookTiles(): string {   // QA: where the dock-look pictures in Settings are (screen coordinates), and which look is in use
      var out = []
      function walk(it) { for (var i = 0; i < it.children.length; i++) { var c = it.children[i]; if (c.objectName === "dockLookTile" && c.visible) { var p = c.mapToItem(null, c.width / 2, c.height / 2); out.push({ id: c.lookId, x: Math.round(p.x), y: Math.round(p.y), sel: c.sel }) } else walk(c) } }
      if (settingsCard.contentItem) walk(settingsCard.contentItem)
      return JSON.stringify({ tiles: out, style: root.dockStyle })
    }
    function clockTiles(): string {
      var out = []
      function walk(it) { for (var i = 0; i < it.children.length; i++) { var c = it.children[i]; if (c.objectName === "clockTile" && c.visible) { var p = c.mapToItem(null, c.width / 2, c.height / 2); out.push({ id: c.faceId, x: Math.round(p.x), y: Math.round(p.y), sel: c.sel }) } else walk(c) } }
      if (clockCard.contentItem) walk(clockCard.contentItem)
      return JSON.stringify({ tiles: out, style: root.clockStyle })
    }
    function dockIcons(name: string): string {
      var w = null; for (var i = 0; i < root.dockWins.length; i++) if (root.dockWins[i].modelData.name === name) w = root.dockWins[i]
      if (!w) return "{}"
      var out = []
      function walk(it) { for (var i = 0; i < it.children.length; i++) { var c = it.children[i]; if (c.badgeId !== undefined && c.size !== undefined && c.visible && c.width > 0) { var p = c.mapToItem(null, c.width / 2, c.height / 2); out.push({ id: c.badgeId, label: c.label, x: Math.round(p.x + (c.crossShift || 0)), y: Math.round(p.y), focused: c.focused === true }) } walk(c) } }
      walk(w.face)
      function r(p) { return { shown: p.shown, a0: Math.round(p.a0 * 10) / 10, a1: Math.round(p.a1 * 10) / 10, t0: Math.round(p.tA0 * 10) / 10, t1: Math.round(p.tA1 * 10) / 10, v0: Math.round(p.tV0), v1: Math.round(p.tV1), flipV: p.flipV, edge: p.edge, dir: p.dir, tabbed: p.tabbed } }
      var hp = w.face.mapToItem(null, 0, 0); var hh = null; function findH(it) { for (var i = 0; i < it.children.length; i++) { var c = it.children[i]; if (c.objectName === "expandHandle") hh = c; else findH(c) } } findH(w.face)
      var hm = hh ? hh.mapToItem(null, 0, 0) : null; var tt = null; function findT(it) { for (var i = 0; i < it.children.length; i++) { var c = it.children[i]; if (c.objectName === "hoverTip") tt = c; else findT(c) } } findT(w.face); var tm = tt ? tt.mapToItem(null, 0, 0) : null
      var ckf = null; function findC(it) { for (var i = 0; i < it.children.length; i++) { var c = it.children[i]; if (c.objectName === "clockFace") ckf = c; else findC(c) } } findC(w.face); var ckp = ckf ? ckf.mapToItem(null, ckf.width / 2, ckf.height / 2) : null
      return JSON.stringify({ clock: ckp ? { x: Math.round(ckp.x), y: Math.round(ckp.y), w: Math.round(ckf.width), h: Math.round(ckf.height), style: ckf.style, st: ckf.st } : null, tip: tm ? { x: Math.round(tm.x), y: Math.round(tm.y), w: Math.round(tt.width), h: Math.round(tt.height), shown: tt.visible, text: tt.children[0].text } : null, handle: hm ? [Math.round(hm.x), Math.round(hm.y), Math.round(hh.width), Math.round(hh.height)] : null, edge: w.edge, vert: w.vert, face: { x: w.face.x, y: w.face.y, w: w.face.width, h: w.face.height }, win: { w: w.width, h: w.height }, sz: w.sz, expanded: w.expanded, extra: Math.round(w.extra), icons: out, active: r(w.glideA), hover: r(w.glideH) })
    }
    function rowInfo(name: string): string {
      var w = null; for (var i = 0; i < root.dockWins.length; i++) if (root.dockWins[i].modelData.name === name) w = root.dockWins[i]
      if (!w) return "{}"
      var r = w.face.children, row = null; for (var i = 0; i < r.length; i++) if (r[i].flow !== undefined) row = r[i]
      var ch = []; if (row) for (var j = 0; j < row.children.length; j++) { var c = row.children[j]; if (c.visible) ch.push([Math.round(c.x), Math.round(c.y), Math.round(c.width), Math.round(c.height)]) }
      return JSON.stringify({ row: row ? [Math.round(row.x), Math.round(row.y), Math.round(row.width), Math.round(row.height)] : null, ch: ch })
    }
    function showDock(name: string): string { root.openDock(name); return "ok" }
    function hideDock(name: string): string { root.closeDock(name); return "ok" }
    function closeMenus(): string { root.closeToolMenu(); root.closeMenu(); return "ok" }
    function setExpanded(on: bool): string { root.settingsCmd(["set", "dockExpanded", on ? "true" : "false"]); return "ok" }
    function setRtl(on: bool): string { root.rtlForce = on; return "ok" }
    function cardGeom(name: string): string { var c = root.cardMap()[name]; if (!c) return "{}"; return JSON.stringify({ x: c.face.x, y: c.face.y, w: c.face.width, h: c.face.height, p: Math.round(c.p * 100) / 100, open: c.open }) }
    function menuGeom(screenName: string): string { for (var i = 0; i < root.dockWins.length; i++) if (root.dockWins[i].modelData.name === screenName) return root.dockWins[i].qaMenuGeom(); return "{}" }
    function glideInfo(): string {
      var w = root.dockWin; if (!w) return "{}"
      function r(p) { return { shown: p.shown, opacity: Math.round(p.opacity * 100) / 100, a0: Math.round(p.a0 * 10) / 10, a1: Math.round(p.a1 * 10) / 10, dir: p.dir, t0: Math.round(p.tA0 * 10) / 10, t1: Math.round(p.tA1 * 10) / 10, look: p.look } }
      return JSON.stringify({ mode: root.glideMode, style: root.dockStyle, glass: root.glassEff, active: r(w.glideA), hover: r(w.glideH) })
    }
    // QA: record both edges of the active pill on every frame for `ms` milliseconds (read it with glideTraceGet). Measures the spring in place.
    function glideTrace(ms: int): string { root.glideSamples = []; glideRec.t0 = Date.now(); glideRec.dur = Math.max(100, Math.min(4000, ms)); glideRec.running = true; return "tracing" }
    function glideTraceGet(): string { return JSON.stringify(root.glideSamples) }
    // QA: where the icons REALLY are right now (the live layout, not the lens's remembered one): [{x centre, w}] in dock-face pixels, plus how many cells the lens has
    function rowGeomOn(mon: string): string {
      var w = root.dockWin
      if (mon !== "") { w = null; for (var q = 0; q < root.dockWins.length; q++) if (root.dockWins[q].modelData.name === mon) w = root.dockWins[q] }
      if (!w) return "{}"
      var kids = w.rowItem.children, out = []
      for (var i = 0; i < kids.length; i++) { var it = kids[i]; if (!it.visible || it.width <= 0) continue; out.push({ x: Math.round(w.rowItem.mapToItem(w.face, it.x + it.width / 2, 0).x), w: Math.round(it.width) }) }
      return JSON.stringify({ cells: out, lensCells: w.lensRef._cells.length, winW: w.width, winX: w.x, sz: w.sz })
    }
    function dockOnScreen(mon: string): var { for (var q = 0; q < root.dockWins.length; q++) if (root.dockWins[q].modelData.name === mon) return root.dockWins[q]; return null }
    function waveAtOn(mon: string, x: int): string { var w = dockOnScreen(mon); if (!w) return "no dock"; w.waveX = x < 0 ? -100000 : x; return "ok" }
    function glideInfoOn(mon: string): string { var w = dockOnScreen(mon); if (!w) return "{}"; var r = function(p) { return { shown: p.shown, a0: p.a0, a1: p.a1 } }; return JSON.stringify({ active: r(w.glideA), hover: r(w.glideH) }) }
    function waveInfo(): string { return waveInfoOn("") }
    function waveInfoOn(mon: string): string {
      var w = root.dockWin
      if (mon !== "") { w = null; for (var q = 0; q < root.dockWins.length; q++) if (root.dockWins[q].modelData.name === mon) w = root.dockWins[q] }
      if (!w) return "{}"
      var L = w.lensRef, out = []
      if (L) for (var i = 0; i < L._cells.length; i++) out.push({ x: Math.round(L._c0[i]), w: Math.round(L._w0[i]), s: Math.round(L.sOf(i) * 1000) / 1000, shift: Math.round(L.xOf(i) * 100) / 100 })
      return JSON.stringify({ cursorX: w.waveX, zoom: root.lensZoom, mode: root.waveMode, moving: L ? L.moving : false, cells: out })
    }
    function sendTo(addr: string, mon: string): string { var w = snapPicker.findWin(addr); if (!w) return "no window"; Hyprland.refreshToplevels(); return hy.sendToMonitor(w, mon) ? "ok" : "failed" }
    function monitorsInfo(): string { return JSON.stringify(hy.monitors().map(function(m) { return { name: m.name, shape: hy.shapeOf(m), usable: hy.usableOf(m), layouts: hy.layoutsFor(m).map(function(l) { return l.id }) } })) }
    function zonesFill(screenName: string, kind: string): string {
      Where.screenName = screenName; zonesEditor.screen = Where.screen()
      if (!zonesEditor.screen) return "no screen " + screenName
      zonesEditor.preset(kind); zonesEditor.fillAll(); return "filled " + screenName + " " + kind + " (" + zonesEditor.zoneList.length + " zones)"
    }
    function screensInfo(): string { return JSON.stringify(Quickshell.screens.map(function(s) { return { id: root.monId(s), model: s.model || "", name: s.name, x: s.x, y: s.y, w: s.width, h: s.height, dock: root.dockVisible(s.name) } })) }
    // dock on/off per monitor, exactly as the settings switch does it (QA)
    function dockOff(name: string): string { root.closeDock(name); return "requested off " + name }
    function dockOn(name: string): string { root.openDock(name); return "requested on " + name }
    // click a dock tool exactly as the icon does (QA): id + the screen whose dock was clicked
    function dockClick(id: string, screenName: string): string { root.toggleCard(id, screenName); var c = root.cardObj(id); return id + (c ? (c.open ? " open" : " closed") : " (action)") }
    // QA: press a button of the Screenshot/Record card exactly as the user would (mode = area|window|full|timer, rec = true for Record tab)
    function shotTake(mode: string, rec: bool): string { shot.rec = rec; shot.take(mode); return "take " + mode + (rec ? " (record)" : "") }
    // QA: press a radio card control exactly as a click would: play|toggle|live|stop|mute|save|size:s|m|l|station:<id>|picker
    function radioAct(a: string): string {
      var c = radioCard
      if (a === "play") c.play(); else if (a === "toggle") c.playPause(); else if (a === "live") c.live(); else if (a === "stop") c.stopIt()
      else if (a === "mute") c.mute(); else if (a === "save") c.saveSong(); else if (a === "picker") c.pickerOpen = !c.pickerOpen
      else if (a.indexOf("size:") === 0) c.setSize(a.slice(5)); else if (a.indexOf("station:") === 0) c.chooseStation(a.slice(8))
      else return "unknown " + a
      return "ok " + a
    }
    function radioInfo(): string { var c = radioCard; return JSON.stringify({ open: c.open, size: c.size, playing: c.playing, running: c.running, station: c.station.id, nowLine: c.nowLine, rows: c.rows.length, next: c.next.length, prev: c.prev.length, muted: c.muted, vol: c.vol, say: c.say }) }
    // QA: right-click a dock tool (as the mouse would) and report the entries; pick one by label with toolMenuPick
    function toolMenu(id: string, screenName: string): string { root.openToolMenu(id, id, screenName); return JSON.stringify(root.toolMenuEntries.map(function(e) { return e.sep ? "-" : e.label })) }
    // QA: press a Look card in Settings exactly as its click does (tests/phase24-menus-bar-verify.sh)
    function barLookPress(v: string): string { root.pickBarLook(v); return "ok " + v }
    function toolMenuPick(label: string): string {
      for (var i = 0; i < root.lastToolEntries.length; i++) { var e = root.lastToolEntries[i]; if (e.label === label && e.run) { var f = e.run; root.closeToolMenu(); f(); return "ran " + label } }
      return "no entry " + label
    }
    // QA: what is in the right-click menu that is open in a card right now (null if none), and pick an entry by label
    function cardMenu(name: string): string { var c = root.cardMap()[name]; if (!c || !c.ctx) return "no card"; return c.ctx.visible ? JSON.stringify({ title: c.ctx.title, entries: c.ctx.entries.map(function(e) { return e.sep ? "-" : e.label + (e.disabled ? " (off)" : "") }) }) : "no menu open" }
    function cardMenuPick(name: string, label: string): string { var c = root.cardMap()[name]; if (!c || !c.ctx || !c.ctx.visible) return "no menu open"
      for (var i = 0; i < c.ctx.entries.length; i++) { var e = c.ctx.entries[i]; if (e.label === label && !e.disabled && e.run) { c.ctx.hide(); e.run(); return "ran " + label } } return "no entry " + label }
    // QA: open the right-click menu of the FIRST item of a card, exactly as a right-click on it would (name = notes|calendar|calc|wallpaper|saver|radio)
    function cardRightClick(name: string): string { var c = root.cardMap()[name]; if (!c) return "unknown card"; if (!c.menuTest) return "card has no menuTest"; c.menuTest(); return c.ctx && c.ctx.visible ? "menu open" : "no menu" }
    // QA: what the dock thinks the pointer is over right now (the hover label), to prove real pointer motion reaches the dock
    function hoverInfo(): string { return JSON.stringify({ tip: root.hoverTip }) }
    // ---- QA hooks for the card behaviour tests (tests/phase20-cards-live.sh). They press the same controls a click or a drag would. ----
    function radioBarInfo(): string { return JSON.stringify({ shown: radioBar.visible, x: radioBar.fx, screen: radioBar.scr ? radioBar.scr.name : "", w: radioBar.pillW }) }
    function radioBarOn(on: bool): string { if (on) radioBar.dockHere(Where.screenName); else radioBar.remove(); return on ? "docked" : "removed" }
    function setSizePx(name: string, px: int): string { var sc = root.screenByName(name); if (!sc) return "no screen"; root.setSize(sc, px); return "ok" }
    function stepSizeBy(name: string, dir: int): string { var sc = root.screenByName(name); if (!sc) return "no screen"; root.stepSize(sc, dir); return "ok" }
    // QA only: show the dock tool menu with the given labels, to test long words in other languages. `labels` = the labels joined by "|" (a label "-" is a separator),
    // `_` stands for a space (the IPC command line splits on spaces). Entries do nothing.
    function qaToolMenu(screenName: string, title: string, labels: string): string {
      var l = String(labels).split("|"), es = []
      for (var i = 0; i < Math.min(l.length, 12); i++) { var t = l[i].replace(/_/g, " ").slice(0, 120); if (t === "-") es.push({ sep: true }); else es.push({ label: t, sub: "" }) }
      Where.screenName = screenName; root.toolMenuTitle = String(title).replace(/_/g, " ").slice(0, 120); root.toolMenuEntries = es; root.lastToolEntries = es; root.toolMenuFor = "qa"; return "ok"
    }
    function dockMenu(name: string): string { root.openToolMenu("dock", "Dock on " + name, name); return JSON.stringify(root.toolMenuEntries.map(function(e) { return e.label || "-" })) }
    function layoutInfo(name: string): string {
      var sc = root.screenByName(name); if (!sc) return "{}"
      var l = root.layoutOf(sc), w = null
      for (var i = 0; i < dockWins.length; i++) if (dockWins[i] && dockWins[i].modelData && dockWins[i].modelData.name === name) w = dockWins[i]
      return JSON.stringify({ size: root.sizeNow(sc), icon: w ? w.sz : -1, rowW: w ? Math.round(w.rowItem.implicitWidth) : -1, rowH: w ? Math.round(w.rowItem.implicitHeight) : -1, faceW: w ? Math.round(w.face.width) : -1, faceH2: w ? Math.round(w.face.height) : -1, vert: w ? w.vert : false, edge: l.edge, role: l.role, primary: root.isPrimary(sc), count: w ? w.count : -1, tools: w ? w.tL.concat(w.tM).concat(w.tR).map(function(t) { return t.id }) : [] })
    }
    function setLayout(name: string, edge: string, role: string): string { var sc = root.screenByName(name); if (!sc) return "no screen"; root.setLayout(sc, edge, role); return "ok" }
    function setPrimary(name: string): string { var sc = root.screenByName(name); if (!sc) return "no screen"; root.setPrimary(sc); return "ok" }
    function radioBarMove(fx: real): string { radioBar.fx = fx; radioBar.save(true, radioBar.scr ? radioBar.scr.name : "", fx); return "ok" }
    function closeAll(): string { var all = root.cardMap(); for (var k in all) if (all[k] && all[k].open === true) all[k].open = false; return "closed" }
    function cardRect(name: string): string {
      var c = root.cardMap()[name]; if (!c || c.open !== true || !c.face) return "none"
      var p = c.face.mapToItem(null, 0, 0); return Math.round(p.x) + " " + Math.round(p.y) + " " + Math.round(c.face.width) + " " + Math.round(c.face.height)
    }
    function cardDrag(name: string, dx: int, dy: int): string { var c = root.cardMap()[name]; if (!c || !c.face) return "none"; c.face.x = c.clampX(c.face.x + dx); c.face.y = c.clampY(c.face.y + dy); c.moved = true; return "moved" }
    function cardCollapse(name: string): string { var c = root.cardMap()[name]; if (!c) return "none"; c.collapsed = !c.collapsed; return c.collapsed ? "folded" : "open" }
    function cardPin(name: string): string { var c = root.cardMap()[name]; if (!c || c.pinned) return "no"; c.togglePin(); return "pinned" }
    function cardUnpin(name: string): string { var c = root.cardMap()[name]; if (!c || !c.pinned) return "no"; c.togglePin(); return "unpinned" }
    function launchpadBgClick(): string { launchpad.open = false; return "closed" }
    function cardInfo(name: string): string {
      if (name === "weather") { var d = weatherCard.d; return JSON.stringify({ hasData: weatherCard.has, place: d.place || "", temp: d.temp, days: (d.daily || []).length, hours: (d.hourly || []).length }) }
      if (name === "fuel") return JSON.stringify({ hasData: fuelCard.hasData, providers: fuelCard.shown.length, primary: fuelCard.provider })
      if (name === "radio") { var st = radioCard.stations, pk = 0, tk = 0; for (var i = 0; i < st.length; i++) { if (st[i].family === "portal") pk++; if (st[i].family === "tdot6") tk++ } return JSON.stringify({ stations: st.length, portalKids: pk, tdotKids: tk, rows: radioCard.rows.length }) }
      if (name === "launchpad") return JSON.stringify({ open: launchpad.open, cols: launchpad.gridCols, gridH: launchpad.gridHeight, pageH: launchpad.height, tiles: launchpad.apps.length })
      return "{}"
    }
    function themesShot(path: string): string { return themesCard.qaShot(path) }
    function themesInfo(): string { return themesCard.qaInfo() }
    function themesDo(what: string, a: string, b: string): string { return themesCard.qaDo(what, a, b) }
    function displaysShot(path: string): string { return displaysCard.qaShot(path) }
    function displaysInfo(): string { return displaysCard.qaInfo() }
    function displaysDo(what: string, a: string, b: string): string { return displaysCard.qaDo(what, a, b) }
    function openCards(): string { var all = root.cardMap(), o = []; for (var k in all) if (all[k] && all[k].open === true) o.push(k); return JSON.stringify(o) }
    function toggleMax(): string { return snapPicker.toggleMax() }
    function pickerClose(): string { snapPicker.close(); return "closed" }
    function countdown(secs: int): string { widgets.cdStart(secs); return "countdown " + secs + "s" }
    function state(): string {
      return JSON.stringify({ time: widgets.timeText, weather: widgets.weatherText, fuel: widgets.fuelLevel, alarms: widgets.alarms.length,
        radio: widgets.radio ? { playing: widgets.radio.playing, running: widgets.radio.running } : null, world: widgets.world.length, h24: widgets.h24, cd: widgets.cdLeft, cdRunning: widgets.cdRunning, ringing: widgets.ringing.length, items: items.length })
    }
  }
}
