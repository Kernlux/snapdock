// 1UP Radio card - the full 3.5.7 feature set in the 4.0 card pattern.
//   S  compact now-playing bar            M  now playing + Up next + station picker
//   L  genre browser (left) + Now playing / Up next / Just played / Saved (right)
// Controls: Play/Pause, Live, Stop, Save song, Mute, volume bar (click/drag/wheel), S-M-L size switch.
// NEVER plays on its own: only a click on Play / Live / a station starts audio. Opening the card only reads status.
// The player itself is bin/sd-radio (mpv); it stops by itself once the card is closed (heartbeat via Widgets.radioOpen).
// A failing helper is caught: the card shows the helper's own message and the dock stays up.
import QtQuick
import Quickshell

Card {
  id: rc
  required property var root
  readonly property var w: root.wid
  readonly property var r: w.radio
  readonly property var st: r || ({})
  property string size: (st.size === "s" || st.size === "m" || st.size === "l") ? st.size : "m"
  property bool sizeTouched: false
  property bool pickerOpen: false
  property string say: ""

  title: collapsed ? "1UP Radio  \u00b7  " + (nowLine || (station.name || "")) : Tr.t("1UP Radio")
  mini: Round { d: 30; accent: true; anchors.verticalCenter: parent.verticalCenter; anchors.right: parent.right; glyph: rc.playing ? "\u275a\u275a" : (rc.busy || rc.buffering ? "\u2026" : "\u25b6"); onTapped: rc.playPause() }
  readonly property real maxW: Where.screen() ? Where.screen().width - 24 : 1200
  readonly property real maxH: Where.screen() ? Where.screen().height - 160 : 800
  cw: Math.min(size === "s" ? 440 : size === "m" ? 540 : 980, maxW)
  ch: Math.min(size === "s" ? 176 : size === "m" ? 430 : 580, maxH)
  onOpenChanged: { w.radioOpen = open || root.radioBarShown; if (open) { say = ""; pickerOpen = false; w.radioRefresh() } }

  // ---- derived state (all null-safe: the helper may be missing or still answering) ----
  readonly property bool running: st.running === true
  readonly property bool playing: st.playing === true
  readonly property bool paused: st.paused === true
  readonly property bool buffering: st.buffering === true
  readonly property bool muted: st.muted === true
  readonly property bool isSaved: st.is_saved === true
  readonly property var track: st.track || null
  readonly property var station: st.station || ({ name: "1UP Radio", id: "1up" })
  readonly property var stations: st.stations || []
  readonly property var genres: st.genres || []
  readonly property var next: st.next || []
  readonly property var prev: st.prev || []
  readonly property var saved: st.saved || []
  readonly property int dur: st.dur || 0
  property int elapsed: st.elapsed || 0
  property bool busy: false
  readonly property string problem: st.problem || ""
  readonly property var missing: st.missing || []
  readonly property real vol: (st.volume === undefined ? 70 : st.volume) / 100
  readonly property string nowArtist: track ? (track.artist || track.name || "") : ""
  readonly property string nowTitle: track && track.artist ? (track.title || "") : ""
  readonly property string nowLine: track ? nowArtist : (st.live ? (station.name || "") : (problem !== "" ? problem : (r ? "Not playing" : "Finding out…")))
  onPlayingChanged: if (playing) busy = false
  onRChanged: { elapsed = (r && r.elapsed) || 0; if (r && !sizeTouched && r.size) size = r.size }   // read r itself: the st binding has not re-evaluated yet when this fires

  // the second hand of the progress bar: ticks only while the card is open AND a track is playing
  Timer { interval: 1000; repeat: true; running: rc.open && rc.playing; onTriggered: if (rc.dur > 0) rc.elapsed = Math.min(rc.dur, rc.elapsed + 1) }

  // ---- commands: fire-and-forget (the helper is a small python program; a failure only shows a message) ----
  readonly property string helper: root.binDir ? root.binDir + "/sd-radio" : "sd-radio"
  function cmd(args) { Quickshell.execDetached([helper].concat(args)); soon.restart() }
  Timer { id: soon; interval: 400; onTriggered: rc.w.radioRefresh() }
  Timer { id: soonPlay; interval: 300; onTriggered: { rc.cmd(["play"]) } }
  function play() { busy = true; say = ""; cmd(["play"]) }
  function playPause() { if (!running) play(); else cmd(["toggle"]) }
  function live() { busy = !running; say = ""; cmd(running ? ["play", "--live"] : ["play"]) }
  function stopIt() { busy = false; cmd(["stop"]) }
  function setVolume(v) { v = Math.max(0, Math.min(100, Math.round(v))); cmd(["volume", String(v)]) }
  function mute() { cmd(["mute"]) }
  function saveSong() { if (track) cmd(["save"]) }
  function chooseStation(id) { pickerOpen = false; busy = true; say = ""; cmd(["station", id]); soonPlay.restart() }
  function setSize(k) { size = k; sizeTouched = true; cmd(["size", k]) }
  function byId(id) { for (var i = 0; i < stations.length; i++) if (stations[i].id === id) return stations[i]; return null }
  function mmss(s) { s = Math.max(0, Math.round(s)); var m = Math.floor(s / 60), x = s % 60; return m + ":" + (x < 10 ? "0" : "") + x }
  function art(stn) { return stn && stn.logo && stn.logo.indexOf("/") === 0 ? "file://" + stn.logo : Qt.resolvedUrl("icons/radio@128.png") }
  // ---- the station browser: genres > stations > the sub-channels of a family (The Portal has 50, T.DOT 6 has 9) ----
  property string filter: ""
  property var opened: ({})                 // family id -> true/false (the user's choice); the family of the station that is playing starts open
  function famOpen(id) { return opened[id] !== undefined ? opened[id] === true : (station.family === id || station.id === id && false) }
  function toggleFam(id) { var o = {}; for (var k in opened) o[k] = opened[k]; o[id] = !famOpen(id); opened = o }
  function kids(id) { var out = []; for (var i = 0; i < stations.length; i++) if (stations[i].family === id) out.push(stations[i]); return out }
  function rowOf(s, level, count) { return { head: false, name: level ? (s.short || s.name) : s.name, id: s.id, tag: s.tagline || "", soon: s.soon === true, logo: s.logo || "", level: level, kids: count || 0, fam: s.id } }
  readonly property var rows: {
    var out = [], q = filter.trim().toLowerCase(), i, g
    if (q.length > 0) {   // searching: every station that matches, whatever family it belongs to
      for (i = 0; i < stations.length; i++) {
        var s = stations[i]
        if ((s.name + " " + (s.tagline || "") + " " + (s.sub || "")).toLowerCase().indexOf(q) >= 0) out.push(rowOf(s, 0, 0))
      }
      if (out.length === 0) out.push({ head: true, name: "No station matches \u201c" + filter.trim() + "\u201d", id: "none" })
      return out
    }
    for (g = 0; g < genres.length; g++) {
      out.push({ head: true, name: genres[g].name, id: "g:" + genres[g].id })
      var ids = genres[g].stations || []
      for (i = 0; i < ids.length; i++) {
        var st = byId(ids[i])
        if (!st || st.family) continue                       // sub-channels are listed under their family
        var ks = kids(st.id)
        out.push(rowOf(st, 0, ks.length))
        if (ks.length > 0 && famOpen(st.id)) for (var j = 0; j < ks.length; j++) out.push(rowOf(ks[j], 1, 0))
      }
    }
    return out
  }

  // ---- little parts ----
  component Round: Rectangle {
    id: rb
    property string glyph: ""
    property bool accent: false
    property bool lit: false
    property real d: 30
    signal tapped()
    width: d; height: d; radius: d / 2
    color: accent ? (rbm.containsMouse ? "#4a85ff" : "#2F6BFF") : (rbm.containsMouse ? "#2a3346" : (lit ? "#55F5C542" : "#1c1f2b"))
    border.color: "#33ffffff"; border.width: 1
    Text { textFormat: Text.PlainText; anchors.centerIn: parent; text: rb.glyph; color: "#ffffff"; font.pixelSize: rb.d * 0.44 }
    MouseArea { id: rbm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: rb.tapped() }
  }
  component VolumeBar: Item {
    id: vb
    height: 24
    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 6; radius: 3; color: "#26ffffff" }
    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width * rc.vol; height: 6; radius: 3; color: rc.muted ? "#55ffffff" : "#4CC2FF" }
    Rectangle { x: Math.max(0, Math.min(parent.width - 14, parent.width * rc.vol - 7)); anchors.verticalCenter: parent.verticalCenter; width: 14; height: 14; radius: 7; color: "#ffffff"
      scale: vm.pressed || vm.containsMouse ? 1.15 : 1 }
    MouseArea { id: vm; anchors.fill: parent; hoverEnabled: true
      function at(x) { rc.setVolume(100 * Math.max(0, Math.min(1, x / width))) }
      onPressed: function(m) { at(m.x) }
      onPositionChanged: function(m) { if (pressed) at(m.x) }
      onWheel: function(e) { rc.setVolume(rc.vol * 100 + (e.angleDelta.y > 0 ? 5 : -5)) } }
  }
  component Progress: Item {
    visible: rc.track !== null && rc.dur > 0
    height: visible ? 20 : 0
    Rectangle { width: parent.width; height: 5; radius: 2.5; color: "#26ffffff" }
    Rectangle { width: rc.dur > 0 ? parent.width * Math.min(1, rc.elapsed / rc.dur) : 0; height: 5; radius: 2.5; color: "#4CC2FF" }
    Text { textFormat: Text.PlainText; y: 8; anchors.left: parent.left; text: rc.mmss(rc.elapsed); color: "#99ffffff"; font.pixelSize: 10 }
    Text { textFormat: Text.PlainText; y: 8; anchors.right: parent.right; text: rc.mmss(rc.dur); color: "#99ffffff"; font.pixelSize: 10 }
  }
  component TrackList: Item {
    id: tl
    property string heading: ""
    property var items: []
    property bool times: true
    Text { textFormat: Text.PlainText; id: tlh; width: parent.width; elide: Text.ElideRight; text: tl.heading.toUpperCase(); color: "#88ffffff"; font { pixelSize: 10; letterSpacing: 1.1; weight: Font.DemiBold } }
    ListView {
      id: tlv
      anchors { left: parent.left; right: parent.right; top: tlh.bottom; topMargin: 4 }
      clip: true; spacing: 3; boundsBehavior: Flickable.StopAtBounds
      // show whole rows only (no half-row peeking out at the bottom); the list still scrolls
      height: Math.max(36, Math.floor((tl.height - tlh.height - 4 + 3) / 39) * 39 - 3)
      model: tl.items
      delegate: Item {
        required property var modelData
        required property int index
        width: ListView.view ? ListView.view.width : 0; height: 36
        Rectangle { anchors.fill: parent; radius: 8; color: index === 0 ? "#18ffffff" : "#0cffffff" }
        Column {
          anchors { left: parent.left; leftMargin: 9; right: tm.left; rightMargin: 6; verticalCenter: parent.verticalCenter }
          Text { textFormat: Text.PlainText; width: parent.width; elide: Text.ElideRight; text: modelData.artist || modelData.name || ""; color: "#ffffff"; font { pixelSize: 12; weight: Font.DemiBold } }
          Text { textFormat: Text.PlainText; width: parent.width; elide: Text.ElideRight; visible: text !== ""; text: modelData.artist ? (modelData.title || "") : ""; color: "#aaffffff"; font.pixelSize: 11 }
        }
        Text { id: tm; anchors { right: parent.right; rightMargin: 9; verticalCenter: parent.verticalCenter }
          text: tl.times && modelData.start ? Qt.formatTime(new Date(modelData.start * 1000), "HH:mm") : ""; color: "#80ffffff"; font.pixelSize: 10 }
      }
      Text { visible: tl.items.length === 0; anchors { left: parent.left; right: parent.right } wrapMode: Text.WordWrap; text: "—"; color: "#66ffffff"; font.pixelSize: 11 }
    }
  }
  component BrowserBox: Item {
    id: bb
    Rectangle {   // search box: 67 stations are too many to scroll
      id: sbox
      anchors { left: parent.left; right: parent.right; top: parent.top } height: 28; radius: 14
      color: "#1c1f2b"; border.color: sti.activeFocus ? "#4CC2FF" : "#33ffffff"; border.width: 1
      TextInput { id: sti; anchors { fill: parent; leftMargin: 12; rightMargin: 28 } verticalAlignment: TextInput.AlignVCenter; color: "#ffffff"; font.pixelSize: 12; clip: true
        selectByMouse: true; onTextChanged: rc.filter = text
        Text { textFormat: Text.PlainText; anchors.fill: parent; verticalAlignment: Text.AlignVCenter; visible: sti.text === ""; color: "#66ffffff"; font.pixelSize: 12; text: Tr.t("Search all ") + rc.stations.length + " stations\u2026" } }
      Text { visible: sti.text !== ""; anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter } text: "\u2715"; color: "#aaffffff"; font.pixelSize: 11
        MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: { sti.text = ""; sti.forceActiveFocus() } } }
    }
    Browser { anchors { left: parent.left; right: parent.right; top: sbox.bottom; topMargin: 6; bottom: parent.bottom } }
  }
  component Browser: ListView {
    clip: true; spacing: 0; boundsBehavior: Flickable.StopAtBounds
    model: rc.rows
    delegate: Item {
      required property var modelData
      width: ListView.view ? ListView.view.width : 0
      height: modelData.head ? 26 : (modelData.level ? 34 : 40)
      Text { visible: modelData.head === true; anchors { left: parent.left; leftMargin: 6; right: parent.right; bottom: parent.bottom; bottomMargin: 3 } elide: Text.ElideRight
        text: (modelData.name || "").toUpperCase(); color: "#88ffffff"; font { pixelSize: 10; letterSpacing: 1.2; weight: Font.DemiBold } }
      Rectangle {
        visible: modelData.head !== true
        anchors.fill: parent; anchors.bottomMargin: 2; anchors.leftMargin: modelData.level ? 22 : 0; radius: 10
        opacity: modelData.soon ? 0.5 : 1
        color: srm.containsMouse && !modelData.soon ? "#2a3346" : (modelData.id === rc.station.id ? "#332F6BFF" : (modelData.level ? "#07ffffff" : "#0cffffff"))
        Image { id: srImg; x: 7; anchors.verticalCenter: parent.verticalCenter; width: modelData.level ? 20 : 26; height: width; fillMode: Image.PreserveAspectFit; sourceSize: Qt.size(64, 64)
          asynchronous: true; source: modelData.logo ? "file://" + modelData.logo : Qt.resolvedUrl("icons/radio@48.png") }
        Column {
          anchors { left: srImg.right; leftMargin: 9; right: eq.left; rightMargin: 6; verticalCenter: parent.verticalCenter }
          Text { textFormat: Text.PlainText; width: parent.width; elide: Text.ElideRight; text: modelData.name || ""; color: "#ffffff"; font { pixelSize: modelData.level ? 11 : 12; weight: Font.DemiBold } }
          Text { textFormat: Text.PlainText; visible: !modelData.level; width: parent.width; elide: Text.ElideRight; text: modelData.soon ? Tr.t("Coming soon") : (modelData.kids ? modelData.kids + " channels  \u00b7  " : "") + (modelData.tag || ""); color: "#99ffffff"; font.pixelSize: 10 }
        }
        Text { textFormat: Text.PlainText; id: eq; anchors { right: fold.left; rightMargin: 4; verticalCenter: parent.verticalCenter } text: modelData.id === rc.station.id && rc.playing ? "\u266a" : ""; color: "#4CC2FF"; font.pixelSize: 14 }
        Rectangle {   // fold / unfold the family's channels
          id: fold
          visible: modelData.kids > 0
          anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter } width: visible ? 30 : 0; height: 30; radius: 8
          color: fm.containsMouse ? "#33ffffff" : "#14ffffff"
          Text { textFormat: Text.PlainText; anchors.centerIn: parent; text: rc.famOpen(modelData.fam) ? "\u25b4" : "\u25be"; color: "#ffffff"; font.pixelSize: 13 }
          MouseArea { id: fm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: rc.toggleFam(modelData.fam) }
        }
        MouseArea { id: srm; anchors.fill: parent; anchors.rightMargin: modelData.kids > 0 ? 36 : 0; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton; cursorShape: modelData.soon ? Qt.ArrowCursor : Qt.PointingHandCursor
          onClicked: function(m) {
            if (m.button === Qt.RightButton) {
              var sid = modelData.id
              rc.menuAt(srm, m.x, m.y, modelData.name, [
                { label: Tr.t("Play this station"), disabled: modelData.soon, run: function() { rc.chooseStation(sid) } },
                { label: Tr.t("Use it, but don't play yet"), disabled: modelData.soon, run: function() { rc.cmd(["station", sid]) } },
                { sep: true },
                { label: Tr.t("Open its website"), run: function() { var st = rc.byId(sid); if (st && st.site) Quickshell.execDetached([rc.root.binDir + "/sd-open", st.site]) } }
              ])
            } else if (!modelData.soon) rc.chooseStation(modelData.id)
          } }
      }
    }
  }
  component SizeSwitch: Row {
    spacing: 4
    Repeater {
      model: ["s", "m", "l"]
      delegate: Rectangle {
        required property string modelData
        width: 26; height: 22; radius: 7
        color: rc.size === modelData ? "#772F6BFF" : (szm.containsMouse ? "#2a3346" : "#1c1f2b"); border.color: "#33ffffff"; border.width: 1
        Text { textFormat: Text.PlainText; anchors.centerIn: parent; text: modelData.toUpperCase(); color: "#ffffff"; font { pixelSize: 10; weight: Font.DemiBold } }
        MouseArea { id: szm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: rc.setSize(modelData) }
      }
    }
  }

  SizeSwitch { anchors { right: parent.right; top: parent.top; topMargin: -40; rightMargin: 104 } }
  Pill { anchors { right: parent.right; top: parent.top; topMargin: -43; rightMargin: 198 } height: 26; label: Tr.t("\u2594 Top bar"); onClicked: { rc.open = false; root.radioBarDock(Where.screenName) } }
  function menuTest() { ctx.show(120, 120, "1UP Radio", cardEntries()) }
  function cardEntries() { return [
        { label: playing ? Tr.t("Pause") : Tr.t("Play"), run: function() { playPause() } },
        { label: Tr.t("Live"), run: function() { live() } },
        { label: Tr.t("Stop"), disabled: !running, run: function() { stopIt() } },
        { label: muted ? Tr.t("Unmute") : Tr.t("Mute"), run: function() { mute() } },
        { label: Tr.t("Save this song"), disabled: !track, run: function() { saveSong() } },
        { sep: true },
        { label: Tr.t("Size: small"), sub: size === "s" ? "✓" : "", run: function() { setSize("s") } },
        { label: Tr.t("Size: medium"), sub: size === "m" ? "✓" : "", run: function() { setSize("m") } },
        { label: Tr.t("Size: large"), sub: size === "l" ? "✓" : "", run: function() { setSize("l") } },
        { sep: true },
        { label: Tr.t("Put the player in the top bar"), run: function() { rc.open = false; root.radioBarDock(Where.screenName) } } ] }
  MouseArea {   // right-click anywhere on the card background: transport + size shortcuts
    anchors.fill: parent; acceptedButtons: Qt.RightButton; z: -1
    onClicked: function(m) {
      rc.menuAt(this, m.x, m.y, "1UP Radio", rc.cardEntries())
    } }

  // a missing player or a failing helper is said out loud; nothing here can take the dock down
  Text {
    id: warn
    visible: rc.missing.length > 0 || rc.say !== ""
    anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
    wrapMode: Text.Wrap; color: "#ffb454"; font.pixelSize: 11
    text: rc.say !== "" ? rc.say : ("The radio needs " + rc.missing.join(" and ") + " installed:  sudo pacman -S " + rc.missing.join(" "))
  }

  // ======================================================== S: compact bar
  Item {
    visible: rc.size === "s"
    anchors { left: parent.left; right: parent.right; top: parent.top; bottom: warn.visible ? warn.top : parent.bottom }
    Image { id: sArt; x: 0; y: 0; width: 52; height: 52; fillMode: Image.PreserveAspectFit; sourceSize: Qt.size(128, 128); asynchronous: true; source: rc.art(rc.station) }
    Column {
      anchors { left: sArt.right; leftMargin: 10; right: sPlay.left; rightMargin: 10; top: parent.top }
      spacing: 1
      Text { textFormat: Text.PlainText; width: parent.width; elide: Text.ElideRight; text: rc.nowLine; color: "#ffffff"; font { pixelSize: 14; weight: Font.DemiBold } }
      Text { textFormat: Text.PlainText; width: parent.width; elide: Text.ElideRight; visible: text !== ""; text: rc.nowTitle; color: "#ccffffff"; font.pixelSize: 12 }
      Text { textFormat: Text.PlainText; width: parent.width; elide: Text.ElideRight; text: (rc.playing ? "● " : "") + (rc.station.name || ""); color: rc.playing ? "#ff6b78" : "#88ffffff"; font.pixelSize: 11 }
    }
    Round { id: sPlay; d: 44; accent: true; anchors { right: parent.right; top: parent.top; topMargin: 4 }
      glyph: rc.playing ? "❚❚" : (rc.busy || rc.buffering ? "…" : "▶"); onTapped: rc.playPause() }
    Row {
      anchors { left: parent.left; right: parent.right; bottom: parent.bottom } spacing: 8; height: 28
      Round { d: 26; glyph: rc.muted ? "🔇" : "🔊"; onTapped: rc.mute(); anchors.verticalCenter: parent.verticalCenter }
      VolumeBar { width: parent.width - 26 * 3 - 3 * 8; anchors.verticalCenter: parent.verticalCenter }
      Round { d: 26; glyph: rc.isSaved ? "♥" : "♡"; lit: rc.isSaved; opacity: rc.track ? 1 : 0.4; onTapped: rc.saveSong(); anchors.verticalCenter: parent.verticalCenter }
      Round { d: 26; glyph: "■"; opacity: rc.running ? 1 : 0.4; onTapped: rc.stopIt(); anchors.verticalCenter: parent.verticalCenter }
    }
  }

  // ======================================================== M: controls + picker
  Item {
    visible: rc.size === "m"
    anchors { left: parent.left; right: parent.right; top: parent.top; bottom: warn.visible ? warn.top : parent.bottom; bottomMargin: warn.visible ? 6 : 0 }
    Image { id: mArt; x: 0; y: 0; width: 52; height: 52; fillMode: Image.PreserveAspectFit; sourceSize: Qt.size(128, 128); asynchronous: true; source: rc.art(rc.station) }
    Column {
      anchors { left: mArt.right; leftMargin: 10; right: parent.right; verticalCenter: mArt.verticalCenter } spacing: 2
      Row { spacing: 6; width: parent.width
        Text { textFormat: Text.PlainText; width: Math.min(implicitWidth, parent.width - (rc.playing ? 72 : 0)); elide: Text.ElideRight; text: rc.station.name || Tr.t("Radio"); color: "#ffffff"; font { pixelSize: 17; weight: Font.DemiBold } }
        Rectangle { visible: rc.playing; anchors.verticalCenter: parent.verticalCenter; width: onAir.implicitWidth + 12; height: 16; radius: 8; color: "#e0303f"
          Text { id: onAir; anchors.centerIn: parent; text: "ON AIR"; color: "#ffffff"; font { pixelSize: 8; weight: Font.Bold; letterSpacing: 1 } } }
      }
      Text { textFormat: Text.PlainText; width: parent.width; elide: Text.ElideRight; text: rc.station.tagline || ""; color: "#88ffffff"; font.pixelSize: 11 }
    }
    Rectangle {
      id: mPick
      anchors { left: parent.left; right: parent.right; top: mArt.bottom; topMargin: 10 }
      height: 28; radius: 14; color: pkm.containsMouse || rc.pickerOpen ? "#2a3346" : "#1c1f2b"; border.color: "#33ffffff"; border.width: 1
      Text { anchors { left: parent.left; leftMargin: 12; right: parent.right; rightMargin: 28; verticalCenter: parent.verticalCenter } elide: Text.ElideRight
        text: Tr.t("Station: ") + (rc.station.name || "") + "   \u00b7   browse " + rc.stations.length + " stations"; color: "#ffffff"; font.pixelSize: 11 }
      Text { textFormat: Text.PlainText; anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter } text: rc.pickerOpen ? "▴" : "▾"; color: "#aaffffff"; font.pixelSize: 12 }
      MouseArea { id: pkm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: rc.pickerOpen = !rc.pickerOpen }
    }
    BrowserBox { visible: rc.pickerOpen; anchors { left: parent.left; right: parent.right; top: mPick.bottom; topMargin: 8; bottom: mCtl.top; bottomMargin: 8 } }
    Item {
      visible: !rc.pickerOpen
      anchors { left: parent.left; right: parent.right; top: mPick.bottom; topMargin: 8; bottom: mCtl.top; bottomMargin: 8 }
      Rectangle {
        id: mNow
        width: parent.width; height: Math.min(parent.height, mNowCol.implicitHeight + 24); radius: 14
        gradient: Gradient { GradientStop { position: 0; color: "#382F6BFF" } GradientStop { position: 1; color: "#102F6BFF" } }
        border.width: 1; border.color: "#14ffffff"
        Column {
          id: mNowCol
          x: 12; y: 12; width: parent.width - 24; spacing: 3
          Text { width: parent.width; text: Tr.t("NOW PLAYING"); color: "#88ffffff"; font { pixelSize: 10; letterSpacing: 1.2; weight: Font.DemiBold } }
          Text { textFormat: Text.PlainText; width: parent.width; elide: Text.ElideRight; text: rc.nowLine; color: "#ffffff"; font { pixelSize: 15; weight: Font.DemiBold } }
          Text { textFormat: Text.PlainText; visible: text !== ""; width: parent.width; elide: Text.ElideRight; text: rc.nowTitle; color: "#ddffffff"; font.pixelSize: 13 }
          Item { width: 1; height: 3 }
          Progress { width: parent.width }
        }
      }
      TrackList { anchors { left: parent.left; right: parent.right; top: mNow.bottom; topMargin: 10; bottom: parent.bottom } heading: "Up next"; items: rc.next.slice(0, 3) }
    }
    Item {
      id: mCtl
      anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 44
      Row { anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter; spacing: 8
        Round { d: 44; accent: true; glyph: rc.playing ? "❚❚" : (rc.busy || rc.buffering ? "…" : "▶"); onTapped: rc.playPause(); anchors.verticalCenter: parent.verticalCenter }
        Pill { label: Tr.t("Live"); accent: rc.playing && !rc.paused; onClicked: rc.live(); anchors.verticalCenter: parent.verticalCenter }
        Round { d: 30; glyph: "■"; opacity: rc.running ? 1 : 0.4; onTapped: rc.stopIt(); anchors.verticalCenter: parent.verticalCenter }
        Round { d: 30; glyph: rc.isSaved ? "♥" : "♡"; lit: rc.isSaved; opacity: rc.track ? 1 : 0.4; onTapped: rc.saveSong(); anchors.verticalCenter: parent.verticalCenter }
      }
      Row { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 8
        Round { d: 30; glyph: rc.muted ? "🔇" : "🔊"; onTapped: rc.mute(); anchors.verticalCenter: parent.verticalCenter }
        VolumeBar { width: 96; anchors.verticalCenter: parent.verticalCenter }
      }
    }
  }

  // ======================================================== L: browser + queues
  Item {
    visible: rc.size === "l"
    anchors { left: parent.left; right: parent.right; top: parent.top; bottom: warn.visible ? warn.top : parent.bottom; bottomMargin: warn.visible ? 6 : 0 }
    BrowserBox { id: lBrowse; anchors { left: parent.left; top: parent.top; bottom: parent.bottom } width: Math.min(320, parent.width * 0.38) }
    Item {
      id: lRight
      anchors { left: lBrowse.right; leftMargin: 14; right: parent.right; top: parent.top; bottom: parent.bottom }
      Image { id: lArt; x: 0; y: 0; width: 56; height: 56; fillMode: Image.PreserveAspectFit; sourceSize: Qt.size(128, 128); asynchronous: true; source: rc.art(rc.station) }
      Column {
        anchors { left: lArt.right; leftMargin: 10; right: parent.right; verticalCenter: lArt.verticalCenter } spacing: 2
        Row { spacing: 6; width: parent.width
          Text { textFormat: Text.PlainText; width: Math.min(implicitWidth, parent.width - (rc.playing ? 72 : 0)); elide: Text.ElideRight; text: rc.station.name || Tr.t("Radio"); color: "#ffffff"; font { pixelSize: 17; weight: Font.DemiBold } }
          Rectangle { visible: rc.playing; anchors.verticalCenter: parent.verticalCenter; width: onAirL.implicitWidth + 12; height: 16; radius: 8; color: "#e0303f"
            Text { id: onAirL; anchors.centerIn: parent; text: "ON AIR"; color: "#ffffff"; font { pixelSize: 8; weight: Font.Bold; letterSpacing: 1 } } }
        }
        Text { textFormat: Text.PlainText; width: parent.width; elide: Text.ElideRight; text: rc.station.sub || rc.station.tagline || ""; color: "#88ffffff"; font.pixelSize: 11 }
      }
      Rectangle {
        id: lNow
        anchors { left: parent.left; right: parent.right; top: lArt.bottom; topMargin: 10 }
        height: lNowCol.implicitHeight + 24; radius: 14
        gradient: Gradient { GradientStop { position: 0; color: "#382F6BFF" } GradientStop { position: 1; color: "#102F6BFF" } }
        border.width: 1; border.color: "#14ffffff"
        Column {
          id: lNowCol
          x: 12; y: 12; width: parent.width - 24; spacing: 3
          Text { width: parent.width; text: Tr.t("NOW PLAYING"); color: "#88ffffff"; font { pixelSize: 10; letterSpacing: 1.2; weight: Font.DemiBold } }
          Text { textFormat: Text.PlainText; width: parent.width; elide: Text.ElideRight; text: rc.nowLine; color: "#ffffff"; font { pixelSize: 15; weight: Font.DemiBold } }
          Text { textFormat: Text.PlainText; visible: text !== ""; width: parent.width; elide: Text.ElideRight; text: rc.nowTitle; color: "#ddffffff"; font.pixelSize: 13 }
          Item { width: 1; height: 3 }
          Progress { width: parent.width }
        }
      }
      Row {
        id: lLists
        anchors { left: parent.left; right: parent.right; top: lNow.bottom; topMargin: 10; bottom: lCtl.top; bottomMargin: 8 }
        spacing: 10
        TrackList { width: (parent.width - 20) / 3; height: parent.height; heading: "Up next"; items: rc.next.slice(0, 6) }
        TrackList { width: (parent.width - 20) / 3; height: parent.height; heading: "Just played"; items: rc.prev.slice(0, 6) }
        TrackList { width: (parent.width - 20) / 3; height: parent.height; heading: "Saved"; items: rc.saved.slice(0, 20); times: false }
      }
      Item {
        id: lCtl
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 44
        Row { anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter; spacing: 8
          Round { d: 44; accent: true; glyph: rc.playing ? "❚❚" : (rc.busy || rc.buffering ? "…" : "▶"); onTapped: rc.playPause(); anchors.verticalCenter: parent.verticalCenter }
          Pill { label: Tr.t("Live"); accent: rc.playing && !rc.paused; onClicked: rc.live(); anchors.verticalCenter: parent.verticalCenter }
          Round { d: 30; glyph: "■"; opacity: rc.running ? 1 : 0.4; onTapped: rc.stopIt(); anchors.verticalCenter: parent.verticalCenter }
          Round { d: 30; glyph: rc.isSaved ? "♥" : "♡"; lit: rc.isSaved; opacity: rc.track ? 1 : 0.4; onTapped: rc.saveSong(); anchors.verticalCenter: parent.verticalCenter }
        }
        Row { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 8
          Round { d: 30; glyph: rc.muted ? "🔇" : "🔊"; onTapped: rc.mute(); anchors.verticalCenter: parent.verticalCenter }
          VolumeBar { width: 110; anchors.verticalCenter: parent.verticalCenter }
        }
      }
    }
  }
}
