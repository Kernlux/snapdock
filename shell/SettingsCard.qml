// Settings: everything in one place, grouped by what you want to DO, with a search box on top.
// Sections are collapsible (accordion, all closed except the first); typing in the search box filters every
// row by label + keywords and opens the sections that contain a match. The panel never exceeds the screen
// height (the body scrolls). All writes go through sd-settings (atomic) - nothing is applied behind your back.
import QtQuick
import Quickshell
import Quickshell.Io

Card {
  id: sc
  required property var root
  title: pickKind === "" ? Tr.t("Settings") : ({ crypto: Tr.t("Choose your coins"), stocks: Tr.t("Choose your stocks"), flights: Tr.t("Choose your flights"), sports: Tr.t("Choose your leagues and teams") })[pickKind]
  property string pickKind: ""
  onOpenChanged: if (!open) pickKind = ""
  cw: 460
  ch: Math.min(620, (Where.screen() ? Where.screen().height : 800) - 180)
  property string query: ""
  property string openSection: "screens"

  // rows: kind = toggle | choice | action | info ; key = settings.json key ; kw = extra search words
  property alias flick: fl            // (QA: lets a test scroll the list)
  readonly property var sections: [
    { id: "screens", title: Tr.t("Screens & looks"), rows: [
      { kind: "docklooks", family: true, label: Tr.t("Looks: dock + menus together"), kw: "looks look dock menu menus wave glass a b c d neon ring classic picture pictures style theme keep classic back to classic family" },
      { kind: "language", label: Tr.t("Language"), kw: "language languages translate english deutsch espanol francais arabic japanese chinese translation idioma sprache langue" },
      { kind: "clockfaces", label: Tr.t("Clock face"), key: "clock.style", kw: "time watch clock face style analog digital flip minimal neon classic aqua crystal ring picture" },
      { kind: "action", label: Tr.t("Themes"), sub: Tr.t("every theme on this computer, big pictures, tap to use"), card: "themes", kw: "theme themes colour color omarchy selector switch all installed" },
      { kind: "action", label: Tr.t("Screens: arrange up / down, align"), sub: Tr.t("move a screen up or down so the mouse crosses on one line; portrait + landscape"), card: "displays", kw: "screens monitors arrange align up down portrait landscape middle tops mouse crosses layout" },
      { kind: "action", label: Tr.t("Wallpapers"), sub: Tr.t("this theme's pictures, slideshow"), card: "wallpaper", kw: "background picture theme" },
      { kind: "action", label: Tr.t("Screensavers"), sub: Tr.t("pick which ones play and when"), card: "saver", kw: "idle sleep moon" },
      { kind: "action", label: Tr.t("Rabbit Ears"), sub: Tr.t("free live TV (its own app)"), card: "rabbit-ears", kw: "television watch tv live" },
      { kind: "action", label: Tr.t("1UP Radio"), sub: Tr.t("stations, now playing"), card: "radio", kw: "music" },
      { kind: "toggle", label: Tr.t("Animations"), sub: Tr.t("turn off to keep every icon still (older GPUs)"), key: "animations", def: true, kw: "motion reduce still" },
      { kind: "toggle", label: Tr.t("Update bubble on the Omarchy Store icon"), sub: Tr.t("a red number only when something is waiting: Store, your apps, Omarchy. Never installs anything"), key: "updatesBadge", def: true, kw: "update notification bubble badge count store pacman aur" },
      { kind: "toggle", label: Tr.t("Count all system updates too"), sub: Tr.t("adds every waiting pacman update to the Omarchy system line (default: Omarchy's own only)"), key: "updatesIncludeSystem", def: false, kw: "update include system pacman all packages" },
      { kind: "choice", label: Tr.t("Check for updates every"), key: "updatesHours", def: 6, options: [ { v: 1, t: "1 h" }, { v: 6, t: "6 h" }, { v: 12, t: "12 h" }, { v: 24, t: "24 h" } ], kw: "update interval hours how often" },
      { kind: "choice", label: Tr.t("Dock wave"), key: "wave", def: "normal", options: [ { v: "off", t: Tr.t("Off") }, { v: "subtle", t: Tr.t("Subtle") }, { v: "normal", t: Tr.t("Normal") }, { v: "strong", t: Tr.t("Strong") } ], kw: "wave lift bounce mac magnification smooth animation dock" },
      { kind: "choice", label: Tr.t("Menus slide out of the dock"), key: "menus", def: "off", options: [ { v: "off", t: Tr.t("Off") }, { v: "slide", t: Tr.t("Slide") } ], kw: "menu card popup slide out spring animation dock motion" },
      { kind: "info", label: Tr.t("Fine-tuning (advanced): the rows below change the dock and the menus one by one. The pictures above set both together."), kw: "advanced fine tuning dock menu separately" },
      { kind: "choice", label: Tr.t("Glass family (menus and dock together)"), key: "glassFamily", def: "classic", options: [ { v: "classic", t: Tr.t("Classic") }, { v: "glassA", t: "A" }, { v: "glassB", t: "B" }, { v: "glassC", t: "C" }, { v: "wave", t: Tr.t("Wave") }, { v: "glassD", t: "D" }, { v: "neon", t: Tr.t("Neon ring") } ], kw: "neon outline glass family menus dock together arch lamp ring bubble look style" },
      { kind: "docklooks", family: false, label: Tr.t("Dock look only (advanced)"), key: "dockStyle", kw: "wave neon line outline dock look style focused app highlight container glass arch lamp ring bubble white picture" },
      { kind: "choice", label: Tr.t("Menu look"), key: "menuStyle", def: "classic", options: [ { v: "classic", t: Tr.t("Classic") }, { v: "glassA", t: Tr.t("Glass A") }, { v: "glassB", t: Tr.t("Glass B") }, { v: "glassC", t: Tr.t("Glass C") } ], kw: "menu card popup glass classic arch lamp ring look material translucent glide highlight rim" },
      { kind: "choice", label: Tr.t("Gliding highlight"), key: "glide", def: "off", options: [ { v: "off", t: Tr.t("Off") }, { v: "tab", t: Tr.t("Tab") }, { v: "plate", t: Tr.t("Plate") } ], kw: "glide liquid tab pill highlight active focus hover slide animation dock" },
      { kind: "choice", label: Tr.t("Expand handle (show names)"), key: "expand", def: "off", options: [ { v: "off", t: Tr.t("Off") }, { v: "on", t: "On" } ], kw: "expand collapse names labels sidebar handle dock grow" },
      { kind: "choice", label: Tr.t("Dock material"), key: "glass", def: "off", options: [ { v: "off", t: Tr.t("Default") }, { v: "cobalt", t: Tr.t("Cobalt") }, { v: "smoke", t: Tr.t("Smoke") } ], kw: "glass material blue frosted translucent look dock" },
      { kind: "choice", label: Tr.t("Light mode"), key: "lite", def: "auto", options: [ { v: "auto", t: Tr.t("Automatic") }, { v: "on", t: "On" }, { v: "off", t: Tr.t("Off") } ], kw: "old slow weak computer gpu memory low power performance lite" },
      { kind: "info", label: sc.liteLine, kw: "light mode old slow weak computer" },
      { kind: "toggle", label: Tr.t("Voice search"), sub: Tr.t("hold the microphone in Search and speak (needs the speech engine; off by default)"), key: "voice", def: false, kw: "microphone speak dictate whisper" },
      { kind: "info", label: sc.voiceLine, kw: "voice microphone speech engine model" },
      { kind: "voiceengine", label: Tr.t("Voice engine"), kw: "voice cloud local groq openai private engine typing" },
      { kind: "keybox", tool: "sd-voice", label: Tr.t("Voice key"), kw: "voice key cloud groq openai paste" },
      { kind: "action", label: Tr.t("Test how fast voice is here"), sub: Tr.t("a 3-second clip, on this computer only; nothing is sent"), cmd: ["%BIN%/sd-voice", "speedtest"], kw: "voice speed slow test" },
      { kind: "action", label: Tr.t("Help & guide"), sub: Tr.t("short how-tos for every feature; works offline"), card: "help", kw: "help guide how to manual question" },
      { kind: "toggle", label: Tr.t("Help helper (AI)"), sub: Tr.t("optional: answers questions from the guide using your own key; off by default"), key: "helper", def: false, kw: "ai assistant chatgpt groq ollama key" },
      { kind: "info", label: Tr.t("The helper sends your question and a few guide paragraphs to the provider you choose, only after you press Send each time. No key is included with SnapDock: paste your own below, or use Ollama on this computer (nothing leaves it)."), kw: "helper privacy key" },
      { kind: "keybox", label: Tr.t("Helper key"), kw: "key api paste openai groq ollama provider" },
      { kind: "action", label: Tr.t("Download the speech model"), sub: Tr.t("74 MB from huggingface.co, checked against its published checksum before use"), cmd: ["%BIN%/sd-voice", "fetch-model"], kw: "voice download model whisper" }
    ] },
    { id: "bar", title: Tr.t("Top bar"), rows: [
      { kind: "barstate", label: Tr.t("Your top bar"), kw: "snapdock bar omarchy bar replace use switch plugins one bar two bars widgets host all plugins refresh update back built-in stock top bar not working nothing happens" },
      { kind: "action", label: Tr.t("Bar look: clear"), sub: Tr.t("no background (Omarchy's own bar setting)"), cmd: ["omarchy", "bar", "background", "none"], kw: "bar look background clear transparent none style a" },
      { kind: "action", label: Tr.t("Bar look: glass"), sub: Tr.t("see-through, blurred behind"), cmd: ["omarchy", "bar", "background", "glassy"], kw: "bar look background glass glassy blur style b" },
      { kind: "action", label: Tr.t("Bar look: solid"), sub: Tr.t("a solid bar"), cmd: ["omarchy", "bar", "background", "opaque"], kw: "bar look background solid opaque style c" },
      { kind: "toggle", label: Tr.t("Hide the Omarchy bar and ALL its plugins"), sub: Tr.t("off (default). on: only the SnapDock bar shows"), key: "hideStockBar", def: false, kw: "stock omarchy bar hide plugin two bars replace" },
      { kind: "barlooks", label: Tr.t("Look"), kw: "bar look style design islands edge-less glass strip a b c theme" },
      { kind: "barapps", label: Tr.t("Apps in the bar"), kw: "bar apps icons pinned launch shortcuts add" },
      { kind: "bartools", label: Tr.t("Dock tools in the bar"), kw: "bar fuel gauge ai gas meter calendar calculator notes radio tv wallpaper screenshot tools widgets dock items add" },
      { kind: "info", label: Tr.t("Safe by design: if the SnapDock bar ever stops or freezes, the stock Omarchy bar comes back on its own within seconds."), kw: "safe fallback stock crash" }
    ] },
    { id: "scroller", title: Tr.t("Scroller: scores, prices, flights"), rows: [
      { kind: "deskwidgets", label: Tr.t("Desktop widgets"), kw: "widget desktop box crypto stocks flights sports weather fuel clock scrolling drag" },
      { kind: "ticker", label: Tr.t("Scroller"), kw: "ticker scores sports nba nfl teams league crypto bitcoin stocks flights airport alerts quiet hours key balldontlie" }
    ] },
    { id: "monitors", title: Tr.t("Monitors & dock"), rows: [
      { kind: "toggle", label: Tr.t("Hide the Omarchy dock"), sub: Tr.t("Omarchy's own setting; back when off or SnapDock stops"), key: "hideOmarchyDock", def: false, kw: "omarchy dock sidebar hide suppress remove double dock" },
      { kind: "action", label: Tr.t("Display settings"), sub: Tr.t("resolution, refresh rate, rotation, scale, mirror, arrangement, identify screens"), card: "displays", kw: "monitor screen resolution refresh hz rotate rotation portrait scale zoom mirror arrange identify display 4k" },
      { kind: "dockbuttons", label: Tr.t("Dock buttons"), sub: Tr.t("Switch any button off"), kw: "dock buttons icons hide show remove search launchpad screenshot snap calendar calculator notes radio tv wallpaper screensaver power trash clock weather fuel lock desktop" },
      { kind: "monitors", label: Tr.t("Docks and screens"), sub: Tr.t("For each screen: dock on/off, which side, what it shows, and which one is the primary screen"), kw: "screen display portrait off on side edge left right top bottom primary secondary move position compact" },
      { kind: "choice", label: Tr.t("Icon size"), key: "iconSize", def: 60, options: [ { v: 40, t: Tr.t("Small") }, { v: 48, t: Tr.t("Medium") }, { v: 60, t: Tr.t("Large") }, { v: 76, t: Tr.t("Huge") } ], kw: "big small size bigger smaller" },
      { kind: "info", label: Tr.t("This is the default size. Each screen has its own size in the list above. Icons also shrink on their own when a screen is too small for them. Tip: right-click the empty glass of any dock for size, side and settings."), kw: "portrait narrow right click menu" }
    ] },
    { id: "snap", title: Tr.t("Snapping & layouts"), rows: [
      { kind: "toggle", label: Tr.t("Layout panel when dragging"), sub: Tr.t("drag a window to the top edge and pick a layout, like Windows"), key: "snapPicker", def: true, kw: "snap layout picker drag top edge windows 11" },
      { kind: "toggle", label: Tr.t("Snap assist"), sub: Tr.t("after a snap, choose which window fills each empty spot"), key: "snapAssist", def: true, kw: "snap assist fill empty zone windows" },
      { kind: "toggle", label: Tr.t("Marquee glow"), sub: Tr.t("a soft light that slowly breathes behind the Marquee Socials icon. Off when animations are off."), key: "marqueeGlow", def: true, kw: "marquee glow pulse light" },
      { kind: "toggle", label: Tr.t("Window controls on every window"), sub: Tr.t("a slim handle on the top edge of EVERY window; point at it for minimize, maximize, close, snap layouts; drag it to move the window and snap at the edges"), key: "winControls", def: true, kw: "window controls snap drag edge pill handle maximize minimize close layout title bar every window" },
      { kind: "toggle", label: Tr.t("Snap keys: Ctrl+Alt+1..0, M, N, B"), sub: Tr.t("1 2 3 = thirds, 4 left half, 5 right half, 6 top half, B bottom half, 7 8 9 0 = corners, M maximize / restore, N minimize. Set while SnapDock runs; a key that is already bound is never overridden; no Hyprland file is edited"), key: "snapKeys", def: true, kw: "keyboard shortcut keys snap super alt thirds halves quarters maximize" },
      { kind: "toggle", label: Tr.t("New window joins the one on screen"), sub: Tr.t("open a second app and both share the screen, left | right"), key: "autoHalves", def: true, kw: "auto halves split tile behind" },
      { kind: "action", label: Tr.t("Snap layouts"), sub: Tr.t("halves, thirds, quarters, main + stack — then pick windows"), card: "snap", kw: "windows 11 assist picker" },
      { kind: "action", label: Tr.t("Custom layouts"), sub: Tr.t("1, 2, 3, 4 zones per screen, or draw your own"), card: "zones", kw: "zones fancy columns rows grid" },
      { kind: "info", label: Tr.t("Tip: hover the thin bar at the top-centre of a screen, or double-click it to maximise"), kw: "top edge" }
    ] },
    { id: "share", title: Tr.t("Share mouse & keyboard"), rows: [
      { kind: "action", label: Tr.t("Share with another computer"), sub: Tr.t("one mouse and keyboard across your Omarchy PCs"), card: "lanmouse", kw: "lan mouse synergy kvm" }
    ] },
    { id: "clock", title: Tr.t("Clock & weather"), rows: [
      { kind: "toggle", label: Tr.t("24-hour clock"), key: "clock24h", def: false, kw: "time format" },
      { kind: "action", label: Tr.t("Open clock, timer, alarms, world clocks"), card: "clock", kw: "alarm countdown timer" },
      { kind: "action", label: Tr.t("Calendar"), card: "calendar", kw: "month date" },
      { kind: "action", label: Tr.t("AI fuel gauge"), sub: Tr.t("which AI account is the main gauge"), card: "fuel", kw: "tokens money gas tank" }
    ] },
    { id: "search", title: Tr.t("Search & privacy"), rows: [
      { kind: "toggle", label: Tr.t("Understand what I describe (uses an AI provider)"), sub: Tr.t("off = search stays fully on this computer"), key: "searchAi", def: false, kw: "ai natural language privacy" }
    ] },
    { id: "about", title: Tr.t("About"), rows: [
      { kind: "info", label: Tr.t("SnapDock 4.0 — no hooks, no root, no background installs"), kw: "version security" },
      { kind: "info", label: Tr.t("License: MIT, Copyright (c) 2026 Kernlux Development Labs. Credits for third-party parts are in the THIRD-PARTY file next to the license."), kw: "licence license mit copyright credits third party open source" },
      { kind: "action", label: Tr.t("Open the log folder"), sub: Tr.t("if something looks wrong, this is where to look"), cmd: ["%BIN%/sd-launch", "--path", "%STATE%"], kw: "debug help" }
    ] }
  ]
  function matches(r) {
    var q = query.trim().toLowerCase(); if (!q) return true
    return (r.label + " " + (r.sub || "") + " " + (r.kw || "")).toLowerCase().indexOf(q) >= 0
  }
  function sectionHas(s) { for (var i = 0; i < s.rows.length; i++) if (matches(s.rows[i])) return true; return false }
  function isOpen(s) { return pickKind !== "" ? s.id === "scroller" : (query.trim() !== "" ? sectionHas(s) : openSection === s.id) }
  function val(key, def) { var v = root.settingValue ? root.settingValue(key) : undefined; return v === undefined ? def : v }

  Column {
    anchors.fill: parent; spacing: 8
    Rectangle {   // SnapDock's own update: nothing happens until you press the button
      id: updRow
      visible: sc.pickKind === ""
      width: parent.width; height: 40; radius: 10; color: "#1c1f2b"; border.color: sc.root.updState === "newer" ? "#2f84ff" : "#33ffffff"
      Component.onCompleted: sc.root.updRefresh()
      Text { x: 12; anchors.verticalCenter: parent.verticalCenter; width: parent.width - updBtn.width - 36; elide: Text.ElideRight; color: "#fff"; font.pixelSize: 13; font.weight: Font.DemiBold
        text: "SnapDock " + (sc.root.updCurrent !== "" ? sc.root.updCurrent : "") + (sc.root.updState === "uptodate" ? "  " + Tr.t("You have the newest version.") : (sc.root.updState === "error" ? "  " + Tr.t("Could not reach the update page.") : (sc.root.updState === "opened" ? "  " + Tr.t("A window opened: follow the steps there.") : ""))) }
      Rectangle {
        id: updBtn
        anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
        width: updBtnText.implicitWidth + 28; height: 26; radius: 13
        color: sc.root.updState === "newer" ? (ubm.containsMouse ? "#3d8bff" : "#2f84ff") : (ubm.containsMouse ? "#2f3548" : "#2b3142"); border.color: "#44ffffff"
        Text { id: updBtnText; anchors.centerIn: parent; color: "#fff"; font.pixelSize: 12; font.bold: sc.root.updState === "newer"
          text: sc.root.updState === "checking" ? Tr.t("Checking ...") : (sc.root.updState === "newer" ? Tr.t("Update to version %1").replace("%1", sc.root.updLatest) : Tr.t("Check for update")) }
        MouseArea { id: ubm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
          onClicked: { if (sc.root.updState === "newer") sc.root.updRun(); else sc.root.updCheck() } }
      }
    }
    Rectangle {
      visible: sc.pickKind === ""
      width: parent.width; height: 34; radius: 17; color: "#1c1f2b"; border.color: "#33ffffff"
      TextInput {
        id: q
        anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
        verticalAlignment: TextInput.AlignVCenter; color: "#fff"; font.pixelSize: 13
        onTextChanged: sc.query = text
        Text { anchors.fill: parent; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter; color: "#66ffffff"; font.pixelSize: 13; text: Tr.t("Search settings (try: screensaver, portrait, 24-hour)"); visible: q.text === "" }
      }
    }
    Item {
      width: parent.width; height: parent.height - (sc.pickKind === "" ? 90 : 0)
    Flickable {
      anchors.fill: parent; contentHeight: col.implicitHeight + 24; clip: true; boundsBehavior: Flickable.StopAtBounds
      id: fl
      flickDeceleration: 4200; maximumFlickVelocity: 5200
      WheelHandler { acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad; onWheel: function (e) { fl.contentY = Math.max(0, Math.min(Math.max(0, fl.contentHeight - fl.height), fl.contentY - (e.angleDelta.y / 120) * 240)); fl.returnToBounds() } }
      Column {
        id: col; width: fl.width - 22; spacing: 6
        Repeater {
          model: sc.sections
          delegate: Column {
            required property var modelData
            width: col.width; spacing: 4
            visible: sc.pickKind !== "" ? modelData.id === "scroller" : (sc.query.trim() === "" || sc.sectionHas(modelData))
            Rectangle {   // section bar
              visible: sc.pickKind === ""
              width: parent.width; height: 34; radius: 9
              color: sc.isOpen(modelData) ? "#263046" : "#1c1f2b"; border.color: "#33ffffff"
              Text { textFormat: Text.PlainText; x: 12; anchors.verticalCenter: parent.verticalCenter; text: modelData.title; color: "#fff"; font.pixelSize: 13; font.weight: Font.DemiBold }
              Text { anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter } text: sc.isOpen(modelData) ? "▾" : "▸"; color: "#99ffffff"; font.pixelSize: 14 }
              MouseArea { anchors.fill: parent; onClicked: sc.openSection = (sc.openSection === modelData.id ? "" : modelData.id) }
            }
            Repeater {
              model: sc.isOpen(modelData) ? modelData.rows.filter(function (r) { return sc.matches(r) && (sc.pickKind === "" || r.kind === "ticker") }) : []
              delegate: Loader {
                required property var modelData
                width: col.width      // only the width is set here: the row keeps its own height (a height bound to the loaded row made a binding loop that re-laid-out the whole card on every change = the slow scrolling)
                sourceComponent: modelData.kind === "toggle" ? toggleRow : modelData.kind === "keybox" ? keyRow : modelData.kind === "voiceengine" ? voiceEngineRow : modelData.kind === "choice" ? choiceRow : modelData.kind === "monitors" ? monRow : modelData.kind === "barstate" ? barStateRow : modelData.kind === "barlooks" ? barLooksRow : modelData.kind === "barapps" ? barAppsRow : modelData.kind === "bartools" ? barToolsRow : modelData.kind === "deskwidgets" ? deskWidgetsRow : modelData.kind === "dockbuttons" ? dockButtonsRow : modelData.kind === "ticker" ? tickerRow : modelData.kind === "action" ? actionRow : modelData.kind === "clockfaces" ? clockFacesRow : modelData.kind === "docklooks" ? dockLooksRow : modelData.kind === "language" ? languageRow : infoRow
                property var row: modelData
              }
            }
          }
        }
      }
    }

      // a scroll slider you can SEE and DRAG (the wheel and touch still work); it appears only when there is more to scroll
      Rectangle {
        id: sbTrack
        visible: fl.contentHeight > fl.height + 4
        anchors { right: parent.right; rightMargin: 3; top: parent.top; bottom: parent.bottom; topMargin: 4; bottomMargin: 4 }
        width: 14; radius: 7; color: "#26ffffff"
        readonly property real room: Math.max(1, height - handle.height)
        Rectangle {
          id: handle
          width: parent.width; radius: 7
          height: Math.max(48, parent.height * fl.height / Math.max(1, fl.contentHeight))
          y: fl.contentHeight - fl.height > 0 ? sbTrack.room * fl.contentY / (fl.contentHeight - fl.height) : 0
          color: hm.pressed ? "#ffffff" : (hm.containsMouse ? "#d0ffffff" : "#99ffffff")
        }
        MouseArea {
          id: hm
          anchors { fill: parent; leftMargin: -8 }
          hoverEnabled: true; preventStealing: true
          function goTo(my) {
            var f = Math.max(0, Math.min(1, (my - handle.height / 2) / sbTrack.room))
            fl.contentY = f * Math.max(0, fl.contentHeight - fl.height)
          }
          onPressed: function(m) { goTo(m.y) }
          onPositionChanged: function(m) { if (pressed) goTo(m.y) }
        }
      }
    }
  }

  // ---- row types ----
  // The scroller (scores, prices, flights) shown in the top bar. EVERYTHING is off until you switch it on; sports needs your own free key. All writes go
  // through sd-settings (the "ticker" setting), the key through sd-ticker (stdin, private file).
  Component {
    id: tickerRow
    Column {
      id: tk
      width: parent ? parent.width : 400; height: implicitHeight; spacing: 8
      readonly property var cur: { var v = sc.val("ticker", {}); return (v && typeof v === "object") ? v : {} }
      function put(k, v) { var o = {}; for (var x in cur) o[x] = cur[x]; o[k] = v; sc.root.settingsCmd(["set", "ticker", JSON.stringify(o)]) }
      // switching a source ON for the first time gives it a starter list so the scroller shows something at once (take them out or add yours below)
      function flip(k) {
        var turningOn = cur[k] !== true
        if (turningOn) {
          var o = {}; for (var x in cur) o[x] = cur[x]
          o[k] = true
          if (k === "crypto" && !(Array.isArray(o.coins) && o.coins.length)) o.coins = ["bitcoin", "ethereum"]
          if (k === "stocks" && !(Array.isArray(o.symbols) && o.symbols.length)) o.symbols = ["AAPL", "MSFT", "TSLA"]
          if (k === "sports" && !(Array.isArray(o.leagues) && o.leagues.length)) o.leagues = ["nba", "nfl", "nhl", "epl"]
          sc.root.settingsCmd(["set", "ticker", JSON.stringify(o)])
        } else put(k, false)
      }
      function inList(k, v) { var l = cur[k]; return Array.isArray(l) && l.indexOf(v) >= 0 }
      function addIn(k, v, max) { var l = Array.isArray(cur[k]) ? cur[k].slice() : []; if (l.indexOf(v) < 0 && l.length < max) { l.push(v); put(k, l) } }
      function toggleIn(k, v, max) { var l = Array.isArray(cur[k]) ? cur[k].slice() : [], i = l.indexOf(v); if (i >= 0) l.splice(i, 1); else if (l.length < max) l.push(v); put(k, l) }
      function sub(k, kk) { var o = cur[k]; return (o && typeof o === "object" && o[kk] === true) }
      function putSub(k, kk, v) { var o = {}, c = cur[k]; if (c && typeof c === "object") for (var x in c) o[x] = c[x]; o[kk] = v; put(k, o) }
      readonly property var nba: ["ATL","BOS","BKN","CHA","CHI","CLE","DAL","DEN","DET","GSW","HOU","IND","LAC","LAL","MEM","MIA","MIL","MIN","NOP","NYK","OKC","ORL","PHI","PHX","POR","SAC","SAS","TOR","UTA","WAS"]
      readonly property var nfl: ["ARI","ATL","BAL","BUF","CAR","CHI","CIN","CLE","DAL","DEN","DET","GB","HOU","IND","JAX","KC","LV","LAC","LAR","MIA","MIN","NE","NO","NYG","NYJ","PHI","PIT","SF","SEA","TB","TEN","WAS"]
      readonly property var coins: ["bitcoin","ethereum","solana","ripple","dogecoin","cardano","litecoin","chainlink"]
      readonly property var airports: ["YYZ","YTZ","YHM","YOW","YUL","YVR","YYC","JFK","LGA","EWR","BOS","ORD","LAX","SFO","MIA","LHR","CDG","AMS","FRA","DXB","HND"]
      property var teamRes: ({})
      property string teamLg: ""
      property string teamMsg: ""
      function showTeams(lg) {
        if (!/^[a-z0-9]{2,12}$/.test(lg)) return
        teamLg = lg
        if (teamRes[lg]) { teamMsg = ""; return }
        teamMsg = "Loading the " + lg.toUpperCase() + " teams ..."; teamCmd.run(["sd-ticker", "teams", lg])
      }
      Cmd { id: teamCmd; root: sc.root; tag: "teams"; onDone: function(d, ok) {
        if (ok && d && d.ok === true && Array.isArray(d.teams) && d.teams.length) {
          var r = {}; for (var x in tk.teamRes) r[x] = tk.teamRes[x]
          r[d.league] = d.teams.map(function(t) { return { id: t.id, label: t.id + " \u00B7 " + t.name } }); tk.teamRes = r; tk.teamMsg = ""
        } else tk.teamMsg = "Could not load that league's teams (offline?). You can still type a code." } }
      Timer { interval: 600; running: sc.open && tk.cur.sports === true && tk.teamLg === "" && Array.isArray(tk.cur.leagues) && tk.cur.leagues.length > 0; onTriggered: tk.showTeams(tk.cur.leagues[0]) }
      property string q: ""
      property bool hasKey: false
      property string keyMsg: ""
      Component.onCompleted: tkSrc.run(["sd-ticker", "sources"])
      Cmd { id: tkSrc; root: sc.root; tag: "ticker-sources"; onDone: function(d, ok) { if (ok && d) tk.hasKey = d.has_key === true } }
      Process {
        id: keyW
        command: [sc.root.binDir + "/sd-ticker", "setkey"]
        stdinEnabled: true
        stdout: StdioCollector { onStreamFinished: { var d = {}; try { d = JSON.parse(text) } catch (e) {} tk.keyMsg = d.saved ? "Key saved." : (d.error || "Could not save."); keyField.text = ""; tkSrc.run(["sd-ticker", "sources"]) } }
        stderr: StdioCollector { onStreamFinished: if (text.length) sc.root.log("ticker-key stderr: <hidden>") }
      }
      Process {
        id: keyClr
        command: [sc.root.binDir + "/sd-ticker", "clearkey"]
        stdout: StdioCollector { onStreamFinished: { tk.keyMsg = "Key removed."; tkSrc.run(["sd-ticker", "sources"]) } }
      }
      Text { visible: sc.pickKind === ""; x: 12; width: parent.width - 24; wrapMode: Text.Wrap; color: "#b8ffffff"; font.pixelSize: 12
        text: Tr.t("Shows live items in the top bar and in your desktop widgets. Everything here is OFF until you switch it on, and nothing goes online while it is off.") }
      // one switch per source
      Repeater {
        model: [ { k: "crypto", t: "Crypto prices", s: "any coin you pick (CoinGecko)" }, { k: "stocks", t: "Stock prices", s: "any ticker you type (Yahoo Finance, unofficial feed)" },
                 { k: "flights", t: "Track specific flights", s: "type a flight number, e.g. AC872 (adsb.lol)" }, { k: "sports", t: "Sports scores and alerts", s: "14 leagues, any team, no key (ESPN public scoreboard, unofficial)" } ]
        delegate: Item {
          required property var modelData
          visible: sc.pickKind === "" || sc.pickKind === modelData.k
          width: tk.width; height: visible ? 44 : 0
          readonly property bool on: tk.cur[modelData.k] === true
          Text { x: 12; y: 5; text: modelData.t; color: "#fff"; font.pixelSize: 13 }
          Text { x: 12; y: 24; text: modelData.s; color: "#a8ffffff"; font.pixelSize: 11 }
          Rectangle { anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter } width: 44; height: 24; radius: 12; color: parent.on ? "#2f84ff" : "#2b3142"; border.color: "#33ffffff"
            Rectangle { y: 3; x: parent.parent.on ? 23 : 3; width: 18; height: 18; radius: 9; color: "#fff"; Behavior on x { NumberAnimation { duration: 90 } } }
            MouseArea { anchors.fill: parent; onClicked: tk.flip(modelData.k) } }
        }
      }
      // crypto: ANY coin. Type a name or symbol and press Find, then tap the coin you mean.
      property var coinRes: []
      property string coinMsg: ""
      Cmd { id: coinCmd; root: sc.root; tag: "coinsearch"; onDone: function(d, ok) {
        if (ok && d && d.ok === true && Array.isArray(d.coins)) { tk.coinRes = d.coins.map(function(c) { return { id: c.id, label: c.sym + " \u00B7 " + c.name } }); tk.coinMsg = d.coins.length ? "" : "No coin found with that name." }
        else tk.coinMsg = "Could not search (offline?)." } }
      TagEditor {
        visible: tk.cur.crypto === true && (sc.pickKind === "" || sc.pickKind === "crypto")
        title: Tr.t("Coins"); placeholder: Tr.t("Search any coin (xrp, bytecoin, pepe ...) and press Find"); searchMode: true; maxLen: 30
        items: Array.isArray(tk.cur.coins) ? tk.cur.coins : []
        note: tk.coinMsg
        suggestions: tk.coinRes.length ? tk.coinRes : [ { id: "bitcoin", label: "BTC" }, { id: "ethereum", label: "ETH" }, { id: "ripple", label: "XRP" }, { id: "solana", label: "SOL" }, { id: "dogecoin", label: "DOGE" }, { id: "cardano", label: "ADA" }, { id: "litecoin", label: "LTC" }, { id: "chainlink", label: "LINK" } ]
        onSearch: function(t) { tk.coinMsg = "Searching ..."; coinCmd.run(["sd-ticker", "coinsearch", t]) }
        onAddValue: function(v) { if (/^[a-z0-9][a-z0-9-]{0,39}$/.test(v)) tk.addIn("coins", v, 30) }
        onRemoveValue: function(v) { tk.toggleIn("coins", v, 30) }
      }
      // stocks: ANY ticker
      property var stockRes: []
      property string stockMsg: ""
      property string stockTyped: ""
      Cmd { id: stockCmd; root: sc.root; tag: "stocksearch"; onDone: function(d, ok) {
        if (ok && d && d.ok === true && Array.isArray(d.stocks) && d.stocks.length) { tk.stockRes = d.stocks.map(function(c) { return { id: c.sym, label: c.sym + (c.name ? " \u00B7 " + c.name : "") } }); tk.stockMsg = "Tap the one you mean." }
        else if (ok && d && d.ok === true) { tk.stockRes = []; tk.stockMsg = "Nothing found with that name." }
        else { tk.stockRes = []; var t = tk.stockTyped.toUpperCase().replace(/[^A-Z0-9.^=-]/g, ""); if (/^[A-Z0-9^][A-Z0-9.^=-]{0,11}$/.test(t)) { tk.addIn("symbols", t, 15); tk.stockMsg = "Offline: added " + t + " as typed." } else tk.stockMsg = "Could not search (offline?)." } } }
      TagEditor {
        visible: tk.cur.stocks === true && (sc.pickKind === "" || sc.pickKind === "stocks")
        title: Tr.t("Stocks"); placeholder: Tr.t("Company or ticker (Tesla, AAPL, SHOP.TO ...) then Find"); searchMode: true; maxLen: 30
        items: Array.isArray(tk.cur.symbols) ? tk.cur.symbols : []
        note: tk.stockMsg
        suggestions: tk.stockRes
        onSearch: function(t) { tk.stockTyped = t; tk.stockMsg = "Searching ..."; stockCmd.run(["sd-ticker", "stocksearch", t]) }
        onAddValue: function(v) { var t = v.toUpperCase().replace(/[^A-Z0-9.^=-]/g, ""); if (/^[A-Z0-9^][A-Z0-9.^=-]{0,11}$/.test(t)) tk.addIn("symbols", t, 15) }
        onRemoveValue: function(v) { tk.toggleIn("symbols", v, 15) }
      }
      // flights: the ones YOU name
      TagEditor {
        visible: tk.cur.flights === true && (sc.pickKind === "" || sc.pickKind === "flights")
        title: Tr.t("Flights"); placeholder: Tr.t("Type a flight number (AC872, UA1234, BAW117) and press Add"); maxLen: 12
        items: Array.isArray(tk.cur.flightList) ? tk.cur.flightList : []
        note: "Shows altitude and speed while the plane is in the air, and \"not in the air\" otherwise."
        onAddValue: function(v) { var t = v.toUpperCase().replace(/[^A-Z0-9]/g, ""); if (t.length >= 2 && t.length <= 8) tk.addIn("flightList", t, 8) }
        onRemoveValue: function(v) { tk.toggleIn("flightList", v, 8) }
      }
      // sports
      Column { visible: tk.cur.sports === true && (sc.pickKind === "" || sc.pickKind === "sports"); width: parent.width; spacing: 8
        Text { x: 12; text: Tr.t("Leagues (up to 8, no key needed)"); color: "#fff"; font.pixelSize: 12 }
        Flow { x: 12; width: parent.width - 24; spacing: 6
          Repeater { model: [ { v: "nba", t: "NBA" }, { v: "nfl", t: "NFL" }, { v: "mlb", t: "MLB" }, { v: "nhl", t: "NHL" }, { v: "wnba", t: "WNBA" }, { v: "ncaaf", t: Tr.t("College football") },
                              { v: "ncaam", t: Tr.t("College basketball") }, { v: "epl", t: Tr.t("Premier League") }, { v: "laliga", t: Tr.t("La Liga") }, { v: "bundesliga", t: Tr.t("Bundesliga") },
                              { v: "seriea", t: Tr.t("Serie A") }, { v: "ligue1", t: Tr.t("Ligue 1") }, { v: "mls", t: "MLS" }, { v: "ucl", t: Tr.t("Champions League") } ]
            delegate: Rectangle { required property var modelData; readonly property bool on: tk.inList("leagues", modelData.v); width: lt.implicitWidth + 20; height: 28; radius: 14; color: on ? "#2f84ff" : "#2b3142"
              Text { id: lt; anchors.centerIn: parent; text: (parent.on ? "\u2713 " : "") + modelData.t; color: "#fff"; font.pixelSize: 11 }
              MouseArea { anchors.fill: parent; onClicked: tk.toggleIn("leagues", modelData.v, 8) } } } }
        Text { x: 12; width: parent.width - 24; wrapMode: Text.Wrap; color: "#b8ffffff"; font.pixelSize: 12; text: Tr.t("Tap a league to see all its teams, then tap yours. Your teams get alerts and show first.") }
        Flow { x: 12; width: parent.width - 24; spacing: 6
          Repeater { model: Array.isArray(tk.cur.leagues) ? tk.cur.leagues : []
            delegate: Rectangle { required property string modelData; readonly property bool on: tk.teamLg === modelData; width: bt.implicitWidth + 20; height: 26; radius: 13; color: on ? "#2457d6" : "#2b3142"; border.color: "#33ffffff"
              Text { id: bt; anchors.centerIn: parent; text: modelData.toUpperCase() + " teams"; color: "#fff"; font.pixelSize: 11 }
              MouseArea { anchors.fill: parent; onClicked: tk.showTeams(modelData) } } } }
        TagEditor {
          title: Tr.t("Your teams"); placeholder: Tr.t("Or type a team code (TOR, LAL, KC, BOS ...) and press Add"); maxLen: 4
          items: Array.isArray(tk.cur.teams) ? tk.cur.teams : []
          note: tk.teamMsg
          suggestions: tk.teamRes[tk.teamLg] ? tk.teamRes[tk.teamLg] : (tk.teamLg === "" ? [] : [])
          onAddValue: function(v) { var t = v.toUpperCase().replace(/[^A-Z]/g, ""); if (t.length >= 2 && t.length <= 4) tk.addIn("teams", t, 30) }
          onRemoveValue: function(v) { tk.toggleIn("teams", v, 30) }
        }
        Text { x: 12; text: Tr.t("Alert me when"); color: "#fff"; font.pixelSize: 12 }
        Row { x: 12; spacing: 6
          Repeater { model: [ { k: "start", t: "a game starts" }, { k: "score", t: "the score changes" }, { k: "final", t: "it ends" } ]
            delegate: Rectangle { required property var modelData; readonly property bool on: tk.sub("alerts", modelData.k); width: at.implicitWidth + 18; height: 28; radius: 14; color: on ? "#2f84ff" : "#2b3142"
              Text { id: at; anchors.centerIn: parent; text: modelData.t; color: "#fff"; font.pixelSize: 11 }
              MouseArea { anchors.fill: parent; onClicked: tk.putSub("alerts", modelData.k, !parent.on) } } } }
        Row { x: 12; spacing: 6
          Rectangle { readonly property bool on: tk.sub("quiet", "on"); width: qt.implicitWidth + 18; height: 28; radius: 14; color: on ? "#2f84ff" : "#2b3142"
            Text { id: qt; anchors.centerIn: parent; text: Tr.t("Quiet hours"); color: "#fff"; font.pixelSize: 11 }
            MouseArea { anchors.fill: parent; onClicked: tk.putSub("quiet", "on", !parent.on) } }
          Repeater { model: [ { k: "from", v: "21:00" }, { k: "from", v: "22:00" }, { k: "from", v: "23:00" }, { k: "to", v: "06:00" }, { k: "to", v: "07:00" }, { k: "to", v: "08:00" } ]
            delegate: Rectangle { required property var modelData; readonly property bool on: tk.cur.quiet && tk.cur.quiet[modelData.k] === modelData.v; visible: tk.sub("quiet", "on"); width: 50; height: 28; radius: 14; color: on ? "#2f84ff" : "#2b3142"
              Text { anchors.centerIn: parent; text: (modelData.k === "from" ? "from " : "to ") + modelData.v.slice(0, 2); color: "#fff"; font.pixelSize: 10 }
              MouseArea { anchors.fill: parent; onClicked: { var o = {}, c = tk.cur.quiet; if (c && typeof c === "object") for (var x in c) o[x] = c[x]; o[modelData.k] = modelData.v; tk.put("quiet", o) } } } } }
        Column { visible: false; width: parent.width; spacing: 8   // the old key is no longer needed: ESPN needs none
        Text { x: 12; text: Tr.t("Your free balldontlie.io key"); color: "#fff"; font.pixelSize: 12 }
        Row { x: 12; spacing: 8
          Rectangle { width: tk.width - 24 - 78 - 8; height: 30; radius: 8; color: "#0f1118"; border.color: "#22ffffff"
            TextInput { id: keyField; anchors { fill: parent; leftMargin: 8; rightMargin: 8 } verticalAlignment: TextInput.AlignVCenter; color: "#fff"; font.pixelSize: 12; echoMode: TextInput.Password; passwordCharacter: "\u2022"
              Text { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; color: "#66ffffff"; font.pixelSize: 12; visible: keyField.text.length === 0 && !keyField.activeFocus; text: tk.hasKey ? Tr.t("A key is saved (paste a new one to replace)") : Tr.t("Paste your key here") } } }
          Rectangle { width: 78; height: 30; radius: 15; color: "#2457d6"; opacity: keyField.text.length > 7 ? 1 : 0.5
            Text { anchors.centerIn: parent; text: Tr.t("Save key"); color: "#fff"; font.pixelSize: 11 }
            MouseArea { anchors.fill: parent; onClicked: { if (keyField.text.length < 8) return; keyW.running = true; keyW.write(keyField.text + "\n") } } }
        }
        Row { x: 12; spacing: 10; visible: tk.hasKey
          Text { text: Tr.t("A key is saved on this computer (private file)."); color: "#a8ffffff"; font.pixelSize: 11; anchors.verticalCenter: parent.verticalCenter }
          Rectangle { width: 70; height: 24; radius: 12; color: "#3a2b2b"; Text { anchors.centerIn: parent; text: Tr.t("Remove"); color: "#fff"; font.pixelSize: 11 }
            MouseArea { anchors.fill: parent; onClicked: keyClr.running = true } } }
        Text { x: 12; width: parent.width - 24; wrapMode: Text.Wrap; font.pixelSize: 11; color: tk.keyMsg.indexOf("saved") >= 0 || tk.keyMsg.indexOf("removed") >= 0 ? "#46d36b" : "#ffb4a8"; text: tk.keyMsg !== "" ? tk.keyMsg : Tr.t("Make a free key at balldontlie.io. It is sent only to balldontlie.io, never shown, never logged.") }
        }
      }
      Item { width: 1; height: 6 }
      Text { visible: sc.pickKind !== "" && tk.cur[sc.pickKind] !== true; x: 12; width: parent.width - 24; wrapMode: Text.Wrap; color: "#ffcba8"; font.pixelSize: 12; text: Tr.t("Switch it on above, then choose.") }
    }
  }
  // pick the apps that live inside the bar: tap an app to add it, tap again to take it out (at most 12; the dock's own apps are the choices)
  Component {
    id: barAppsRow
    Column {
      id: ar
      width: parent ? parent.width : 400; height: implicitHeight; spacing: 6
      readonly property var chosen: { var v = sc.val("barApps", []); return Array.isArray(v) ? v : [] }
      readonly property var choices: {
        var a = [], seen = {}, it = sc.root.items || []
        for (var i = 0; i < it.length && a.length < 40; i++) {
          var x = it[i]
          if (!x || !x.entry || !x.id || seen[x.id] || x.web) continue
          seen[x.id] = true; a.push({ id: String(x.entry.id), name: x.name || x.id, icon: x.icon || "" })
        }
        return a
      }
      function toggle(id) {
        var l = chosen.slice(), k = l.indexOf(id)
        if (k >= 0) l.splice(k, 1); else if (l.length < 12) l.push(id); else return
        sc.root.settingsCmd(["set", "barApps", JSON.stringify(l)])
      }
      Text { x: 12; text: Tr.t("Apps in the bar"); color: "#fff"; font.pixelSize: 13; font.weight: Font.DemiBold }
      Text { x: 12; width: parent.width - 24; wrapMode: Text.Wrap; color: "#b8ffffff"; font.pixelSize: 12
        text: Tr.t("Tap an app to put it in the top bar (up to 12). Tap again to take it out. ") + ar.chosen.length + " in the bar now." }
      Flow {
        x: 12; width: parent.width - 24; spacing: 8
        Repeater {
          model: ar.choices
          delegate: Rectangle {
            id: ac
            required property var modelData
            readonly property bool on: ar.chosen.indexOf(modelData.id) >= 0
            width: 52; height: 58; radius: 10
            color: on ? "#1a2a4a" : "#161a26"; border.width: on ? 2 : 1; border.color: on ? "#4c9bff" : "#33ffffff"
            Image { anchors.horizontalCenter: parent.horizontalCenter; y: 6; width: 30; height: 30; sourceSize: Qt.size(60, 60); smooth: true; asynchronous: true
              source: ac.modelData.icon ? (["com.omarchystore.Store", "omarchy-store", "omarchy-store-desktop"].indexOf(ac.modelData.icon) >= 0 ? Qt.resolvedUrl("icons/omarchy-store@128.png") : Quickshell.iconPath(ac.modelData.icon, true)) : "" }
            Text { textFormat: Text.PlainText; anchors.horizontalCenter: parent.horizontalCenter; y: 40; width: parent.width - 6; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: ac.modelData.name; color: "#fff"; font.pixelSize: 9 }
            Rectangle { visible: ac.on; x: parent.width - 16; y: 3; width: 13; height: 13; radius: 7; color: "#4c9bff"
              Text { anchors.centerIn: parent; text: "\u2713"; color: "#fff"; font.pixelSize: 9; font.weight: Font.Bold } }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: ar.toggle(ac.modelData.id) }
          }
        }
      }
      Item { width: 1; height: 4 }
    }
  }
  // which of the dock's own buttons show: tap a button to switch it off (it greys out), tap again to bring it back. Settings can never be switched off.
  Component {
    id: dockButtonsRow
    Column {
      id: dbr
      width: parent ? parent.width : 400; height: implicitHeight; spacing: 6
      readonly property var hidden: { var v = sc.val("dockHidden", []); return Array.isArray(v) ? v : [] }
      readonly property var choices: [
        { id: "search", name: "Search" }, { id: "launchpad", name: "All apps" }, { id: "shot", name: "Screenshot" }, { id: "snap", name: "Snap layouts" },
        { id: "zones", name: "Custom layouts" }, { id: "calc", name: "Calculator" }, { id: "notes", name: "Notes" }, { id: "radio", name: "Radio" }, { id: "scroller", name: "Desktop widgets" },
        { id: "rabbit-ears", name: "Rabbit Ears" }, { id: "wallpaper", name: "Wallpapers" }, { id: "saver", name: "Screensaver" }, { id: "desktop", name: "Show desktop" },
        { id: "lock", name: "Lock" }, { id: "trash", name: "Trash" }, { id: "lanmouse", name: "Share mouse" }, { id: "calendar", name: "Calendar" },
        { id: "power", name: "Power" }, { id: "clock", name: "Clock + weather" }, { id: "fuel", name: "AI fuel gauge" } ]
      function toggle(id) {
        var l = hidden.slice(), k = l.indexOf(id)
        if (k >= 0) l.splice(k, 1); else l.push(id)
        sc.root.settingsCmd(["set", "dockHidden", JSON.stringify(l)])
      }
      Text { x: 12; text: Tr.t("Dock buttons"); color: "#fff"; font.pixelSize: 13; font.weight: Font.DemiBold }
      Text { x: 12; width: parent.width - 24; wrapMode: Text.Wrap; color: "#b8ffffff"; font.pixelSize: 12
        text: Tr.t("Tap a button to take it off the dock, tap again to bring it back. Settings always stays. ") + dbr.hidden.length + " switched off." }
      Flow {
        x: 12; width: parent.width - 24; spacing: 8
        Repeater {
          model: dbr.choices
          delegate: Rectangle {
            id: dc
            required property var modelData
            readonly property bool off: dbr.hidden.indexOf(modelData.id) >= 0
            width: dt.implicitWidth + 24; height: 30; radius: 15
            color: off ? "#161a26" : "#1a2a4a"; border.width: off ? 1 : 2; border.color: off ? "#33ffffff" : "#4c9bff"
            Text { textFormat: Text.PlainText; id: dt; anchors.centerIn: parent; text: (dc.off ? "" : "\u2713 ") + dc.modelData.name; color: dc.off ? "#77ffffff" : "#fff"; font.pixelSize: 11; font.strikeout: dc.off }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: dbr.toggle(dc.modelData.id) }
          }
        }
      }
      Item { width: 1; height: 4 }
    }
  }
  // pick which of the dock's own tools live inside the bar (the AI fuel gauge shows its live percentage); a tap in the bar opens the same card the dock opens
  Component {
    id: deskWidgetsRow
    Column {
      id: dw
      width: parent ? parent.width : 400; height: implicitHeight; spacing: 6
      readonly property var chosen: { var v = sc.val("widgets", []); return Array.isArray(v) ? v : [] }
      Text { x: 12; text: Tr.t("Desktop widgets"); color: "#fff"; font.pixelSize: 13; font.weight: Font.DemiBold }
      Text { x: 12; width: parent.width - 24; wrapMode: Text.Wrap; color: "#b8ffffff"; font.pixelSize: 12
        text: Tr.t("Tap one to put a see-through box on your desktop. Drag it anywhere; hover it for bigger / smaller / in front of or behind windows / close. You can also right-click the Desktop widgets button on the dock.") }
      Flow {
        x: 12; width: parent.width - 24; spacing: 8
        Repeater {
          model: sc.root.widgetKinds
          delegate: Rectangle {
            id: dc
            required property var modelData
            readonly property bool on: dw.chosen.indexOf(modelData.id) >= 0
            width: dt.implicitWidth + 26; height: 30; radius: 15
            color: on ? "#1a2a4a" : "#161a26"; border.width: on ? 2 : 1; border.color: on ? "#4c9bff" : "#33ffffff"
            Text { textFormat: Text.PlainText; id: dt; anchors.centerIn: parent; text: (dc.on ? "\u2713 " : "") + dc.modelData.name; color: "#fff"; font.pixelSize: 11 }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: sc.root.toggleWidget(dc.modelData.id) }
          }
        }
      }
      Item { width: 1; height: 4 }
    }
  }
  Component {
    id: barToolsRow
    Column {
      id: tr
      width: parent ? parent.width : 400; height: implicitHeight; spacing: 6
      readonly property var chosen: { var v = sc.val("barTools", []); return Array.isArray(v) ? v : [] }
      readonly property var choices: [
        { id: "fuel", name: "AI fuel" }, { id: "clock", name: "Clock" }, { id: "calendar", name: "Calendar" }, { id: "calc", name: "Calculator" },
        { id: "notes", name: "Notes" }, { id: "radio", name: "Radio" }, { id: "tv", name: "TV" }, { id: "wallpaper", name: "Wallpaper" },
        { id: "saver", name: "Screensaver" }, { id: "launchpad", name: "Search" }, { id: "shot", name: "Screenshot" }, { id: "snap", name: "Snap" },
        { id: "lanmouse", name: "Share mouse" }, { id: "displays", name: "Displays" }, { id: "settings", name: "Settings" } ]
      function toggle(id) {
        var l = chosen.slice(), k = l.indexOf(id)
        if (k >= 0) l.splice(k, 1); else if (l.length < 10) l.push(id); else return
        sc.root.settingsCmd(["set", "barTools", JSON.stringify(l)])
      }
      Text { x: 12; text: Tr.t("Dock tools in the bar"); color: "#fff"; font.pixelSize: 13; font.weight: Font.DemiBold }
      Text { x: 12; width: parent.width - 24; wrapMode: Text.Wrap; color: "#b8ffffff"; font.pixelSize: 12
        text: Tr.t("Tap a tool to put it in the top bar (up to 10), tap again to take it out. Clicking it in the bar opens the same card as in the dock. The AI fuel gauge shows its live percentage. ") + tr.chosen.length + " in the bar now." }
      Flow {
        x: 12; width: parent.width - 24; spacing: 8
        Repeater {
          model: tr.choices
          delegate: Rectangle {
            id: tc
            required property var modelData
            readonly property bool on: tr.chosen.indexOf(modelData.id) >= 0
            width: 86; height: 30; radius: 15
            color: on ? "#1a2a4a" : "#161a26"; border.width: on ? 2 : 1; border.color: on ? "#4c9bff" : "#33ffffff"
            Text { textFormat: Text.PlainText; anchors.centerIn: parent; text: (tc.on ? "\u2713 " : "") + tc.modelData.name; color: "#fff"; font.pixelSize: 11 }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: tr.toggle(tc.modelData.id) }
          }
        }
      }
      Item { width: 1; height: 4 }
    }
  }
  // the clock faces: a picture of every face, drawn live and telling the time; the one in use is marked; a click changes the dock clock at once
  Component {
    id: clockFacesRow
    Item {
      id: cf
      width: parent ? parent.width : 400; height: 24 + pick.height + 8
      Text { x: 12; y: 2; text: row.label + "  (" + sc.root.clockFaces.length + " faces; click one)"; color: "#fff"; font.pixelSize: 13 }
      ClockPicker { id: pick; x: 8; y: 24; width: parent.width - 16; root: sc.root }
    }
  }
  // the language list: SnapDock's own 33 names, each written in its own language; "Automatic" follows the computer
  readonly property var languageNames: ({ en: "English", es: "Español", fr: "Français", de: "Deutsch", pt: "Português", it: "Italiano", nl: "Nederlands", pl: "Polski", sv: "Svenska", da: "Dansk", nb: "Norsk bokmål", fi: "Suomi", is: "Íslenska", tr: "Türkçe", el: "Ελληνικά", hu: "Magyar", lt: "Lietuvių", ga: "Gaeilge", ca: "Català", bs: "Bosanski", ar: "العربية", ur: "اردو", hi: "हिन्दी", bn: "বাংলা", ta: "தமிழ்", si: "සිංහල", th: "ไทย", vi: "Tiếng Việt", fil: "Filipino", ja: "日本語", ko: "한국어", zh: "中文", uz: "Oʻzbekcha" })
  Component {
    id: languageRow
    Item {
      width: parent ? parent.width : 400; height: 24 + flow.height + 10
      Text { x: 12; y: 2; text: row.label + "  (" + (sc.val("language", "auto") === "auto" ? Tr.t("Automatic") : (sc.languageNames[sc.val("language", "auto")] || "")) + ")"; color: "#fff"; font.pixelSize: 13 }
      Flow {
        id: flow
        x: 8; y: 24; width: parent.width - 16; spacing: 6
        Repeater {
          model: ["auto"].concat(Tr.codes)
          delegate: Rectangle {
            required property var modelData
            readonly property bool sel: sc.val("language", "auto") === modelData
            height: 26; radius: 13; width: lt.implicitWidth + 20
            color: sel ? "#2f84ff" : "#2b3142"; border.color: "#33ffffff"
            Text { id: lt; anchors.centerIn: parent; textFormat: Text.PlainText; text: modelData === "auto" ? Tr.t("Automatic") : sc.languageNames[modelData]; color: "#fff"; font.pixelSize: 12 }
            MouseArea { anchors.fill: parent; onClicked: sc.root.settingsCmd(["set", "language", modelData]) }
          }
        }
      }
    }
  }
  Component {
    id: dockLooksRow
    Item {
      id: dl
      readonly property bool fam: row.family === true
      width: parent ? parent.width : 400; height: 24 + dpk.height + (fam ? 44 : 8)
      Text { x: 12; y: 2; width: parent.width - 28; elide: Text.ElideRight; text: row.label + "  " + (fam ? Tr.t("(tap one)") : Tr.t("(7 looks; click one)")); color: "#fff"; font.pixelSize: 13 }
      DockLookPicker { id: dpk; x: 8; y: 24; width: parent.width - 16; root: sc.root; family: dl.fam; tw: Math.floor((width - 24) / 3); th: Math.round(tw * 0.32) }
      Pill {          // same card, one source of truth: this is the button of the "New dock looks" notice, kept here for good
        visible: dl.fam
        x: 12; y: 24 + dpk.height + 8
        label: (sc.root.dockStyle === "classic" && sc.root.menuStyle === "classic") ? Tr.t("Keep Classic") : Tr.t("Back to Classic")
        onClicked: { if (!(sc.root.dockStyle === "classic" && sc.root.menuStyle === "classic")) sc.root.settingsCmd(["set", "glassFamily", "classic"]) }
      }
    }
  }
  // three BIG look cards (drawings of the real looks, A / B / C), one under the other; a click changes the bar live (the bar watches the settings file)
  Component {
    id: barLooksRow
    Item {
      id: lr
      width: parent ? parent.width : 400; height: (barOn ? 0 : 74) + 3 * 150 + 2 * 8 + 12
      readonly property bool barOn: sc.val("bar", false) === true
      readonly property string cur: { var v = sc.val("barLook", "a"); return v === "b" || v === "c" ? v : "a" }
      readonly property var looks: [
        { v: "a", name: "A  Islands", sub: Tr.t("Three floating glass pills: workspaces, clock, status. Blue accent.") },
        { v: "b", name: "B  Edge-less", sub: Tr.t("No panel. A black island in the middle grows when you point at it.") },
        { v: "c", name: "C  Glass strip", sub: Tr.t("One light glass strip with a lane: the window title, or your scores and prices when the scroller is on.") }
      ]
      Rectangle {   // the bar is off: say so, and give the switch right here (a look is only visible while the SnapDock bar is on)
        id: offBanner
        visible: !lr.barOn
        x: 8; y: 6; width: parent.width - 16; height: 66; radius: 12; color: "#2a2410"; border.width: 1; border.color: "#66ffc94d"
        Text { x: 12; y: 8; width: parent.width - 24 - 150; wrapMode: Text.Wrap; color: "#ffe9b0"; font.pixelSize: 12
          text: Tr.t("The SnapDock top bar is off, so you will not see a look yet. Pick one below, or switch the bar on here.") }
        Rectangle {
          anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter } width: 130; height: 44; radius: 10; color: "#2f84ff"
          Text { anchors.centerIn: parent; text: Tr.t("Turn it on"); color: "#fff"; font.pixelSize: 13; font.weight: Font.DemiBold }
          MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: sc.root.settingsCmd(["set", "bar", "true"]) }
        }
      }
      Column {
        x: 8; y: (lr.barOn ? 0 : 74) + 6; width: parent.width - 16; spacing: 8
        Repeater {
          model: lr.looks
          delegate: Rectangle {
            id: lc
            required property var modelData
            readonly property bool sel: lr.cur === modelData.v
            width: parent.width; height: 150; radius: 14
            color: sel ? "#1a2a4a" : "#161a26"; border.width: sel ? 2 : 1; border.color: sel ? "#4c9bff" : "#33ffffff"
            Item {   // the drawing, 1.5 x bigger than it was drawn
              x: 8; y: 8; width: 180; height: 134
              Rectangle {
                width: 120; height: 89; radius: 9; clip: true; scale: 1.5; transformOrigin: Item.TopLeft
                gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: "#1b1646" } GradientStop { position: 1; color: "#40206a" } }
                Item { visible: lc.modelData.v === "a"; anchors.fill: parent
                  Rectangle { x: 6; y: 7; width: 22; height: 11; radius: 6; color: "#c0121a3a"; border.width: 1; border.color: "#30ffffff"
                    Rectangle { x: 4; y: 4; width: 8; height: 3; radius: 2; color: "#8ba7ff" } }
                  Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 7; width: 30; height: 11; radius: 6; color: "#c0121a3a"; border.width: 1; border.color: "#30ffffff"
                    Rectangle { anchors.centerIn: parent; width: 16; height: 3; radius: 2; color: "#d0ffffff" } }
                  Rectangle { anchors.right: parent.right; anchors.rightMargin: 6; y: 7; width: 28; height: 11; radius: 6; color: "#c0121a3a"; border.width: 1; border.color: "#30ffffff"
                    Row { anchors.centerIn: parent; spacing: 3; Repeater { model: 3; Rectangle { width: 4; height: 4; radius: 2; color: "#d0ffffff" } } } } }
                Item { visible: lc.modelData.v === "b"; anchors.fill: parent
                  Rectangle { width: parent.width; height: 26; gradient: Gradient { GradientStop { position: 0; color: "#a0050510" } GradientStop { position: 1; color: "#00050510" } } }
                  Text { x: 8; y: 5; text: "1  2  3"; color: "#fff"; font.pixelSize: 8; font.weight: Font.Bold }
                  Rectangle { x: 8; y: 16; width: 6; height: 2; radius: 1; color: "#ff7a59" }
                  Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 4; width: 34; height: 12; radius: 6; color: "#000"
                    Rectangle { anchors.centerIn: parent; width: 16; height: 3; radius: 2; color: "#d0ffffff" } }
                  Rectangle { anchors.right: parent.right; anchors.rightMargin: 8; y: 7; width: 22; height: 4; radius: 2; color: "#c0ffffff" } }
                Item { visible: lc.modelData.v === "c"; anchors.fill: parent
                  Rectangle { x: 5; y: 6; width: parent.width - 10; height: 14; radius: 7; color: "#eef0ff"
                    Rectangle { x: 5; y: 3; width: 8; height: 8; radius: 3; color: "#2f6bff" }
                    Rectangle { x: 18; y: 5; width: 34; height: 4; radius: 2; color: "#8a8fb0" }
                    Rectangle { anchors.right: parent.right; anchors.rightMargin: 6; y: 5; width: 20; height: 4; radius: 2; color: "#17152e" } } }
              }
            }
            Column {
              x: 204; y: 14; width: parent.width - 204 - 12; spacing: 6
              Text { textFormat: Text.PlainText; text: lc.modelData.name; color: "#fff"; font.pixelSize: 15; font.weight: Font.DemiBold }
              Text { width: parent.width; wrapMode: Text.Wrap; text: lc.modelData.sub; color: "#b8ffffff"; font.pixelSize: 12 }
              Text { visible: lc.sel; text: Tr.t("\u2713 In use"); color: "#7fd0ff"; font.pixelSize: 13; font.weight: Font.DemiBold }
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: sc.root.pickBarLook(lc.modelData.v) }
          }
        }
      }
    }
  }
  Component {
    id: barStateRow
    Column {
      id: bsc
      width: parent ? parent.width : 400; spacing: 8
      readonly property var inf: sc.root.barInfo
      readonly property bool known: inf !== null && inf !== undefined
      readonly property bool ours: known && inf.ours === true
      readonly property bool loaded: known && inf.loaded === true
      Component.onCompleted: sc.root.refreshBarState()
      Rectangle {
        x: 12; width: parent.width - 24; height: statusCol.implicitHeight + 20; radius: 10
        color: !bsc.known ? "#1d212d" : (bsc.ours && bsc.loaded ? "#16301f" : (bsc.ours ? "#3a2c12" : "#1d212d"))
        border.width: 1; border.color: !bsc.known ? "#33ffffff" : (bsc.ours && bsc.loaded ? "#4cc27a" : (bsc.ours ? "#e0a030" : "#33ffffff"))
        Column {
          id: statusCol
          x: 12; y: 10; width: parent.width - 24; spacing: 4
          Text { width: parent.width; wrapMode: Text.Wrap; color: "#fff"; font.pixelSize: 14; font.bold: true
            text: !bsc.known ? Tr.t("Checking your top bar ...") : (bsc.ours && bsc.loaded ? "SnapDock Bar is your top bar (look " + String(bsc.inf.look).toUpperCase() + "), loaded and running"
              : (bsc.ours ? "SnapDock Bar is chosen, but Omarchy's shell does not show it running yet. Press the blue button." : "Your top bar is Omarchy's built-in bar (" + bsc.inf.active + ")")) }
          Text { width: parent.width; wrapMode: Text.Wrap; color: "#b0ffffff"; font.pixelSize: 11; visible: bsc.known
            text: bsc.ours ? ("On it: your Omarchy plugins, the SnapDock label, " + bsc.inf.apps + " pinned app" + (bsc.inf.apps === 1 ? "" : "s") + ", " + bsc.inf.tools + " dock tool" + (bsc.inf.tools === 1 ? "" : "s") + ", the clock face and the window buttons.") : Tr.t("Press the blue button: your plugins come with you.") }
          Text { width: parent.width; wrapMode: Text.Wrap; color: "#ffd27a"; font.pixelSize: 11; visible: bsc.known && bsc.inf.stale === true
            text: Tr.t("Omarchy was updated: press the blue button to refresh.") }
        }
      }
      Row {
        x: 12; spacing: 10
        Rectangle {
          width: Math.floor((bsc.width - 34) / 2); height: 34; radius: 17; color: sc.root.barBusy ? "#27406e" : (bbHit.containsMouse ? "#3d8bff" : "#2f84ff"); border.color: "#55ffffff"
          Text { anchors.centerIn: parent; color: "#fff"; font.pixelSize: 13; font.bold: true; text: sc.root.barBusy ? Tr.t("Working ...") : (bsc.ours ? Tr.t("Refresh SnapDock Bar") : Tr.t("Use SnapDock Bar")) }
          MouseArea { id: bbHit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: sc.root.barUse() }
        }
        Rectangle {
          width: Math.floor((bsc.width - 34) / 2); height: 34; radius: 17; color: bbk.containsMouse ? "#2f3548" : "#2b3142"; border.color: "#33ffffff"; opacity: bsc.ours ? 1 : 0.55
          Text { anchors.centerIn: parent; color: "#fff"; font.pixelSize: 13; text: Tr.t("Back to Omarchy's bar") }
          MouseArea { id: bbk; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: sc.root.barBack() }
        }
      }
      Text { x: 12; width: parent.width - 24; wrapMode: Text.Wrap; visible: sc.root.barMsg !== ""; text: sc.root.barMsg
        color: sc.root.barBusy ? "#cfd8ff" : (sc.root.barMsgOk ? "#6fe39a" : "#ff8a8a"); font.pixelSize: 12 }
      Text { x: 12; width: parent.width - 24; wrapMode: Text.Wrap; color: "#88ffffff"; font.pixelSize: 11
        text: Tr.t("All your Omarchy plugins keep working. If SnapDock Bar fails to load, Omarchy shows its own bar again.") }
    }
  }
  Component {
    id: toggleRow
    Item {
      width: parent ? parent.width : 400; height: 46
      readonly property bool on: sc.val(row.key, row.def) === true
      Text { x: 12; y: 6; width: parent.width - 80; elide: Text.ElideRight; text: row.label; color: "#fff"; font.pixelSize: 13 }
      Text { x: 12; y: 25; width: parent.width - 80; elide: Text.ElideRight; visible: !!row.sub; text: row.sub || ""; color: "#a8ffffff"; font.pixelSize: 11 }
      Rectangle {
        anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
        width: 44; height: 24; radius: 12; color: on ? "#2f84ff" : "#2b3142"; border.color: "#33ffffff"
        Rectangle { y: 3; x: on ? 23 : 3; width: 18; height: 18; radius: 9; color: "#fff"; Behavior on x { NumberAnimation { duration: 90 } } }
        MouseArea { anchors.fill: parent; onClicked: sc.root.settingsCmd(["set", row.key, on ? "false" : "true"]) }
      }
      MouseArea { anchors { left: parent.left; top: parent.top; bottom: parent.bottom; right: parent.right; rightMargin: 62 } cursorShape: Qt.PointingHandCursor
        onClicked: sc.root.settingsCmd(["set", row.key, on ? "false" : "true"]) }   // the whole row is the switch, not only the little knob
    }
  }
  Component {
    id: choiceRow
    Item {
      width: parent ? parent.width : 400; height: 46
      Text { x: 12; anchors.verticalCenter: parent.verticalCenter; text: row.label; color: "#fff"; font.pixelSize: 13 }
      Row {
        anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter } spacing: 5
        Repeater {
          model: row.options
          delegate: Rectangle {
            required property var modelData
            readonly property bool sel: sc.val(row.key, row.def) === modelData.v
            width: 62; height: 26; radius: 13; color: sel ? "#2f84ff" : "#2b3142"; border.color: "#33ffffff"
            Text { anchors.centerIn: parent; text: modelData.t; color: "#fff"; font.pixelSize: 12 }
            MouseArea { anchors.fill: parent; onClicked: sc.root.settingsCmd(["set", row.key, String(modelData.v)]) }
          }
        }
      }
    }
  }
  Component {
    id: monRow
    Column {
      width: parent ? parent.width : 400; spacing: 8
      Text { x: 12; width: parent.width - 24; wrapMode: Text.Wrap; text: row.sub; color: "#88ffffff"; font.pixelSize: 11 }
      Repeater {
        model: Quickshell.screens
        delegate: Rectangle {
          id: mr
          required property var modelData
          width: parent.width; height: mcol.implicitHeight + 16; radius: 12; color: "#0cffffff"; border.color: isPri ? "#664CC2FF" : "#14ffffff"; border.width: 1
          readonly property bool on: sc.root.dockVisible(modelData.name)
          readonly property bool isPri: sc.root.isPrimary(modelData)
          readonly property var lay: sc.root.layoutOf(modelData)
          readonly property bool portrait: modelData.height > modelData.width
          Column {
            id: mcol; x: 10; y: 8; width: parent.width - 20; spacing: 7
            Row {
              width: parent.width; spacing: 8
              Text { id: mt; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 60; elide: Text.ElideRight; color: "#fff"; font.pixelSize: 13; font.weight: Font.DemiBold
                text: modelData.name + "  ·  " + modelData.width + "×" + modelData.height + (mr.portrait ? "  (portrait)" : "") + (mr.isPri ? "  ·  PRIMARY" : "") }
              Rectangle {
                anchors.verticalCenter: parent.verticalCenter; width: 44; height: 24; radius: 12; color: mr.on ? "#2f84ff" : "#2b3142"; border.color: "#33ffffff"
                Rectangle { y: 3; x: mr.on ? 23 : 3; width: 18; height: 18; radius: 9; color: "#fff"; Behavior on x { NumberAnimation { duration: 90 } } }
                MouseArea { anchors.fill: parent; onClicked: { if (mr.on) sc.root.closeDock(modelData.name); else sc.root.openDock(modelData.name) } }
              }
            }
            Text { text: Tr.t("Dock on this screen is on the…"); color: "#99ffffff"; font.pixelSize: 11; visible: mr.on }
            Row {
              spacing: 5; visible: mr.on
              Repeater {
                model: [ { v: "bottom", t: Tr.t("Bottom") }, { v: "top", t: Tr.t("Top") }, { v: "left", t: Tr.t("Left") }, { v: "right", t: Tr.t("Right") } ]
                delegate: Rectangle {
                  required property var modelData
                  readonly property bool sel: mr.lay.edge === modelData.v
                  width: 64; height: 26; radius: 13; color: sel ? "#2f84ff" : "#2b3142"; border.color: "#33ffffff"
                  Text { anchors.centerIn: parent; text: modelData.t; color: "#fff"; font.pixelSize: 12 }
                  MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: sc.root.setLayout(mr.modelData, modelData.v, "") }
                }
              }
            }
            Text { text: Tr.t("Icon size on this screen   (") + sc.root.sizeNow(modelData) + " px)"; color: "#99ffffff"; font.pixelSize: 11; visible: mr.on }
            Row {
              spacing: 5; visible: mr.on
              Rectangle { width: 34; height: 26; radius: 13; color: sm.containsMouse ? "#2a3346" : "#1c1f2b"; border.color: "#33ffffff"
                Text { anchors.centerIn: parent; text: "\u2212"; color: "#fff"; font.pixelSize: 16 }
                MouseArea { id: sm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: sc.root.stepSize(mr.modelData, -1) } }
              Rectangle { width: 34; height: 26; radius: 13; color: bg.containsMouse ? "#2a3346" : "#1c1f2b"; border.color: "#33ffffff"
                Text { anchors.centerIn: parent; text: "+"; color: "#fff"; font.pixelSize: 16 }
                MouseArea { id: bg; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: sc.root.stepSize(mr.modelData, 1) } }
              Repeater {
                model: [ { v: 0, t: Tr.t("Auto") }, { v: 36, t: "S" }, { v: 48, t: "M" }, { v: 60, t: "L" }, { v: 76, t: "XL" } ]
                delegate: Rectangle {
                  required property var modelData
                  readonly property bool sel: modelData.v === 0 ? mr.lay.size === 0 : mr.lay.size === modelData.v
                  width: modelData.v === 0 ? 52 : 38; height: 26; radius: 13; color: sel ? "#2f84ff" : "#2b3142"; border.color: "#33ffffff"
                  Text { anchors.centerIn: parent; text: modelData.t; color: "#fff"; font.pixelSize: 12 }
                  MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: sc.root.setSize(mr.modelData, modelData.v) }
                }
              }
            }
            Text { text: Tr.t("What it shows"); color: "#99ffffff"; font.pixelSize: 11; visible: mr.on }
            Row {
              spacing: 5; visible: mr.on
              Repeater {
                model: [ { v: "full", t: Tr.t("Everything") }, { v: "compact", t: Tr.t("Compact (essentials)") } ]
                delegate: Rectangle {
                  required property var modelData
                  readonly property bool sel: mr.lay.role === modelData.v
                  width: lbl.implicitWidth + 22; height: 26; radius: 13; color: sel ? "#2f84ff" : "#2b3142"; border.color: "#33ffffff"
                  Text { id: lbl; anchors.centerIn: parent; text: modelData.t; color: "#fff"; font.pixelSize: 12 }
                  MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: sc.root.setLayout(mr.modelData, "", modelData.v) }
                }
              }
              Rectangle {
                visible: !mr.isPri
                width: pl.implicitWidth + 22; height: 26; radius: 13; color: pm.containsMouse ? "#2a3346" : "#1c1f2b"; border.color: "#4CC2FF"
                Text { id: pl; anchors.centerIn: parent; text: Tr.t("Make this the primary screen"); color: "#fff"; font.pixelSize: 12 }
                MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: sc.root.setPrimary(mr.modelData) }
              }
            }
          }
        }
      }
      Text { x: 12; width: parent.width - 24; wrapMode: Text.Wrap; color: "#88ffffff"; font.pixelSize: 11
        text: Tr.t("The PRIMARY screen is where cards, Search and pop-ups open when you use a shortcut or the command line. Everything is remembered by monitor, so an unplugged-and-replugged screen keeps it. The last dock on screen can't be turned off. A narrow portrait screen starts as Compact so Settings is always reachable.") }
    }
  }
  Component {
    id: actionRow
    Item {
      width: parent ? parent.width : 400; height: 46
      Rectangle { anchors.fill: parent; anchors.margins: 1; radius: 9; color: ma.containsMouse ? "#222a3b" : "transparent" }
      Text { x: 12; y: 6; width: parent.width - 50; elide: Text.ElideRight; text: row.label; color: "#fff"; font.pixelSize: 13 }
      Text { x: 12; y: 25; width: parent.width - 50; elide: Text.ElideRight; visible: !!row.sub; text: row.sub || ""; color: "#88ffffff"; font.pixelSize: 11 }
      Text { anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter } text: "›"; color: "#99ffffff"; font.pixelSize: 20 }
      MouseArea {
        id: ma; anchors.fill: parent; hoverEnabled: true
        onClicked: {
          if (row.cmd) { var c = row.cmd.map(function(a) { return a === "%STATE%" ? sc.root.home + "/.local/state/snapdock" : a.replace("%BIN%", sc.root.binDir) }); sc.root.runAction(c); return }
          sc.open = false; sc.root.toggleCard(row.card, Where.screenName)
        }
      }
    }
  }
  readonly property string voiceLine: !root.hw ? "Voice search: checking this computer…"
    : !root.voiceOk ? "This computer is too slow for private on-device voice (" + root.hw.voice_reasons.join("; ") + "). You can use typing, or send your voice to a cloud provider with your own key: that sends the sound off this computer."
    : "This computer can do private voice search. It needs the speech engine (sudo pacman -S whisper-cpp, run by you) and a 74 MB model; nothing is downloaded until you ask, and nothing stays loaded while you are not talking."
  readonly property string liteLine: root.lite
    ? "Light mode is ON (" + root.liteWhy + "): no animations, flat icons, no background polling. Clock and weather refresh only when you ask."
    : (root.hw === null ? "Light mode: checking this computer…" : "Light mode is off: this computer can draw the full look. Choose On to save power or memory anyway.")
  // Voice engine: where your voice is understood. The decision lives in sd-voice (one place); this row only shows it and
  // sends the user's choice. "Cloud" and "On this computer + cloud" are the only ways audio can ever leave the computer.
  Component {
    id: voiceEngineRow
    Item {
      id: ve
      width: parent ? parent.width : 400; height: 112
      property var st: null
      Component.onCompleted: veStatus.run(["sd-voice", "status"])
      Cmd { id: veStatus; root: sc.root; tag: "voice-engine-status"; onDone: function(d, ok) { ve.st = ok ? d : null } }
      Cmd { id: veChoose; root: sc.root; tag: "voice-engine-choose"; onDone: function(d, ok) { veStatus.run(["sd-voice", "status"]) } }
      readonly property string cur: !st ? "" : st.typing_only ? "typing" : (st.engines && st.engines.length === 2) ? "both" : (st.engines && st.engines[0] === "cloud") ? "cloud" : (st.decided || (st.engines && st.engines[0] === "local")) ? "local" : "auto"
      Text { x: 12; y: 6; text: row.label; color: "#fff"; font.pixelSize: 13 }
      Flow {
        x: 12; y: 28; width: parent.width - 24; spacing: 6
        Repeater {
          model: [ { v: "local", t: Tr.t("On this computer (private)") }, { v: "cloud", t: Tr.t("Cloud") }, { v: "both", t: Tr.t("Both") }, { v: "typing", t: Tr.t("Typing only") } ]
          delegate: Rectangle {
            required property var modelData
            readonly property bool sel: ve.cur === modelData.v
            width: lbl.implicitWidth + 22; height: 26; radius: 13; color: sel ? "#2f84ff" : "#2b3142"; border.color: "#33ffffff"
            Text { id: lbl; anchors.centerIn: parent; text: modelData.t; color: "#fff"; font.pixelSize: 12 }
            MouseArea { anchors.fill: parent; onClicked: veChoose.run(["sd-voice", "choose", modelData.v, ve.st ? ve.st.provider : "groq"]) }
          }
        }
      }
      Text {
        x: 12; y: 62; width: parent.width - 24; wrapMode: Text.Wrap; font.pixelSize: 11; color: ve.st && ve.st.leaves_computer ? "#ffb347" : "#a8ffffff"
        text: !ve.st ? Tr.t("Checking this computer…")
            : ve.st.typing_only ? "Voice is off. Search and Help use typing."
            : ve.st.needs_choice ? "This computer is too slow for private on-device voice. Pick Cloud (your audio goes to " + ve.st.who + ") or Typing only. Nothing is sent until you also add your own key."
            : ve.st.active === "cloud" ? "Your voice is sent to " + ve.st.who + " over a secure connection when you hold the microphone: up to 12 seconds, nothing else."
            : ve.st.active === "local" ? "Your voice is understood on this computer. Nothing leaves it."
            : (ve.st.why_not ? ve.st.why_not.charAt(0).toUpperCase() + ve.st.why_not.slice(1) + "." : "")
      }
    }
  }
  // The key box: paste your own key, press Save. The key goes to `sd-help setkey` over STDIN (never on a command line, so it
  // never shows in a process list), is stored 0600 in your own config, and is never shown again (only "saved" or "not saved").
  Component {
    id: keyRow
    Item {
      id: kr
      width: parent ? parent.width : 400; height: 104
      readonly property string tool: row.tool || "sd-help"
      readonly property bool voiceKey: tool === "sd-voice"
      property string provider: voiceKey ? "groq" : "ollama"
      property string msg: ""
      property bool hasKey: false
      Component.onCompleted: ksCmd.run([tool, "status"])
      Cmd { id: ksCmd; root: sc.root; tag: "key-status"; onDone: function(d, ok) { if (ok && d) { kr.hasKey = d.has_key; if (d.provider) kr.provider = d.provider } } }
      Process {
        id: keySaver
        property string pv: "openai"
        command: [sc.root.binDir + "/" + kr.tool, "setkey", pv]
        stdinEnabled: true
        stdout: StdioCollector { onStreamFinished: { var d = {}; try { d = JSON.parse(text) } catch (e) {} kr.msg = d.saved ? "Saved." : (d.error || "Could not save."); keyField.text = ""; ksCmd.run([kr.tool, "status"]) } }
        stderr: StdioCollector { onStreamFinished: if (text.length) sc.root.log("helper-key stderr: <hidden>") }   // never log what a key command printed
      }
      Row { x: 12; y: 6; spacing: 6
        Text { anchors.verticalCenter: parent.verticalCenter; text: Tr.t("Provider"); color: "#fff"; font.pixelSize: 12 }
        Repeater { model: kr.voiceKey ? [ { v: "groq", t: "Groq" }, { v: "openai", t: "OpenAI" } ] : [ { v: "ollama", t: Tr.t("Ollama (this computer)") }, { v: "groq", t: "Groq" }, { v: "openai", t: "OpenAI" } ]
          delegate: Rectangle { required property var modelData; width: pt.implicitWidth + 16; height: 24; radius: 12; color: kr.provider === modelData.v ? "#2f84ff" : "#2b3142"
            Text { id: pt; anchors.centerIn: parent; text: modelData.t; color: "#fff"; font.pixelSize: 11 }
            MouseArea { anchors.fill: parent; onClicked: { kr.provider = modelData.v; if (modelData.v === "ollama") { keySaver.pv = "ollama"; keySaver.running = true; keySaver.write("\n") } } } } }
      }
      Rectangle { x: 12; y: 38; width: parent.width - 100; height: 30; radius: 8; color: "#0f1118"; border.color: "#22ffffff"; visible: kr.provider !== "ollama"
        TextInput { id: keyField; anchors { fill: parent; leftMargin: 8; rightMargin: 8 } verticalAlignment: TextInput.AlignVCenter; color: "#fff"; font.pixelSize: 12; echoMode: TextInput.Password; passwordCharacter: "•"; clip: true
          Text { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; color: "#66ffffff"; font.pixelSize: 12; visible: keyField.text.length === 0 && !keyField.activeFocus; text: kr.hasKey ? Tr.t("A key is saved. Paste a new one to replace it") : Tr.t("Paste your own key here") } } }
      Rectangle { x: parent.width - 80; y: 38; width: 68; height: 30; radius: 15; color: "#2457d6"; visible: kr.provider !== "ollama"; opacity: keyField.text.length > 7 ? 1 : 0.5
        Text { anchors.centerIn: parent; text: Tr.t("Save key"); color: "#fff"; font.pixelSize: 11 }
        MouseArea { anchors.fill: parent; onClicked: { if (keyField.text.length < 8) return; keySaver.pv = kr.provider; keySaver.running = true; keySaver.write(keyField.text + "\n") } } }
      Text { x: 12; y: 74; width: parent.width - 24; wrapMode: Text.Wrap; font.pixelSize: 11; color: kr.msg === "Saved." ? "#46d36b" : "#ffb4a8"
        text: kr.msg !== "" ? kr.msg : (kr.provider === "ollama" ? Tr.t("Ollama runs on this computer: no key, nothing is sent anywhere.") : "Make a free key on your provider's website, paste it here. SnapDock stores it only in your own config folder" + (kr.voiceKey ? Tr.t(". It is used only if you also said Yes to cloud voice.") : ".")) }
    }
  }
  Component {
    id: infoRow
    Text { width: parent ? parent.width - 24 : 380; x: 12; wrapMode: Text.Wrap; text: row.label; color: "#99ffffff"; font.pixelSize: 12; topPadding: 2; bottomPadding: 6 }
  }
}
