// Sticky notes card. A list of notes, "+ New note", and an editor in the same card: type (saved a
// second after you stop), pick a colour, pin to the desktop (a draggable StickyNote window), delete
// (asks twice). Notes are one JSON file each in ~/.local/share/snapdock/notes, via bin/sd-notes.
// The card also owns the pinned stickies, so they stay on the desktop while the card is closed.
// Idle cost: one `sd-notes list` at start-up; the save timer only runs while a note is being edited.
import QtQuick
import Quickshell
import Quickshell.Io

Card {
  id: nc
  required property var root
  title: Tr.t("Notes")
  cw: 400; ch: 480

  // ------------------------------------------------------------ the store
  property var notes: []                       // newest first
  property bool loaded: false
  readonly property var colors: ({ yellow: "#ffd84d", pink: "#ff9ec8", blue: "#7fb6ff", green: "#8fe09a", purple: "#c9a0ff" })
  readonly property var colorNames: ["yellow", "pink", "blue", "green", "purple"]
  readonly property string helper: root.binDir ? root.binDir + "/sd-notes" : "sd-notes"
  property var onCreated: null                 // function (note)
  property int pending: 0                      // writes queued or running

  function tint(name) { return colors[name] || colors.yellow }
  function byId(id) { for (var i = 0; i < notes.length; i++) if (notes[i].id === id) return notes[i]; return null }
  function titleOf(n) { var t = (n.text || "").split("\n")[0].trim(); return t || "New note" }
  function previewOf(n) { return (n.text || "").split("\n").slice(1).join(" ").replace(/\s+/g, " ").trim() }
  function whenOf(n) {
    var d = new Date((n.updated || n.created || 0) * 1000), now = new Date()
    var same = function (a, b) { return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate() }
    if (same(d, now)) return Qt.formatTime(d, "HH:mm")
    if (same(d, new Date(now.getFullYear(), now.getMonth(), now.getDate() - 1))) return "Yesterday"
    return Qt.formatDate(d, "d MMM")
  }

  function reload() { if (lister.running) { again = true; return } lister.running = true }
  property bool again: false
  Process {
    id: lister
    command: [nc.helper, "list"]
    stdout: StdioCollector {
      onStreamFinished: {
        try { nc.notes = JSON.parse(text) } catch (e) { nc.root.log("notes: bad list JSON: " + e); nc.notes = [] }
        nc.loaded = true
        if (nc.editing && !nc.byId(nc.editing) && nc.pending === 0) nc.editing = ""     // note vanished
      }
    }
    stderr: StdioCollector { onStreamFinished: if (text.length) nc.root.log("notes stderr: " + text.trim()) }
    onExited: function (code) { if (code !== 0) nc.root.log("notes: list exit " + code); if (nc.again) { nc.again = false; lister.running = true } }
  }
  // one change at a time, in order; the list is re-read once the queue is empty
  Process {
    id: writer
    property var queue: []
    property var after: null
    stdout: StdioCollector {
      onStreamFinished: { if (writer.after) { var f = writer.after; writer.after = null; try { f(JSON.parse(text)) } catch (e) { nc.root.log("notes: bad write JSON: " + e) } } }
    }
    stderr: StdioCollector { onStreamFinished: if (text.length) nc.root.log("notes stderr: " + text.trim()) }
    onExited: function (code) {
      if (code !== 0) nc.root.log("notes: " + writer.command.join(" ").substring(0, 60) + " exit " + code)
      nc.pending = Math.max(0, nc.pending - 1)
      if (queue.length) next(); else nc.reload()
    }
    function next() { if (running || !queue.length) return; var q = queue.shift(); after = q.after || null; command = [nc.helper].concat(q.args); running = true }
  }
  function run(args, after) { pending++; writer.queue.push({ args: args, after: after }); writer.next() }

  function create(color) {
    run(["new", color || "yellow"], function (n) {
      nc.notes = [n].concat(nc.notes)
      if (nc.onCreated) nc.onCreated(n)
    })
  }
  function setText(id, text) { patchLocal(id, { text: text }); run(["text", id, text]) }
  function setColor(id, color) { patchLocal(id, { color: color }); run(["color", id, color]) }
  function pin(id, on) { patchLocal(id, { pinned: on }); run(["pin", id, on ? "true" : "false"]) }
  function move(id, x, y) { patchLocal(id, { x: Math.round(x), y: Math.round(y) }); run(["pos", id, String(Math.round(x)), String(Math.round(y))]) }
  function remove(id) { notes = notes.filter(function (n) { return n.id !== id }); run(["delete", id]) }
  function patchLocal(id, fields) {
    notes = notes.map(function (n) { if (n.id !== id) return n; var c = JSON.parse(JSON.stringify(n)); for (var k in fields) c[k] = fields[k]; return c })
  }
  Component.onCompleted: { onCreated = function (n) { nc.openNote(n.id) }; reload() }

  // ------------------------------------------------------------ the pinned stickies
  function stickyInstances() { return stickies.instances }
  Variants {
    id: stickies
    // ids, not note objects: the list is re-read after every change and a window must not be
    // rebuilt (and lose its drag) each time
    model: nc.notes.filter(function (n) { return n.pinned === true }).map(function (n) { return n.id })
    delegate: StickyNote {
      required property var modelData
      nid: modelData
      card: nc
    }
  }

  // ------------------------------------------------------------ editor state
  property string editing: ""                  // note id in the editor ("" = the list)
  property bool dirty: false
  property bool loadingText: false
  property bool confirmDelete: false
  readonly property var note: editing ? byId(editing) : null
  readonly property string noteTint: note ? tint(note.color) : tint("yellow")
  readonly property string paperInk: "#2a2410"

  function menuTest() { var n = notes.length ? notes[0] : null; ctx.show(120, 120, n ? titleOf(n) : "Notes", noteEntries(n)) }
  function noteEntries(n) {
    if (!n) return [ { label: Tr.t("New note"), run: function() { newNote() } } ]
    return [ { label: Tr.t("Open"), run: function() { openNote(n.id) } },
             { label: n.pinned ? Tr.t("Unpin from the desktop") : Tr.t("Pin to the desktop"), run: function() { pin(n.id, !n.pinned) } },
             { sep: true },
             { label: Tr.t("Colour: yellow"), run: function() { setColor(n.id, "yellow") } },
             { label: Tr.t("Colour: pink"), run: function() { setColor(n.id, "pink") } },
             { label: Tr.t("Colour: blue"), run: function() { setColor(n.id, "blue") } },
             { label: Tr.t("Colour: green"), run: function() { setColor(n.id, "green") } },
             { label: Tr.t("Colour: purple"), run: function() { setColor(n.id, "purple") } },
             { sep: true },
             { label: Tr.t("Copy text"), run: function() { Quickshell.execDetached(["wl-copy", n.text || ""]) } },
             { label: Tr.t("Delete note"), danger: true, run: function() { remove(n.id) } } ] }
  function openNote(id) {
    flush()
    confirmDelete = false
    editing = id
    var n = byId(id)
    loadingText = true; editor.text = n ? (n.text || "") : ""; loadingText = false
    dirty = false
    open = true
    editor.forceActiveFocus()
    editor.cursorPosition = editor.length
  }
  function typeInto(t) { editor.text = t }               // what typing does (also used by the test harness)
  function back() { flush(); editing = ""; confirmDelete = false }
  function flush() { if (dirty && editing) { setText(editing, editor.text); dirty = false } saveLater.stop() }
  function newNote() { create("yellow") }
  function deleteCurrent() {
    if (!editing) return
    if (!confirmDelete) { confirmDelete = true; confirmBack.restart(); return }
    var id = editing; dirty = false; saveLater.stop(); editing = ""; confirmDelete = false; remove(id)
  }
  onOpenChanged: { if (!open) { flush(); confirmDelete = false } else reload() }
  Timer { id: saveLater; interval: 1000; onTriggered: nc.flush() }
  Timer { id: confirmBack; interval: 4000; onTriggered: nc.confirmDelete = false }

  // ------------------------------------------------------------ the list
  Item {
    visible: nc.editing === ""
    anchors.fill: parent
    Rectangle {
      id: newBtn
      width: newLabel.implicitWidth + 24; height: 30; radius: 15
      color: nm.containsMouse ? "#6fd0ff" : "#4CC2FF"
      Text { id: newLabel; anchors.centerIn: parent; text: Tr.t("+ New note"); color: "#0b1220"; font.pixelSize: 12; font.weight: Font.DemiBold }
      MouseArea { id: nm; anchors.fill: parent; hoverEnabled: true; onClicked: nc.newNote() }
    }
    Flickable {
      anchors { top: newBtn.bottom; topMargin: 12; left: parent.left; right: parent.right; bottom: parent.bottom }
      contentHeight: listCol.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
      Column {
        id: listCol
        width: parent.width; spacing: 6
        Repeater {
          model: nc.notes
          delegate: Rectangle {
            id: rowItem
            required property var modelData
            width: listCol.width; height: 56; radius: 10
            color: rm2.containsMouse ? "#2a3346" : "#1c1f2b"
            border.width: 1; border.color: "#22ffffff"
            Rectangle { x: 10; anchors.verticalCenter: parent.verticalCenter; width: 8; height: parent.height - 20; radius: 4; color: nc.tint(rowItem.modelData.color) }
            Column {
              x: 28; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 28 - 84; spacing: 2
              Text { textFormat: Text.PlainText; width: parent.width; elide: Text.ElideRight; text: nc.titleOf(rowItem.modelData); color: "#ffffff"; font.pixelSize: 13; font.weight: Font.DemiBold }
              Text { width: parent.width; elide: Text.ElideRight; text: nc.previewOf(rowItem.modelData) || Tr.t("Nothing written yet"); color: "#88ffffff"; font.pixelSize: 11 }
            }
            Column {
              anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; spacing: 3
              Text { anchors.right: parent.right; text: nc.whenOf(rowItem.modelData); color: "#80ffffff"; font.pixelSize: 10 }
              Text { anchors.right: parent.right; visible: rowItem.modelData.pinned === true; text: Tr.t("pinned"); color: "#4CC2FF"; font.pixelSize: 10 }
            }
            MouseArea { id: rm2; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton
              onClicked: function(m) {
                var n = rowItem.modelData
                if (m.button !== Qt.RightButton) { nc.openNote(n.id); return }
                nc.menuAt(rm2, m.x, m.y, nc.titleOf(n), nc.noteEntries(n))
              } }
          }
        }
        Text {
          visible: nc.loaded && nc.notes.length === 0
          width: listCol.width; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignHCenter; topPadding: 60
          text: Tr.t("No notes yet. Click New note to write one.")
          color: "#88ffffff"; font.pixelSize: 12
        }
      }
    }
  }

  // ------------------------------------------------------------ the editor
  Item {
    visible: nc.editing !== ""
    anchors.fill: parent
    Item {
      id: edHeader
      width: parent.width; height: 30
      MenuBtn { id: backBtn; sym: "‹"; tip: Tr.t("back"); onClicked: nc.back() }
      Text { x: 38; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 38 - 70; elide: Text.ElideRight
             text: nc.note ? nc.titleOf(nc.note) : ""; color: "#ffffff"; font.pixelSize: 14; font.weight: Font.DemiBold }
      Text { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
             text: nc.dirty ? Tr.t("Saving…") : Tr.t("Saved"); color: "#80ffffff"; font.pixelSize: 10 }
    }
    Rectangle {
      id: paper
      anchors { top: edHeader.bottom; topMargin: 10; left: parent.left; right: parent.right; bottom: toolRow.top; bottomMargin: 10 }
      radius: 12
      color: nc.noteTint
      Rectangle { anchors.fill: parent; radius: parent.radius
        gradient: Gradient { GradientStop { position: 0; color: "#40ffffff" } GradientStop { position: 0.3; color: "#00ffffff" } } }
      Flickable {
        id: flick
        anchors { fill: parent; margins: 12; topMargin: 12 }
        contentHeight: editor.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
        function follow(r) { if (r.y + r.height > contentY + height) contentY = r.y + r.height - height; else if (r.y < contentY) contentY = r.y }
        TextEdit {
          id: editor
          width: flick.width
          wrapMode: TextEdit.Wrap
          color: nc.paperInk; selectionColor: "#40000000"; selectedTextColor: "#000000"
          font.pixelSize: 14
          selectByMouse: true
          onCursorRectangleChanged: flick.follow(cursorRectangle)
          onTextChanged: if (!nc.loadingText && nc.editing) { nc.dirty = true; saveLater.restart() }
          Keys.onEscapePressed: nc.back()
          Text { visible: !editor.text; text: Tr.t("Write here. The first line is the title."); color: "#732a2410"; font.pixelSize: 14 }
        }
      }
    }
    Item {
      id: toolRow
      width: parent.width; height: 32
      anchors.bottom: parent.bottom
      Row {
        anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter; spacing: 6
        Repeater {
          model: nc.colorNames
          delegate: Rectangle {
            required property string modelData
            width: 22; height: 22; radius: 11
            color: nc.tint(modelData)
            border.width: nc.note && nc.note.color === modelData ? 3 : 1
            border.color: nc.note && nc.note.color === modelData ? "#ffffff" : "#40000000"
            scale: cm.containsMouse ? 1.15 : 1
            Behavior on scale { NumberAnimation { duration: 100 } }
            MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; onClicked: if (nc.editing) nc.setColor(nc.editing, modelData) }
          }
        }
      }
      Row {
        anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 6
        Pill {
          readonly property bool on: nc.note ? nc.note.pinned === true : false
          label: on ? Tr.t("Take off desktop") : Tr.t("Pin to desktop"); accent: on
          onClicked: if (nc.editing) { nc.flush(); nc.pin(nc.editing, !on) }
        }
        Pill {
          label: nc.confirmDelete ? Tr.t("Really delete?") : Tr.t("Delete")
          onClicked: nc.deleteCurrent()
          Rectangle { anchors.fill: parent; radius: 8; color: "#a0ff4d4d"; visible: nc.confirmDelete; z: -1 }
        }
      }
    }
  }
}
