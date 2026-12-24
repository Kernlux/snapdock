// Themes: every theme installed on this computer as a big square picture card in a sideways slider; the one in use is marked.
// Tap a card = Omarchy's own `omarchy-theme-set` (through bin/sd-themes, which only accepts a theme folder it found itself).
// "Pictures" under a card = the theme's own pictures, and a tap on one makes it the picture the theme starts with.
// Nothing is deleted or edited here; every name is shown as plain text. Nothing runs while the card is closed.
import QtQuick

Card {
  id: tc
  required property var root
  title: Tr.t("Themes"); cw: 680; ch: 430

  property var themes: []
  property string current: ""
  property string view: "themes"           // "themes" | "pics"
  property string openId: ""
  property string openName: ""
  property var pics: []
  property string msg: ""
  property bool msgBad: false
  readonly property bool busy: lister.busy || setter.busy || picsCmd.busy || picker.busy

  readonly property var themeCards: themes.map(function(t) {
    return { id: t.id, title: t.name, sub: (t.count > 0 ? t.count + (t.count === 1 ? " picture" : " pictures") : "colours only") + (t.source === "yours" ? "  ·  yours" : ""),
             picture: t.preview, c1: t.bg || "#1b1e2b", c2: t.accent || "#262b3b", marked: t.current === true } })
  readonly property var picCards: pics.map(function(p) { return { id: p.path, title: p.name, sub: p.current ? Tr.t("on your desktop now") : Tr.t("tap to start with this one"), picture: p.path, c1: "#1b1e2b", c2: "#262b3b", marked: p.current === true } })

  onOpenChanged: { if (open) { msg = ""; view = "themes"; lister.run(["sd-themes", "list"]) } }
  function say(m, bad) { msg = m; msgBad = bad === true }

  function applyTheme(id, name) {
    if (busy) { say("One moment, still working…", false); return }
    say("Putting " + name + " on your desktop…", false)
    setter.target = name; setter.run(["sd-themes", "set", id])
  }
  function showPics(id, name) {
    if (busy) return
    openId = id; openName = name; pics = []; view = "pics"; say("", false); picsCmd.run(["sd-themes", "pics", id])
  }
  function pickPic(path, name) {
    if (busy) { say("One moment, still working…", false); return }
    say("Starting " + openName + " with " + name + "…", false)
    picker.target = name; picker.run(["sd-themes", "pick", openId, path])
  }

  Cmd { id: lister; root: tc.root; tag: "themes-list"
    onDone: function(d, ok) {
      if (!ok || !d || d.ok !== true) { tc.say((d && d.error) || "Could not read the themes (see the dock log)", true); return }
      tc.themes = d.themes; tc.current = d.current || ""
      for (var i = 0; i < d.themes.length; i++) if (d.themes[i].current) { slider.reveal(Math.max(0, i - 1)); break }
    } }
  Cmd { id: setter; root: tc.root; tag: "themes-set"; property string target: ""
    onDone: function(d, ok) {
      if (ok && d && d.ok === true) { tc.say(target + " is on your desktop.", false); lister.run(["sd-themes", "list"]) }
      else tc.say((d && d.error) || "That did not work (see the dock log)", true)
    } }
  Cmd { id: picsCmd; root: tc.root; tag: "themes-pics"
    onDone: function(d, ok) { if (ok && d && d.ok === true) tc.pics = d.pics; else tc.say((d && d.error) || "Could not read the pictures", true) } }
  Cmd { id: picker; root: tc.root; tag: "themes-pick"; property string target: ""
    onDone: function(d, ok) {
      if (ok && d && d.ok === true) { tc.say(tc.openName + " now starts with " + target + ".", false); picsCmd.run(["sd-themes", "pics", tc.openId]); lister.run(["sd-themes", "list"]) }
      else tc.say((d && d.error) || "That did not work (see the dock log)", true)
    } }

  Item {
    id: face
    anchors.fill: parent
    Text { id: lead; width: parent.width; wrapMode: Text.WordWrap; textFormat: Text.PlainText; color: "#bbffffff"; font.pixelSize: 12
      text: tc.view === "themes" ? (tc.themes.length + " themes on this computer. Tap a picture to put that theme on your desktop; Pictures lets you choose the picture it starts with.")
                                 : ("The pictures in " + tc.openName + ". Tap one to start the theme with it.") }
    Row { id: bar; y: lead.height + 8; spacing: 8; visible: tc.view === "pics"
      Pill { label: Tr.t("\u2039  All themes"); onClicked: { tc.view = "themes"; tc.say("", false) } }
      Text { height: 28; verticalAlignment: Text.AlignVCenter; textFormat: Text.PlainText; color: "#fff"; font.pixelSize: 14; font.bold: true; text: tc.openName } }
    SlideCards {
      id: slider
      visible: tc.view === "themes"
      y: lead.height + 12; width: parent.width
      model: tc.themeCards; cardW: 200; extraLabel: "Pictures"; emptyText: tc.busy ? "Looking…" : "No themes found"
      onTapped: function(it) { tc.applyTheme(it.id, it.title) }
      onExtra: function(it) { tc.showPics(it.id, it.title) }
    }
    SlideCards {
      id: picSlider
      visible: tc.view === "pics"
      y: bar.y + bar.height + 8; width: parent.width
      model: tc.picCards; cardW: 200; emptyText: picsCmd.busy ? "Looking…" : "This theme has no pictures of its own"
      onTapped: function(it) { tc.pickPic(it.id, it.title) }
    }
    Text { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } visible: tc.msg !== ""; wrapMode: Text.WordWrap; textFormat: Text.PlainText; font.pixelSize: 12
      color: tc.msgBad ? "#ff9d90" : "#9be7a8"; text: tc.msg }
  }

  // QA hooks (the test suite drives the card without a mouse); the picture hook writes only /tmp/snapdock-qa-<name>.png
  function qaShot(path: string): string {
    if (!/^\/tmp\/snapdock-qa-[A-Za-z0-9._-]{1,40}\.png$/.test(path)) return "refused"
    face.grabToImage(function(r) { r.saveToFile(path) }); return "ok"
  }
  function qaInfo() { return JSON.stringify({ open: open, view: view, n: themes.length, current: current, picN: pics.length, busy: busy, msg: msg, openId: openId }) }
  function qaDo(what: string, a: string, b: string): string {
    if (what === "apply") { applyTheme(a, a); return "ok" }
    if (what === "pics") { showPics(a, a); return "ok" }
    if (what === "pick") { openId = a; openName = a; pickPic(b, b.split("/").pop()); return "ok" }
    if (what === "back") { view = "themes"; return "ok" }
    if (what === "reveal") { slider.reveal(parseInt(a)); return "ok" }
    return "?"
  }
}
