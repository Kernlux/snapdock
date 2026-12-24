// Launchpad: all apps in a grid, opens instantly (<1s), lazy icon loading (no
// grab storm - icons load async at a capped sourceSize only as cells appear).
import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
  id: win
  required property var root
  property bool open: false
  property string query: ""
  property var apps: []
  // search (Phase 4): sd-search all -> sections; mode says which engine answered
  property var rows: []            // flat: {head:true,title} | {item, section}
  property string mode: ""         // "local" | "ai"
  property string modeWhy: ""
  property string pending: ""
  property string lastQ: ""
  readonly property bool searching: query.trim().length >= 2
  property int resultCount: 0
  readonly property int gridCols: grid.cols
  readonly property real gridHeight: grid.height

  visible: open
  screen: Where.screen()
  anchors { top: true; bottom: true; left: true; right: true }
  margins { top: 0; bottom: 0; left: 0; right: 0 }
  exclusionMode: ExclusionMode.Ignore
  color: "transparent"
  WlrLayershell.layer: WlrLayer.Top
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

  onOpenChanged: {
    if (open) {
      // Always open showing everything. A query left behind from the last time
      // (a stray keystroke, or a search that was never cleared) used to filter
      // the whole grid down to nothing, so the launcher looked empty and apps
      // seemed to have disappeared.
      query = ""; rows = []; mode = ""; resultCount = 0; pending = ""; lastQ = ""
      refresh(); searchField.forceActiveFocus()
    } else {
      if (query !== "") { query = ""; rows = [] }   // nothing stale survives a close either
      // Drop the tile model too: 60+ icon textures are held for as long as the delegates exist,
      // and that is most of what made the dock's memory climb every time the grid was opened.
      apps = []
      ctxl.hide()
    }
  }

  // (no QML Shortcut here: its destructor segfaulted inside Qt (QShortcutMap::removeShortcut) when the dock was stopped. The search
  //  field has focus whenever the panel is open and handles Escape itself, below.)
  function focusSearch() { searchField.forceActiveFocus() }

  Connections { target: DesktopEntries.applications; function onValuesChanged() { if (win.open) win.refresh() } }

  function refresh() {
    var all = DesktopEntries.applications.values, out = []
    var q = query.toLowerCase().trim()
    for (var i = 0; i < all.length; i++) {
      var e = all[i]
      if (e.noDisplay) continue
      if (q && (e.name + " " + (e.genericName || "") + " " + (e.keywords || "") + " " + e.id).toLowerCase().indexOf(q) < 0) continue
      out.push(e)
    }
    out.sort(function(a, b) { return a.name.toLowerCase() < b.name.toLowerCase() ? -1 : 1 })
    apps = out
  }
  Timer { id: deb; interval: 200; onTriggered: win.runSearch() }
  Cmd { id: sc; root: win.root; tag: "search"
    onDone: function(d, ok) {
      if (win.pending !== win.lastQ) { win.runSearch(); return }
      if (!ok || !d) { win.rows = []; win.mode = "error"; win.modeWhy = "search failed - see log"; return }
      var out = [], n = 0, names = { apps: "Apps", actions: "Actions", files: "Files", pictures: "Pictures", documents: "Documents", sessions: "AI sessions" }
      var order = ["apps", "actions", "pictures", "documents", "files", "sessions"]
      for (var i = 0; i < order.length; i++) {
        var arr = (d.sections && d.sections[order[i]]) || []
        if (!arr.length) continue
        out.push({ head: true, title: names[order[i]] })
        for (var j = 0; j < arr.length; j++) { out.push({ head: false, item: arr[j], section: order[i] }); n++ }
      }
      win.rows = out; win.resultCount = n
      win.mode = (d.intent && d.intent.mode) || "local"
      win.modeWhy = (d.intent && d.intent.why) || ""
    } }
  Cmd { id: hitCmd; root: win.root; tag: "search-hit"; wantJson: false }

  // ---- optional voice search ----
  // Visible only when the hardware passes sd-hw AND the user switched "Voice search" on AND the engine + model are present.
  // Hold the button to talk, let go to search. Nothing is loaded or running until then; every failure is logged and the
  // button hides itself (the dock and the search box carry on).
  property bool voiceOn: false            // Settings switch (voice = true)
  property bool voiceReady: false         // sd-voice status said the mic button should show
  property var voiceSt: null              // the whole sd-voice status (engine, provider, prompt)
  property bool listening: false
  property string voiceMsg: ""
  // The button shows when the user switched voice on AND sd-voice says a press has something sensible to do. A weak computer
  // (voiceOk false) is no longer a dead end: it is offered the cloud, and only the user's own Yes + key can turn that on.
  readonly property bool micShown: voiceOn && voiceReady && !(voiceSt && voiceSt.needs_choice)
  readonly property string micWhere: voiceSt && voiceSt.active === "cloud" ? "Listening… your voice is sent to " + voiceSt.who + " when you let go. Esc cancels." : "Listening… on this computer. Esc cancels."
  Cmd { id: vStatus; root: win.root; tag: "voice-status"
    onDone: function(d, ok) { win.voiceSt = ok ? d : null; win.voiceReady = ok && d && d.mic === true
      if (ok && d && win.voiceOn) win.voiceMsg = (!d.mic && !d.needs_choice) ? (d.why_not || (d.missing && d.missing.length ? d.missing[0] : "")) : (d.mic && d.active === "none" ? d.why_not : "") } }
  Cmd { id: vListen; root: win.root; tag: "voice"
    onDone: function(d, ok) {
      win.listening = false
      if (ok && d && d.ok && d.text && d.text.length) { win.query = d.text; searchField.text = d.text; win.voiceMsg = "" }
      else if (d && d.cancelled) { win.voiceMsg = "Cancelled. Nothing was kept and nothing was sent." }
      else { win.voiceMsg = (d && d.error) ? d.error : "I could not hear that."; if (!ok || (d && d.error && d.error.indexOf("not ready") >= 0)) win.checkVoice() }
    } }
  Cmd { id: vCancel; root: win.root; tag: "voice-cancel"; wantJson: false }
  Cmd { id: vStop; root: win.root; tag: "voice-stop"; wantJson: false }
  function micDown() { if (!micShown || listening) return; voiceMsg = ""; listening = vListen.run(["sd-voice", "listen", "10"]) }
  function micUp() { if (listening) vStop.run(["sd-voice", "stop"]) }
  function micCancel() { if (listening) { vCancel.run(["sd-voice", "cancel"]); return true } return false }
  function checkVoice() { voiceOn = root.settingsRaw && root.settingsRaw.voice === true; if (voiceOn) vStatus.run(["sd-voice", "status"]); else { voiceReady = false; voiceSt = null } }
  Connections { target: win; function onOpenChanged() { if (win.open) win.checkVoice() } }
  function onQuery() { if (searching) { pending = query.trim(); deb.restart() } else { rows = []; mode = ""; resultCount = 0; refresh() } }
  function runSearch() {
    var q = pending.replace(/^-+/, "")
    if (!q.length) return
    if (sc.busy) return
    lastQ = pending
    sc.run(["sd-search", "all", "--limit", "6", q])
  }
  // Every launch goes through sd-launch: it starts a transient systemd unit, so the app gets its
  // own memory budget instead of sharing the dock's (which is capped, and used to take the app
  // down with it).
  function launchId(id) { Quickshell.execDetached([root.binDir + "/sd-launch", String(id)]); win.open = false }
  function openResult(r) {
    var it = r.item
    hitCmd.run(["sd-search", "hit", String(it.id)])
    if (r.section === "apps") { launchId(it.id); return }
    if (r.section === "actions") {
      var x = it.exec || []
      if (x[1] === "card" && x[2]) { win.open = false; root.openCard(x[2]); return }
      if (x[1] === "launch" && x[2]) { launchId(x[2]); return }
      root.log("search: unsupported action " + JSON.stringify(x)); return
    }
    if (r.section === "sessions") { root.sayToast("AI session: " + it.title); return }
    Quickshell.execDetached([root.binDir + "/sd-launch", "--path", String(it.path)]); win.open = false
  }
  function launch(e) { launchId(e.id) }

  Rectangle {
    anchors.fill: parent
    color: "#f010141c"
    MouseArea { anchors.fill: parent; onClicked: win.open = false }      // the dark area: a click closes All apps
    Column {
      id: pageCol
      anchors { fill: parent; margins: 32 }
      spacing: 16
      Row {
        width: parent.width; height: 44; spacing: 12
        Rectangle {
          width: Math.min(640, parent.width - 120); height: 44; radius: 22
          color: "#cc1c1f2b"; border.color: "#33ffffff"; border.width: 1
          TextInput {
            id: searchField
            anchors { fill: parent; leftMargin: 18; rightMargin: 18 }
            verticalAlignment: TextInput.AlignVCenter
            color: "#ffffff"; font.pixelSize: 16
            text: win.query
            onTextChanged: { win.query = text; win.onQuery() }
            Keys.onEscapePressed: { if (win.micCancel()) return; if (text.length > 0) text = ""; else win.open = false }
            Text { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; color: "#66ffffff"; font.pixelSize: 16; text: Tr.t("Search apps, files, pictures, documents, AI sessions…"); visible: searchField.text === "" }
          }
        }
        Rectangle {   // not set up yet: one click turns voice search on and says what is missing
          visible: !win.micShown && !win.listening
          width: 44; height: 44; radius: 22; opacity: 0.8
          color: setupMa.containsMouse ? "#33ffffff" : "#14ffffff"; border.color: "#33ffffff"; border.width: 1
          Text { anchors.centerIn: parent; text: "🎙"; color: "#ffffff"; font.pixelSize: 18 }
          MouseArea { id: setupMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onClicked: { if (!win.voiceOn) win.root.settingsCmd(["set", "voice", "true"]); win.voiceOn = true; win.checkVoice()
              win.voiceMsg = "Voice search is switched on. " + (win.voiceSt && win.voiceSt.why_not ? win.voiceSt.why_not + "." : "Checking this computer...") + " You can also just type." } }
        }
        Rectangle {   // hold to talk
          visible: win.micShown
          width: 44; height: 44; radius: 22
          color: win.listening ? "#e8343a" : (micMa.containsMouse ? "#33ffffff" : "#1fffffff"); border.color: "#33ffffff"; border.width: 1
          Text { textFormat: Text.PlainText; anchors.centerIn: parent; text: win.listening ? "●" : "🎙"; color: "#ffffff"; font.pixelSize: 18 }
          MouseArea { id: micMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onPressed: win.micDown(); onReleased: win.micUp() }
        }
        MenuBtn { width: 44; height: 44; sym: "✕"; onClicked: win.open = false }
      }
      VoiceChoice { width: parent.width; root: win.root; st: win.voiceSt; onAnswered: win.checkVoice() }
      Row { visible: win.listening; spacing: 8   // the live indicator: always says where the sound is going while the microphone is open
        Rectangle { width: 10; height: 10; radius: 5; color: "#e8343a"; anchors.verticalCenter: parent.verticalCenter
          SequentialAnimation on opacity { running: win.listening && !win.root.lite; loops: Animation.Infinite; NumberAnimation { to: 0.3; duration: 500 } NumberAnimation { to: 1; duration: 500 } } }
        Text { textFormat: Text.PlainText; color: win.voiceSt && win.voiceSt.active === "cloud" ? "#ffb347" : "#9fe3a8"; font.pixelSize: 12; font.weight: Font.DemiBold; text: win.micWhere } }
      Text { textFormat: Text.PlainText; visible: win.voiceMsg !== "" && win.voiceOn && !win.listening; color: "#ffb347"; font.pixelSize: 12; text: win.voiceMsg }
      Text { visible: win.searching && win.mode !== ""; color: "#99ffffff"; font.pixelSize: 12
        text: win.resultCount + " results  ·  mode: " + win.mode + (win.mode === "ai" ? "" : "  (" + win.modeWhy + ")") }
      ListView {
        id: results
        visible: win.searching
        width: parent.width; height: parent.height - 84
        clip: true; spacing: 2
        model: win.rows
        delegate: Item {
          required property var modelData
          width: results.width; height: modelData.head ? 28 : 40
          Text { visible: modelData.head; anchors { left: parent.left; bottom: parent.bottom; leftMargin: 6 }
            text: modelData.title; color: "#4CC2FF"; font { pixelSize: 12; bold: true } }
          Rectangle { visible: !modelData.head; anchors.fill: parent; radius: 10; color: rm.containsMouse ? "#22303f54" : "transparent"
            Column { anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 12; rightMargin: 12 }
              Text { textFormat: Text.PlainText; width: parent.width; elide: Text.ElideRight; color: "#fff"; font.pixelSize: 14; text: modelData.head ? "" : modelData.item.title }
              Text { textFormat: Text.PlainText; width: parent.width; elide: Text.ElideMiddle; color: "#80ffffff"; font.pixelSize: 11; text: modelData.head ? "" : (modelData.item.subtitle || "") } }
            MouseArea { id: rm; anchors.fill: parent; hoverEnabled: true; onClicked: win.openResult(modelData) } }
        }
      }
      Text { textFormat: Text.PlainText; visible: win.searching && win.mode !== "" && win.resultCount === 0; color: "#99ffffff"; font.pixelSize: 14; text: "Nothing found for \"" + win.query.trim() + "\"" }
      GridView {
        id: grid
        visible: !win.searching
        width: parent.width; height: parent.height - 60
        clip: true
        readonly property int cols: Math.max(4, Math.min(12, Math.floor(width / 150)))
        cellWidth: Math.floor(width / cols); cellHeight: Math.round(cellWidth * 1.08)
        readonly property int iconPx: Math.max(56, Math.min(112, Math.round(cellWidth * 0.52)))
        model: win.apps
        delegate: Item {
          required property var modelData
          width: grid.cellWidth; height: grid.cellHeight
          property bool hover: false
          Column {
            anchors.centerIn: parent; spacing: 6
            Image {
              anchors.horizontalCenter: parent.horizontalCenter
              width: grid.iconPx; height: grid.iconPx
              source: modelData.icon ? (["com.omarchystore.Store", "omarchy-store", "omarchy-store-desktop"].indexOf(modelData.icon) >= 0 ? Qt.resolvedUrl("icons/omarchy-store@128.png") : Quickshell.iconPath(modelData.icon, true)) : ""
              sourceSize: Qt.size(128, 128)
              asynchronous: true; cache: true; smooth: true
              onStatusChanged: if (status === Image.Error) source = Qt.resolvedUrl("icons/app@64.png")
            }
            Text {
              width: grid.cellWidth - 14; horizontalAlignment: Text.AlignHCenter
              elide: Text.ElideRight; maximumLineCount: 2; wrapMode: Text.WordWrap
              color: "#ffffff"; font.pixelSize: Math.max(12, Math.min(15, Math.round(grid.cellWidth * 0.1)))
              text: modelData.name
            }
          }
          Rectangle { anchors.fill: parent; radius: 14; color: hover ? "#22303f54" : "transparent" }
          MouseArea { anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton; onEntered: hover = true; onExited: hover = false
            onClicked: function(m) {
              if (m.button !== Qt.RightButton) { win.launch(modelData); return }
              var pos = mapToItem(ctxl, m.x, m.y), id = modelData.id
              ctxl.show(pos.x, pos.y, modelData.name, [
                { label: Tr.t("Open"), run: function() { win.launch(modelData) } },
                { label: Tr.t("Pin to the dock"), run: function() { win.root.settingsCmd(["pin", id]); win.open = false } },
                { label: Tr.t("Unpin from the dock"), run: function() { win.root.settingsCmd(["unpin", id]) } }
              ])
            } }
        }
      }
    }
  }
  CtxMenu { id: ctxl; anchors.fill: parent }
}
