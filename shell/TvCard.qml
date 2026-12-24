// Live TV card: free public channels, now/next guide, favourites. Port of 3.5.7 Tv.qml onto the Card pattern.
// Keys (card focused): Up/Down channel, M mute, F full screen, G what's on, Esc close (or leave full screen).
// Rules: opening the card only READS the cache (bin/sd-tv data). Nothing is downloaded (channel list, guide,
// logos, video) and nothing plays until you press a channel / Play / Update. Close = player destroyed.
// No timers run while the card is closed. Channel logos are NOT fetched (third-party hosts): monogram tiles.
import QtQuick
import QtMultimedia
import Quickshell

Card {
  id: c
  required property var root
  property bool autoRefresh: false     // true: `sd-tv refresh` (age-respecting) when the card opens. Default: only on the Update button.
  property bool startMuted: false      // harness/tests only
  property string size: "m"            // s | m | l
  property bool full: false
  property int baseW: 1000
  property int baseH: 600
  readonly property int sw: screen ? screen.width : 1280
  readonly property int sh: screen ? screen.height : 720

  title: Tr.t("Live TV")
  cw: full ? sw : Math.min(baseW, sw - 24)
  ch: full ? sh : Math.min(baseH, sh - 140)
  anchors { top: c.full; left: c.full; right: c.full; bottom: true }
  margins.bottom: full ? 0 : 110

  // ---- state
  property var channels: []
  property var groups: []
  property var guide: ({})
  property var favs: []
  property string last: ""
  property bool haveCache: false
  property int tvAge: -1
  property string group: ""
  property string query: ""
  property var current: null
  property int srcIdx: 0
  property bool muted: startMuted
  property bool showGuide: false
  property string problem: ""          // user-visible message when a channel fails
  property string note: ""             // transient info (refresh result)
  property bool trying: false          // a source is loading and not yet buffered
  property bool failPending: false
  property int tick: 0                 // bumped every 30 s while open so "now/next" follows the clock
  readonly property var stageItem: ui.item   // the live stage (null while closed) - harness/tests
  property string playState: ""        // "", "loading", "playing", "failed" (also read by tests)

  readonly property var shown: {
    var q = query.trim().toLowerCase()
    return channels.filter(function (ch) {
      if (group === "★") return favs.indexOf(ch.id) >= 0
      if (group && ch.group !== group) return false
      return !q || ch.name.toLowerCase().indexOf(q) >= 0 || ch.group.toLowerCase().indexOf(q) >= 0
    })
  }
  readonly property var lastChannel: channels.filter(function (ch) { return ch.id === last })[0] || null

  function nowNext(id, _t) {
    var g = guide[id]; if (!g) return null
    var now = Date.now() / 1000, cur = null, nxt = null
    for (var i = 0; i < g.length; i++) { if (g[i][0] <= now && g[i][1] > now) cur = g[i]; else if (g[i][0] > now && !nxt) nxt = g[i] }
    return { now: cur, next: nxt }
  }
  function hhmm(ts) { var d = new Date(ts * 1000); return ("0" + d.getHours()).slice(-2) + ":" + ("0" + d.getMinutes()).slice(-2) }
  function ageText() {
    if (tvAge < 0) return "no channel list yet"
    var m = Math.floor(tvAge / 60)
    return "list updated " + (m < 60 ? m + " min" : Math.floor(m / 60) + " h") + " ago"
  }

  // ---- data (cache only; never the network unless Update is pressed)
  function reload() { data.run(["sd-tv", "data"]) }
  function update() {
    if (refresher.busy) return
    note = "Updating channel list…"
    refresher.run(["sd-tv", "refresh", "--force"])
  }
  Cmd { id: data; root: c.root; tag: "tv-data"
    onDone: function (d, ok) {
      if (!ok || !d) { c.note = "Could not read the channel list (see log)"; return }
      c.channels = d.channels || []; c.groups = d.groups || []; c.guide = d.guide || ({})
      c.favs = d.favorites || []; c.last = d.last || ""; c.haveCache = d.have_tv === true; c.tvAge = d.tv_age === null ? -1 : d.tv_age
      c.root.log("tv: " + c.channels.length + " channels, " + c.groups.length + " groups, guide for " + Object.keys(c.guide).length)
    } }
  Cmd { id: refresher; root: c.root; tag: "tv-refresh"
    onDone: function (d, ok) {
      var t = ok && d ? d.tv : null
      c.note = t && t.status !== "failed" ? "" : "Update failed" + (t && t.error ? " (" + t.error + ")" : "") + " — the store isn't publishing the list right now"
      c.reload()
    } }

  onOpenChanged: {
    root.log("tv card " + (open ? "open" : "closed"))
    if (open) { problem = ""; note = ""; reload(); if (autoRefresh) update() }
    else {
      if (current) saveLast()
      current = null; playState = ""; trying = false; failPending = false; showGuide = false; full = false; query = ""
    }
  }

  // ---- playback (the MediaPlayer lives inside the Loader, so it exists only while open)
  function play(ch) {
    if (!ch || !open) return
    current = ch; srcIdx = 0; problem = ""; startSource()
  }
  function startSource() {
    if (!current || !stageItem) return
    var u = current.urls[srcIdx]
    root.log("tv play " + current.id + " source " + (srcIdx + 1) + "/" + current.urls.length)
    playState = "loading"; trying = true; failPending = false
    stageItem.player.source = ""; stageItem.player.source = u; stageItem.player.play()
  }
  function failed(why) {
    if (!current || failPending || playState === "failed") return
    failPending = true; trying = false
    root.log("tv source " + (srcIdx + 1) + "/" + current.urls.length + " of " + current.id + " failed: " + why)
    advance.restart()
  }
  Timer { id: advance; interval: 200
    onTriggered: {
      c.failPending = false
      if (!c.current) return
      if (c.srcIdx + 1 < c.current.urls.length) { c.srcIdx++; c.startSource() }
      else {
        c.playState = "failed"
        if (stageItem) stageItem.player.stop()
        c.problem = "No signal on " + c.current.name + ". Use ↑ / ↓ or pick another channel."
      }
    } }
  function step(d) {
    var l = shown; if (!l.length) return
    var i = -1
    for (var k = 0; k < l.length; k++) if (current && l[k].id === current.id) i = k
    play(l[i < 0 ? (d > 0 ? 0 : l.length - 1) : (i + d + l.length) % l.length])
  }
  function stopPlay() { current = null; playState = ""; trying = false; failPending = false; problem = ""; if (stageItem) stageItem.player.stop() }
  function saveLast() { if (current && current.id !== last) { last = current.id; root.settingsCmd(["set", "tv_last", JSON.stringify(current.id)]) } }
  function toggleFav(id) {
    var f = favs.slice(), i = f.indexOf(id); if (i >= 0) f.splice(i, 1); else f.push(id)
    favs = f; root.settingsCmd(["set", "tv_favorites", JSON.stringify(f)])
  }
  function setSize(s) { size = s; full = false; baseW = s === "s" ? 720 : s === "m" ? 1000 : 1280; baseH = s === "s" ? 420 : s === "m" ? 600 : 720 }
  function monogramColor(name) { var h = 0; for (var i = 0; i < name.length; i++) h = (h * 31 + name.charCodeAt(i)) % 360; return Qt.hsla(h / 360, 0.45, 0.32, 1) }

  Timer { interval: 30000; repeat: true; running: c.open; onTriggered: c.tick++ }
  Timer { interval: 20000; running: c.open && c.trying; onTriggered: c.failed("no data after 20 s") }

  // header controls (sit in the chrome's title row, left of the close button)
  Row { anchors { right: parent.right; top: parent.top; topMargin: -42; rightMargin: 36 } spacing: 4
    Pill { height: 22; label: refresher.busy ? Tr.t("Updating…") : Tr.t("↻ Update"); onClicked: c.update() }
    Pill { height: 22; label: "S"; accent: c.size === "s" && !c.full; onClicked: c.setSize("s") }
    Pill { height: 22; label: "M"; accent: c.size === "m" && !c.full; onClicked: c.setSize("m") }
    Pill { height: 22; label: "L"; accent: c.size === "l" && !c.full; onClicked: c.setSize("l") }
    Pill { height: 22; label: c.full ? Tr.t("⤡ Exit full") : Tr.t("⤢ Full"); accent: c.full; onClicked: c.full = !c.full }
  }

  Loader {
    id: ui
    anchors.fill: parent
    active: c.open
    sourceComponent: Item {
      id: stage
      property alias player: player
      property alias searchBox: q
      focus: true
      Component.onCompleted: forceActiveFocus()
      Keys.onPressed: function (e) {
        if (e.key === Qt.Key_Escape) { if (c.full) c.full = false; else c.open = false }
        else if (e.key === Qt.Key_Up) c.step(-1)
        else if (e.key === Qt.Key_Down) c.step(1)
        else if (e.key === Qt.Key_M) c.muted = !c.muted
        else if (e.key === Qt.Key_F) c.full = !c.full
        else if (e.key === Qt.Key_G) c.showGuide = !c.showGuide
        else return
        e.accepted = true
      }

      MediaPlayer {
        id: player
        videoOutput: video
        audioOutput: AudioOutput { volume: c.muted ? 0 : 1 }
        onErrorOccurred: function (error, errorString) { c.failed("player error: " + errorString) }
        onMediaStatusChanged: {
          if (mediaStatus === MediaPlayer.InvalidMedia) c.failed("invalid media")
          else if (mediaStatus === MediaPlayer.BufferedMedia && c.current) { c.trying = false; c.playState = "playing"; c.problem = "" }
        }
      }

      // ---- channel list
      Rectangle {
        id: side
        visible: !c.full
        width: 270; anchors { top: parent.top; bottom: parent.bottom; left: parent.left }
        radius: 12; color: "#14ffffff"
        Column {
          anchors.fill: parent; anchors.margins: 10; spacing: 8
          Rectangle {
            width: parent.width; height: 30; radius: 15; color: "#1fffffff"
            TextInput { id: q; anchors { fill: parent; leftMargin: 14; rightMargin: 14 } verticalAlignment: TextInput.AlignVCenter
              color: "#ffffff"; font.pixelSize: 13; clip: true; selectByMouse: true
              onTextChanged: c.query = text
              Keys.onEscapePressed: { if (text !== "") text = ""; stage.forceActiveFocus() }
              Keys.onReturnPressed: if (c.shown.length) c.play(c.shown[0])
              Text { visible: !q.text; anchors.verticalCenter: parent.verticalCenter; text: Tr.t("⌕  Search channels"); color: "#73ffffff"; font.pixelSize: 13 } }
          }
          Flow {
            width: parent.width; spacing: 5
            Repeater {
              model: [{ id: "", name: "All" }, { id: "★", name: "★ Favorites" }].concat(c.groups.filter(function (g) { return g.featured }))
              delegate: Rectangle {
                required property var modelData
                readonly property bool on: c.group === modelData.id
                height: 24; width: gt.implicitWidth + 16; radius: 12
                color: on ? "#4CC2FF" : gm.containsMouse ? "#29ffffff" : "#12ffffff"
                Text { textFormat: Text.PlainText; id: gt; anchors.centerIn: parent; text: modelData.name; color: parent.on ? "#10131c" : "#ffffff"; font.pixelSize: 11 }
                MouseArea { id: gm; anchors.fill: parent; hoverEnabled: true; onClicked: c.group = modelData.id }
              }
            }
          }
          ListView {
            id: list
            width: parent.width; height: parent.height - y - foot.height - 8
            clip: true; spacing: 2
            model: c.shown
            boundsBehavior: Flickable.StopAtBounds
            delegate: Rectangle {
              required property var modelData
              readonly property bool cur: c.current !== null && c.current.id === modelData.id
              readonly property var nn: c.nowNext(modelData.id, c.tick)
              width: list.width; height: 46; radius: 10
              color: cur ? "#d94CC2FF" : cm.containsMouse ? "#1affffff" : "transparent"
              Rectangle { x: 6; anchors.verticalCenter: parent.verticalCenter; width: 34; height: 34; radius: 8; color: c.monogramColor(modelData.name)
                Text { textFormat: Text.PlainText; anchors.centerIn: parent; text: modelData.name.slice(0, 2).toUpperCase(); color: "#ffffff"; font.pixelSize: 12; font.bold: true } }
              Column {
                x: 48; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 48 - 30
                Text { textFormat: Text.PlainText; width: parent.width; text: modelData.name; elide: Text.ElideRight; color: cur ? "#10131c" : "#ffffff"; font.pixelSize: 13; font.weight: cur ? Font.DemiBold : Font.Normal }
                Text { width: parent.width; elide: Text.ElideRight; font.pixelSize: 11; color: cur ? "#aa10131c" : "#a6ffffff"
                  text: nn && nn.now ? "▶ " + nn.now[2] : modelData.group }
              }
              MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; onClicked: c.play(modelData) }
              Text {
                anchors.right: parent.right; anchors.rightMargin: 9; anchors.verticalCenter: parent.verticalCenter
                text: c.favs.indexOf(modelData.id) >= 0 ? "★" : "☆"; font.pixelSize: 16; color: cur ? "#10131c" : "#99ffffff"
                MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: c.toggleFav(modelData.id) }
              }
            }
            // empty states
            Column {
              anchors.centerIn: parent; width: parent.width - 20; spacing: 8
              visible: c.shown.length === 0
              Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; color: "#b3ffffff"; font.pixelSize: 12
                text: !c.haveCache ? Tr.t("No channel list on this computer yet.") : c.group === "★" ? Tr.t("No favorites yet — tap ☆ on a channel.") : Tr.t("No channels match.") }
              Pill { visible: !c.haveCache; anchors.horizontalCenter: parent.horizontalCenter; accent: true; label: refresher.busy ? Tr.t("Downloading…") : Tr.t("Download channel list"); onClicked: c.update() }
            }
          }
          Text { id: foot; width: parent.width; elide: Text.ElideRight; color: "#73ffffff"; font.pixelSize: 11
            text: c.channels.length ? c.shown.length + " of " + c.channels.length + " channels · " + c.ageText() : c.ageText() }
        }
      }

      // ---- picture
      Rectangle {
        id: screenBox
        anchors { left: c.full ? parent.left : side.right; leftMargin: c.full ? 0 : 10; right: parent.right; top: parent.top; bottom: parent.bottom }
        radius: 12; color: "#000000"; clip: true
        VideoOutput { id: video; anchors.fill: parent; fillMode: VideoOutput.PreserveAspectFit }
        MouseArea { anchors.fill: parent; onDoubleClicked: c.full = !c.full }

        // idle: nothing plays until the user asks
        Column {
          anchors.centerIn: parent; spacing: 10; visible: c.current === null && !c.showGuide
          Text { anchors.horizontalCenter: parent.horizontalCenter; text: "📺"; font.pixelSize: 46 }
          Text { anchors.horizontalCenter: parent.horizontalCenter; color: "#d9ffffff"; font.pixelSize: 14
            text: c.channels.length ? Tr.t("Pick a channel to start watching") : Tr.t("Live TV — free public channels") }
          Pill { visible: c.lastChannel !== null; anchors.horizontalCenter: parent.horizontalCenter; accent: true
            label: c.lastChannel ? "▶  Resume " + c.lastChannel.name : ""; onClicked: c.play(c.lastChannel) }
          Pill { visible: c.lastChannel === null && c.channels.length > 0; anchors.horizontalCenter: parent.horizontalCenter; accent: true
            label: Tr.t("▶  Play ") + (c.channels.length ? c.channels[0].name : ""); onClicked: c.play(c.channels[0]) }
          Text { visible: c.note !== ""; anchors.horizontalCenter: parent.horizontalCenter; width: Math.min(360, screenBox.width - 40); horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap; color: "#ffb4b4"; font.pixelSize: 12; text: c.note }
        }

        // loading / failure message (never a bare black box)
        Rectangle {
          anchors.centerIn: parent
          visible: c.current !== null && (c.problem !== "" || c.playState === "loading")
          width: Math.min(screenBox.width - 40, pm.implicitWidth + 34); height: pm.implicitHeight + 24; radius: 12
          color: c.problem !== "" ? "#e63a1c1c" : "#d91a1c26"; border.color: "#33ffffff"
          Text { id: pm; anchors.centerIn: parent; width: parent.width - 30; wrapMode: Text.Wrap; horizontalAlignment: Text.AlignHCenter; color: "#ffffff"; font.pixelSize: 13
            text: c.problem !== "" ? c.problem : (c.current && c.srcIdx > 0 ? "Trying backup feed " + (c.srcIdx + 1) + "…" : Tr.t("Tuning…")) }
        }

        // what's on
        Rectangle {
          visible: c.showGuide
          anchors { left: parent.left; right: parent.right; bottom: controls.top; margins: 8 }
          height: Math.min(parent.height - 100, 300); radius: 10; color: "#f2161821"; border.color: "#33ffffff"
          ListView {
            id: gl
            anchors.fill: parent; anchors.margins: 10; clip: true; spacing: 4
            model: c.shown.filter(function (ch) { return !!c.guide[ch.id] })
            header: Text { text: Tr.t("What's on"); color: "#ffffff"; font.pixelSize: 14; font.weight: Font.DemiBold; bottomPadding: 8 }
            delegate: Row {
              required property var modelData
              readonly property var nn: c.nowNext(modelData.id, c.tick)
              readonly property real rest: gl.width - 150 - 12
              spacing: 6
              Rectangle { width: 150; height: 28; radius: 7; color: "#1affffff"
                Text { textFormat: Text.PlainText; anchors.fill: parent; anchors.margins: 7; text: modelData.name; elide: Text.ElideRight; color: "#ffffff"; font.pixelSize: 12; verticalAlignment: Text.AlignVCenter } }
              Rectangle { width: parent.rest * 0.55; height: 28; radius: 7; color: nowm.containsMouse ? "#734CC2FF" : "#404CC2FF"
                Text { anchors.fill: parent; anchors.margins: 7; elide: Text.ElideRight; color: "#ffffff"; font.pixelSize: 12; verticalAlignment: Text.AlignVCenter
                  text: nn && nn.now ? "Now  " + c.hhmm(nn.now[0]) + "  " + nn.now[2] : "—" }
                MouseArea { id: nowm; anchors.fill: parent; hoverEnabled: true; onClicked: c.play(modelData) } }
              Rectangle { width: parent.rest * 0.45; height: 28; radius: 7; color: "#0fffffff"
                Text { anchors.fill: parent; anchors.margins: 7; elide: Text.ElideRight; color: "#bfffffff"; font.pixelSize: 12; verticalAlignment: Text.AlignVCenter
                  text: nn && nn.next ? "Next  " + c.hhmm(nn.next[0]) + "  " + nn.next[2] : "" } }
            }
          }
        }

        // remote
        Rectangle {
          id: controls
          anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
          height: 58; color: "#cc10131c"
          Column {
            anchors { left: parent.left; leftMargin: 14; right: remote.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
            readonly property var nn: c.current ? c.nowNext(c.current.id, c.tick) : null
            Text { textFormat: Text.PlainText; width: parent.width; text: c.current ? c.current.name : Tr.t("Live TV"); color: "#ffffff"; font.pixelSize: 14; font.weight: Font.DemiBold; elide: Text.ElideRight }
            Text { width: parent.width; elide: Text.ElideRight; color: "#b3ffffff"; font.pixelSize: 12
              text: parent.nn && parent.nn.now ? "▶ " + parent.nn.now[2] + "  ·  " + c.hhmm(parent.nn.now[0]) + "–" + c.hhmm(parent.nn.now[1])
                    : (c.current ? c.current.group : "↑ ↓ channel   M mute   F full   G what's on") }
          }
          Row {
            id: remote
            anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter } spacing: 6
            Repeater {
              model: [{ k: "up", s: "⏶" }, { k: "down", s: "⏷" }, { k: "stop", s: "⏹" }, { k: "mute", s: c.muted ? "🔇" : "🔊" }, { k: "guide", s: "▤" }]
              delegate: Rectangle {
                required property var modelData
                width: 38; height: 38; radius: 10
                color: rbm.containsMouse ? "#38ffffff" : "#1affffff"
                Text { textFormat: Text.PlainText; anchors.centerIn: parent; text: modelData.s; color: "#ffffff"; font.pixelSize: 16 }
                MouseArea { id: rbm; anchors.fill: parent; hoverEnabled: true
                  onClicked: { switch (modelData.k) { case "up": c.step(-1); break; case "down": c.step(1); break; case "stop": c.stopPlay(); break
                    case "mute": c.muted = !c.muted; break; case "guide": c.showGuide = !c.showGuide; break } } }
              }
            }
          }
        }
      }

      // drag-resize grip (top-left corner: the card is bottom-centred, so growing up/left tracks the pointer)
      MouseArea {
        visible: !c.full
        x: -8; y: -8; width: 22; height: 22; z: 10; hoverEnabled: true; cursorShape: Qt.SizeFDiagCursor
        property real px: 0; property real py: 0
        onPressed: function (m) { px = m.x; py = m.y }
        onPositionChanged: function (m) {
          if (!pressed) return
          c.baseW = Math.max(640, Math.min(c.sw - 24, c.baseW - 2 * Math.round(m.x - px)))
          c.baseH = Math.max(380, Math.min(c.sh - 140, c.baseH - Math.round(m.y - py)))
        }
        Text { anchors.centerIn: parent; text: "◤"; color: parent.containsMouse || parent.pressed ? "#4CC2FF" : "#59ffffff"; font.pixelSize: 11 }
      }
    }
  }
}
