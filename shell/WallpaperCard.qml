// Wallpapers card (ported from the 3.5.7 widget): thumbnail grid of the current Omarchy theme's pictures
// plus your own, current one ticked, click = use it, Next / Random / Add image…, optional slideshow.
// Backend: bin/sd-widgets (wallpapers | thumbs | wallpaper set|next|random|add).
// Settings (read from settings.json, written through root.settingsCmd -> sd-settings):
//   wallpaper.slideshow (bool), wallpaper.interval (minutes).
// Cost: the list call is cheap (no thumbnails). Thumbnails are made lazily by ONE niced `sd-widgets thumbs`
// process, only while the card is open and only for pictures that have none yet; the GridView only builds
// the delegates that are on screen. The only timer is the slideshow one, and it runs only while the slideshow is on.
import QtQuick
import Quickshell
import Quickshell.Io

Card {
  id: wc
  required property var root
  title: Tr.t("Wallpapers"); cw: 470; ch: 560

  property bool slideshow: false
  property int interval: 15
  property string msg: ""
  property bool msgBad: false
  property string curName: ""
  property bool firstScroll: true

  onOpenChanged: {
    if (open) { msg = ""; firstScroll = true; reloadSoon.restart() }
    else { thumbProc.running = false }
  }

  // ---------------------------------------------------------------- settings (read-only here)
  FileView {
    id: sf
    path: wc.root.cfgDir + "/settings.json"
    watchChanges: true
    onFileChanged: reload()
    onLoaded: {
      try {
        var d = JSON.parse(text())
        wc.slideshow = d["wallpaper.slideshow"] === true
        var n = Number(d["wallpaper.interval"])
        wc.interval = n > 0 ? n : 15
      } catch (e) { wc.root.log("wallpaper: settings parse error: " + e) }
    }
    onLoadFailed: function(err) { wc.root.log("wallpaper: settings not loaded (" + err + "), using defaults") }
  }
  function setS(k, v) {
    if (k === "wallpaper.slideshow") slideshow = v
    if (k === "wallpaper.interval") interval = v
    root.settingsCmd(["set", k, JSON.stringify(v)])
  }

  // ---------------------------------------------------------------- backend
  ListModel { id: pics }
  Cmd { id: lister; root: wc.root; tag: "wall-list"
    onDone: function(data, ok) { if (ok && Array.isArray(data)) wc.applyList(data); else wc.say("Could not read the picture list (see the dock log)", true) } }
  Cmd { id: actor; root: wc.root; tag: "wall-act"
    onDone: function(data, ok) { if (ok && data && data.ok) wc.say("", false); else wc.say("That did not work (see the dock log)", true); if (wc.open) reloadSoon.restart() } }
  Cmd { id: adder; root: wc.root; tag: "wall-add"
    onDone: function(data, ok) {
      if (ok && data && data.ok) { wc.say("Added and in use", false); pathField.text = "" }
      else wc.say("Could not add that picture (see the dock log)", true)
      if (wc.open) reloadSoon.restart() } }
  Timer { id: reloadSoon; interval: 60; onTriggered: { if (lister.busy) reloadSoon.restart(); else lister.run(["sd-widgets", "wallpapers"]) } }

  // thumbnails: one niced process, one JSON line per finished picture, stderr logged
  Process {
    id: thumbProc
    command: [wc.root.binDir ? wc.root.binDir + "/sd-widgets" : "sd-widgets", "thumbs"]
    stdout: SplitParser {
      onRead: function(line) {
        try { var d = JSON.parse(line); wc.gotThumb(d.path, d.thumb) } catch (e) { wc.root.log("wall-thumbs: bad line: " + line) }
      }
    }
    stderr: StdioCollector { onStreamFinished: if (text.length) wc.root.log("wall-thumbs stderr: " + text.trim()) }
    onExited: function(code) { if (code !== 0) wc.root.log("wall-thumbs exit " + code) }
  }

  function say(m, bad) { msg = m; msgBad = bad }
  function menuTest() { var p = pics.count > 0 ? pics.get(0) : { path: "", name: "(none)" }; ctx.show(120, 120, p.name || "picture", wallEntries(p.path || "")) }
  function wallEntries(path) { return [
                  { label: Tr.t("Set as wallpaper"), disabled: path === "", run: function() { act(["set", path]) } },
                  { label: Tr.t("Show in Files"), disabled: path === "", run: function() { Quickshell.execDetached([wc.root.binDir + "/sd-launch", "--path", path.replace(/\/[^\/]*$/, "")]) } },
                  { label: Tr.t("Copy file path"), disabled: path === "", run: function() { Quickshell.execDetached(["wl-copy", path]) } },
                  { sep: true },
                  { label: Tr.t("Next picture"), sub: "›", run: function() { act(["next"]) } },
                  { label: Tr.t("Random picture"), sub: "⤨", run: function() { act(["random"]) } },
                  { label: Tr.t("Add a picture…"), run: function() { act(["add"]) } } ] }
  function act(args) { if (!actor.run(["sd-widgets", "wallpaper"].concat(args))) say("Busy, try again in a moment", true) }
  function gotThumb(path, thumb) {
    for (var i = 0; i < pics.count; i++) if (pics.get(i).path === path) { pics.setProperty(i, "thumbSrc", "file://" + thumb); return }
  }
  function applyList(arr) {
    var same = arr.length === pics.count, i
    for (i = 0; same && i < arr.length; i++) if (pics.get(i).path !== arr[i].path) same = false
    var missing = false
    if (same) {
      for (i = 0; i < arr.length; i++) {
        pics.setProperty(i, "isCur", arr[i].current)
        if (arr[i].ready && pics.get(i).thumbSrc === "") pics.setProperty(i, "thumbSrc", "file://" + arr[i].thumb)
      }
    } else {
      pics.clear()
      for (i = 0; i < arr.length; i++)
        pics.append({ path: arr[i].path, name: arr[i].name, source: arr[i].source, isCur: arr[i].current,
                      thumbSrc: arr[i].ready ? "file://" + arr[i].thumb : "" })
    }
    var cur = -1
    for (i = 0; i < arr.length; i++) { if (arr[i].current) cur = i; if (!arr[i].ready) missing = true }
    curName = cur >= 0 ? arr[cur].name : ""
    if (firstScroll && cur >= 0) { firstScroll = false; grid.positionViewAtIndex(cur, GridView.Contain) }
    if (open && missing && !thumbProc.running) thumbProc.running = true
  }

  // slideshow: ONE timer, runs only while enabled
  Timer {
    running: wc.slideshow
    interval: wc.interval * 60 * 1000; repeat: true
    onTriggered: if (!actor.busy) actor.run(["sd-widgets", "wallpaper", "next"])
  }

  // ---------------------------------------------------------------- UI
  Column {
    anchors.fill: parent; spacing: 10

    Text { width: parent.width; elide: Text.ElideRight; color: "#99ffffff"; font.pixelSize: 12
      text: wc.curName ? "Now showing: " + wc.curName : Tr.t("Pictures from your Omarchy theme and your own") }

    Row { spacing: 6
      Pill { label: Tr.t("All themes ›"); onClicked: wc.root.toggleCard("themes", Where.screenName) }
      Pill { label: Tr.t("Next ›"); accent: true; onClicked: wc.act(["next"]) }
      Pill { label: Tr.t("Random ⤨"); onClicked: wc.act(["random"]) }
      Pill { label: Tr.t("Add image…"); onClicked: { if (!adder.run(["sd-widgets", "wallpaper", "add"])) wc.say("Busy, try again in a moment", true); else wc.say("Choose a picture in the window that opens…", false) } }
    }

    // thumbnails
    GridView {
      id: grid
      x: -4; width: parent.width + 8; height: 292
      clip: true; boundsBehavior: Flickable.StopAtBounds
      cellWidth: Math.floor(width / 3); cellHeight: Math.round(cellWidth * 9 / 16) + 8
      model: pics
      delegate: Item {
        id: cell
        required property string path
        required property string name
        required property string source
        required property bool isCur
        required property string thumbSrc
        width: GridView.view.cellWidth; height: GridView.view.cellHeight
        Rectangle {
          anchors.fill: parent; anchors.margins: 4; radius: 8; clip: true
          color: "#1c1f2b"
          border.width: cell.isCur ? 2 : 1
          border.color: cell.isCur ? "#4CC2FF" : (cm.containsMouse ? "#88ffffff" : "#22ffffff")
          Image {
            anchors.fill: parent; anchors.margins: 2
            source: cell.thumbSrc; asynchronous: true; cache: false
            fillMode: Image.PreserveAspectCrop; sourceSize: Qt.size(320, 180)
            opacity: status === Image.Ready ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 180 } }
          }
          Text { visible: cell.thumbSrc === ""; anchors.centerIn: parent; text: "…"; color: "#55ffffff"; font.pixelSize: 16 }
          Rectangle {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: 18; color: "#99000000"; opacity: cm.containsMouse || cell.isCur ? 1 : 0
            Text { anchors.fill: parent; anchors.leftMargin: 6; anchors.rightMargin: 18; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight
              text: cell.name; color: "#ffffff"; font.pixelSize: 10 }
            Text { visible: cell.source === "mine"; anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter; text: "★"; color: "#ffffff"; font.pixelSize: 10 }
          }
          Rectangle {
            visible: cell.isCur; anchors { top: parent.top; right: parent.right; margins: 5 }
            width: 18; height: 18; radius: 9; color: "#4CC2FF"
            Text { anchors.centerIn: parent; text: "✓"; color: "#0b0e14"; font.pixelSize: 11; font.bold: true }
          }
          MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: function(m) {
              if (m.button === Qt.RightButton) {
                wc.menuAt(cm, m.x, m.y, cell.name, wc.wallEntries(cell.path))
              } else wc.act(["set", cell.path])
            } }
        }
      }
      Text { visible: pics.count === 0; anchors.centerIn: parent; text: lister.busy ? Tr.t("Loading…") : Tr.t("No pictures found yet"); color: "#77ffffff"; font.pixelSize: 12 }
    }

    // add by path
    Row { spacing: 6; width: parent.width
      Rectangle {
        width: parent.width - addBtn.width - 6; height: 28; radius: 8; color: "#1c1f2b"; border.color: pathField.activeFocus ? "#4CC2FF" : "#33ffffff"; border.width: 1
        TextInput { id: pathField; anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8; verticalAlignment: TextInput.AlignVCenter
          color: "#ffffff"; font.pixelSize: 12; clip: true; selectByMouse: true
          onAccepted: addBtn.clicked()
          Text { visible: pathField.text === "" && !pathField.activeFocus; anchors.verticalCenter: parent.verticalCenter; text: Tr.t("…or type the path of a picture"); color: "#55ffffff"; font.pixelSize: 12 } }
      }
      Pill { id: addBtn; label: Tr.t("Add"); onClicked: {
        var p = pathField.text.trim()
        if (p === "") { wc.say("Type a path first", true); return }
        if (!adder.run(["sd-widgets", "wallpaper", "add", p])) wc.say("Busy, try again in a moment", true) } }
    }

    Rectangle { width: parent.width; height: 1; color: "#22ffffff" }

    // slideshow
    Item { width: parent.width; height: 24
      Text { anchors.verticalCenter: parent.verticalCenter; text: Tr.t("Slideshow"); color: "#ffffff"; font.pixelSize: 13 }
      Rectangle { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; width: 38; height: 22; radius: 11
        color: wc.slideshow ? "#4CC2FF" : "#38ffffff"
        Rectangle { width: 18; height: 18; radius: 9; y: 2; x: wc.slideshow ? parent.width - width - 2 : 2; color: "#ffffff"
          Behavior on x { NumberAnimation { duration: 120 } } }
        MouseArea { anchors.fill: parent; onClicked: wc.setS("wallpaper.slideshow", !wc.slideshow) } }
    }
    Flow { visible: wc.slideshow; width: parent.width; spacing: 4
      Text { text: Tr.t("Change every"); color: "#99ffffff"; font.pixelSize: 12; height: 24; verticalAlignment: Text.AlignVCenter; rightPadding: 4 }
      Repeater { model: [{ m: 1, l: "1 min" }, { m: 5, l: "5 min" }, { m: 15, l: "15 min" }, { m: 30, l: "30 min" }, { m: 60, l: "1 hour" }, { m: 1440, l: "Every day" }]
        delegate: Pill { required property var modelData; height: 24; label: modelData.l; accent: wc.interval === modelData.m; onClicked: wc.setS("wallpaper.interval", modelData.m) } }
    }
    Text { visible: wc.msg !== ""; width: parent.width; wrapMode: Text.Wrap; font.pixelSize: 11; color: wc.msgBad ? "#ff8080" : "#99ffffff"; text: wc.msg }
  }
}
