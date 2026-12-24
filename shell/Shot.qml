// Screenshot + screen recording (the camera on the dock) - the full 3.5.7 feature on the 4.0 card pattern.
//   Screenshot tab: Area (drag a box, or click a window) | Window | Full screen | In 3 seconds
//   Record tab:     Full screen | Area, switches for computer sound (rec_sound) and microphone (rec_mic)
//   Keys: 1-4 / A W S T F pick a mode, Tab switches tab, Esc closes
// Area/Window open ONE overlay per screen (every monitor, portrait included) - a box is converted from that
// screen's local coordinates to the global layout; Esc or right click cancels them all at once.
// All capturing is bin/sd-shot (grim / gpu-screen-recorder); stderr of every call goes to the dock log.
//
// Public surface for the dock:  open  (toggle)   face   recording (bool)   stopRecording()   refreshRecording()
//   dock icon: red dot while `shot.recording`; click while recording = shot.stopRecording()
// Nothing runs while the card is closed and not recording; the 2 s status poll exists ONLY while recording.
import QtQuick
import Quickshell
import Quickshell.Wayland

Scope {
  id: shot
  required property var root
  property alias open: card.open
  property alias face: card.face
  property bool rec: false                  // false = Screenshot tab, true = Record tab
  property bool recording: false            // a gpu-screen-recorder is running
  property bool stopping: false
  readonly property bool recSound: root.settingValue ? root.settingValue("rec_sound") !== false : true
  readonly property bool recMic: root.settingValue ? root.settingValue("rec_mic") === true : false
  readonly property color accent: "#4CC2FF"
  readonly property color red: "#e5243f"

  // ---- picker state (one session for every screen)
  property bool picking: false
  property string pickMode: "area"          // "area" | "window"
  property string pickFor: "shot"           // "shot" | "rec"
  property var pickScreens: []              // [{name,x,y,width,height,...}] global logical boxes (from sd-shot)
  property var wins: []                     // [{address,class,title,monitor,x,y,w,h}] global boxes
  property string keyScreen: ""             // overlay holding the keyboard (Esc)
  property string hoverScreen: ""
  property string selScreen: ""             // screen the current box is on
  property real sx: 0
  property real sy: 0
  property real sw: 0
  property real sh: 0
  property bool dragging: false
  property real anchorX: 0
  property real anchorY: 0
  property string hoverAddr: ""
  readonly property color dim: Qt.alpha("#000000", 0.38)
  readonly property int minBox: 4

  function note(m) { root.log("shot: " + m) }
  function toast(m) { if (root.sayToast) root.sayToast(m) }

  // ================================================================ recording state
  function refreshRecording() { statusCmd.run(["sd-shot", "record", "status"]) }
  function stopRecording() {
    if (stopping) return
    stopping = true
    note("stop recording")
    if (!recCmd.run(["sd-shot", "record", "stop"])) stopping = false
  }
  Timer {                                    // ONLY while a recording is running
    interval: 2000; repeat: true; running: shot.recording
    onTriggered: shot.refreshRecording()
  }
  Cmd {
    id: statusCmd; root: shot.root; tag: "sd-shot status"
    onDone: function (d, ok) { if (ok && d) shot.recording = d.recording === true }
  }
  Cmd {
    id: recCmd; root: shot.root; tag: "sd-shot record"
    onDone: function (d, ok) {
      if (shot.stopping) {
        shot.stopping = false
        shot.recording = false
        shot.refreshRecording()               // truth, in case the stop did not take
        if (!ok) shot.toast("Could not stop the recording - see the dock log")
        else shot.note("recording saved: " + (d && d.file ? d.file : "?"))
        return
      }
      if (ok && d && d.recording === true) { shot.recording = true; shot.note("recording to " + d.file) }
      else if (ok && d && d.cancelled === true) shot.note("record cancelled")
      else shot.toast("Could not start the recording - see the dock log")
    }
  }
  Cmd {
    id: shotCmd; root: shot.root; tag: "sd-shot shot"
    onDone: function (d, ok) {
      if (!ok) shot.toast("Screenshot failed - see the dock log")
      else if (d && d.file) shot.note("screenshot saved: " + d.file)
    }
  }

  // ================================================================ what the card does
  property var pending: []                  // sd-shot argv to run once the card/overlay is off the glass
  property bool pendingIsRec: false
  Timer {
    id: go
    interval: 280; repeat: false
    onTriggered: {
      if (shot.pendingIsRec) recCmd.run(shot.pending)
      else shotCmd.run(shot.pending)
    }
  }
  function launch(argv, isRec, delayMs) {
    pending = argv; pendingIsRec = isRec
    go.interval = delayMs
    go.restart()
  }
  function recArgs(base) {
    var a = base
    if (recSound) a.push("--audio")
    if (recMic) a.push("--mic")
    return a
  }
  function take(mode) {
    if (rec && recording) { stopRecording(); card.open = false; return }
    card.open = false
    if (rec) {
      if (mode === "full") launch(recArgs(["sd-shot", "record", "start", "full"]), true, 350)
      else if (mode === "area") beginPick("area", "rec")
      return
    }
    if (mode === "area" || mode === "window") beginPick(mode, "shot")
    else if (mode === "full") launch(["sd-shot", "shot", "full"], false, 350)
    else if (mode === "timer") launch(["sd-shot", "shot", "timer"], false, 50)   // sd-shot counts down itself
  }
  function setSwitch(key, on) { root.settingsCmd(["set", key, on ? "true" : "false"]) }

  // ================================================================ the picker session
  function beginPick(mode, forWhat) {
    pickMode = mode === "window" ? "window" : "area"
    pickFor = forWhat
    selScreen = ""; sw = 0; sh = 0; dragging = false; hoverAddr = ""
    keyScreen = ""; hoverScreen = ""; wins = []; pickScreens = []
    pickData.run(["sd-shot", "pickdata"])
  }
  Cmd {
    id: pickData; root: shot.root; tag: "sd-shot pickdata"
    onDone: function (d, ok) {
      if (!ok || !d || !d.screens || d.screens.length === 0) { shot.toast("Could not read the screens - see the dock log"); return }
      var list = []
      for (var i = 0; i < d.screens.length; i++) if (d.screens[i].dpms !== false) list.push(d.screens[i])
      shot.pickScreens = list
      shot.wins = d.windows || []
      var cur = d.cursor && d.cursor.monitor ? d.cursor.monitor : (list.length ? list[0].name : "")
      shot.keyScreen = cur; shot.hoverScreen = cur
      shot.picking = true
      shot.note("picker " + shot.pickMode + " for " + shot.pickFor + " on " + list.length + " screen(s), pointer on " + cur)
    }
  }
  function cancelPick() {
    if (!picking) return
    picking = false
    selScreen = ""; sw = 0; sh = 0; dragging = false
    note("picker cancelled")
  }
  // a finished pick: the overlay leaves the glass first (grim must not photograph our own dimming)
  function finishPick(x, y, w, h) {
    if (w < minBox || h < minBox) return
    var g = Math.round(x) + "," + Math.round(y) + " " + Math.round(w) + "x" + Math.round(h)
    picking = false
    selScreen = ""; sw = 0; sh = 0; dragging = false
    note("picker took " + g)
    if (pickFor === "rec") launch(recArgs(["sd-shot", "record", "start", "area", "--geom", g]), true, 300)
    else launch(["sd-shot", "shot", "area", "--geom", g], false, 300)
  }
  function finishWindow(addr) {
    var w = winFor(addr)
    if (w) finishPick(w.x, w.y, w.w, w.h)
  }
  function boxOf(n) {
    for (var i = 0; i < pickScreens.length; i++) if (String(pickScreens[i].name) === n)
      return { x: pickScreens[i].x, y: pickScreens[i].y, w: pickScreens[i].width, h: pickScreens[i].height }
    return null
  }
  function winFor(addr) {
    for (var i = 0; i < wins.length; i++) if (String(wins[i].address).toLowerCase() === String(addr).toLowerCase()) return wins[i]
    return null
  }
  function winsOn(name) {                    // smallest box first: a floating window over a tiled one wins
    var out = []
    for (var i = 0; i < wins.length; i++) if (String(wins[i].monitor) === name) out.push(wins[i])
    out.sort(function (a, b) { return (a.w * a.h) - (b.w * b.h) })
    return out
  }
  function winAt(name, lx, ly) {
    var b = boxOf(name), list = winsOn(name)
    if (!b) return ""
    for (var i = 0; i < list.length; i++) {
      var w = list[i]
      if (lx >= w.x - b.x && lx < w.x - b.x + w.w && ly >= w.y - b.y && ly < w.y - b.y + w.h) return String(w.address)
    }
    return ""
  }
  function screenByName(n) {
    var list = Quickshell.screens
    for (var i = 0; i < list.length; i++) if (String(list[i].name) === n) return list[i]
    return null
  }
  function overlayModel() {
    var out = []
    for (var i = 0; i < pickScreens.length; i++) {
      var s = screenByName(String(pickScreens[i].name))
      if (s) out.push({ screen: s, name: String(pickScreens[i].name) })
      else root.log("shot: no Quickshell screen for " + pickScreens[i].name)
    }
    return out
  }
  // ---- test hooks (drive a pick without a pointer, through the same conversion the mouse uses)
  function simulate(name, lx, ly, w, h) {
    var b = boxOf(name)
    if (!b) return "no screen " + name
    if (!picking) return "picker closed"
    selScreen = name; sx = lx; sy = ly; sw = w; sh = h
    finishPick(b.x + lx, b.y + ly, w, h)
    return "ok"
  }
  function testWindow(addr) { if (!picking) return "picker closed"; finishWindow(addr); return "ok" }
  function stateJson() {
    var o = []
    for (var i = 0; i < pickScreens.length; i++) o.push(pickScreens[i].name + ":" + winsOn(String(pickScreens[i].name)).length)
    return JSON.stringify({ open: card.open, picking: picking, mode: pickMode, for: pickFor, rec: rec,
                            recording: recording, keyScreen: keyScreen, screens: o, sound: recSound, mic: recMic })
  }

  // ================================================================ the card
  Card {
    id: card
    title: shot.rec ? Tr.t("Screen recording") : Tr.t("Screenshot")
    cw: 466
    ch: shot.rec ? 300 : 248
    onOpenChanged: if (open) { shot.refreshRecording(); keys.forceActiveFocus() }

    Item {
      id: keys
      anchors.fill: parent
      focus: true
      Keys.onEscapePressed: card.open = false
      Keys.onPressed: function (e) {
        if (shot.rec) {
          if (e.key === Qt.Key_1 || e.key === Qt.Key_F) shot.take("full")
          else if (e.key === Qt.Key_2 || e.key === Qt.Key_A) shot.take("area")
          else if (e.key === Qt.Key_S || e.key === Qt.Key_Return || e.key === Qt.Key_Enter) shot.take("full")
        } else {
          if (e.key === Qt.Key_1 || e.key === Qt.Key_A) shot.take("area")
          else if (e.key === Qt.Key_2 || e.key === Qt.Key_W) shot.take("window")
          else if (e.key === Qt.Key_3 || e.key === Qt.Key_S || e.key === Qt.Key_F || e.key === Qt.Key_Return || e.key === Qt.Key_Enter) shot.take("full")
          else if (e.key === Qt.Key_4 || e.key === Qt.Key_T) shot.take("timer")
        }
        if (e.key === Qt.Key_Tab) shot.rec = !shot.rec
      }
    }

    Column {
      anchors.fill: parent
      spacing: 12

      // ---- Screenshot | Record
      Rectangle {
        width: tabsRow.implicitWidth + 6; height: 30; radius: 15
        color: Qt.alpha("#ffffff", 0.08)
        Row {
          id: tabsRow; anchors.centerIn: parent; spacing: 2
          Repeater {
            model: [{ r: false, l: "Screenshot" }, { r: true, l: "Record" }]
            delegate: Rectangle {
              required property var modelData
              readonly property bool on: shot.rec === modelData.r
              width: tl.implicitWidth + 26; height: 24; radius: 12
              color: on ? (modelData.r ? shot.red : shot.accent) : (tbm.containsMouse ? Qt.alpha("#ffffff", 0.1) : "transparent")
              Row {
                id: tl; anchors.centerIn: parent; spacing: 6
                Rectangle { visible: modelData.r; anchors.verticalCenter: parent.verticalCenter; width: 8; height: 8; radius: 4
                            color: on ? "#ffffff" : "#ff4d63" }
                Text { text: modelData.l; color: on && !modelData.r ? "#0b1220" : "#ffffff"; font.pixelSize: 12; font.weight: Font.DemiBold }
              }
              MouseArea { id: tbm; anchors.fill: parent; hoverEnabled: true; onClicked: { shot.rec = modelData.r; keys.forceActiveFocus() } }
            }
          }
        }
      }

      // ---- the mode tiles (hidden while a recording is running on the Record tab: one big stop button instead)
      Row {
        visible: !(shot.rec && shot.recording)
        spacing: 10
        Repeater {
          model: shot.rec ? [
            { mode: "full", label: Tr.t("Full screen"), pic: "full" },
            { mode: "area", label: Tr.t("Area"), pic: "area" }
          ] : [
            { mode: "area", label: Tr.t("Area"), pic: "area" },
            { mode: "window", label: Tr.t("Window"), pic: "window" },
            { mode: "full", label: Tr.t("Full screen"), pic: "full" },
            { mode: "timer", label: Tr.t("In 3 seconds"), pic: "timer" }
          ]
          delegate: Rectangle {
            required property var modelData
            width: shot.rec ? 212 : 101; height: 104; radius: 14
            color: tm.containsMouse ? (shot.rec ? shot.red : Qt.alpha(shot.accent, 0.85)) : Qt.alpha("#ffffff", 0.07)
            border.width: 1; border.color: Qt.alpha("#ffffff", tm.containsMouse ? 0.3 : 0.08)
            Behavior on color { ColorAnimation { duration: 90 } }
            Item {                                 // little drawing of what gets captured
              anchors.horizontalCenter: parent.horizontalCenter; y: 14
              width: 58; height: 40
              Rectangle {
                anchors.fill: parent; radius: 6; color: Qt.alpha(tm.containsMouse ? "#ffffff" : "#ffffff", 0.14)
                border.width: modelData.pic === "full" || modelData.pic === "timer" ? 2 : 1
                border.color: modelData.pic === "full" || modelData.pic === "timer" ? (tm.containsMouse ? "#ffffff" : shot.accent) : Qt.alpha("#ffffff", 0.3)
              }
              Rectangle {
                visible: modelData.pic === "window"
                x: 10; y: 7; width: 36; height: 25; radius: 4
                color: Qt.alpha(tm.containsMouse ? "#ffffff" : shot.accent, 0.55)
                border.width: 2; border.color: tm.containsMouse ? "#ffffff" : shot.accent
              }
              Rectangle {
                visible: modelData.pic === "area"
                x: 12; y: 8; width: 32; height: 22; radius: 2
                color: "transparent"; border.width: 2; border.color: tm.containsMouse ? "#ffffff" : shot.accent
                Rectangle { x: -4; y: -4; width: 8; height: 8; radius: 4; color: tm.containsMouse ? "#ffffff" : shot.accent }
                Rectangle { x: parent.width - 4; y: parent.height - 4; width: 8; height: 8; radius: 4; color: tm.containsMouse ? "#ffffff" : shot.accent }
              }
              Rectangle {                          // record dot
                visible: shot.rec
                x: parent.width - 9; y: -5; width: 14; height: 14; radius: 7
                color: tm.containsMouse ? "#ffffff" : "#ff2d4b"
              }
              Text {
                visible: modelData.pic === "timer"
                anchors.centerIn: parent; text: "3"; color: tm.containsMouse ? "#ffffff" : shot.accent
                font.pixelSize: 22; font.weight: Font.Bold
              }
            }
            Text {
              anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 12
              width: parent.width - 8; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
              text: modelData.label; color: "#ffffff"; font.pixelSize: 12
            }
            MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; onClicked: shot.take(modelData.mode) }
          }
        }
      }

      // ---- recording is running: stop it (the same thing the dock icon does)
      Rectangle {
        visible: shot.rec && shot.recording
        width: parent.width; height: 104; radius: 14
        color: stopm.containsMouse ? shot.red : Qt.alpha(shot.red, 0.7)
        Row {
          anchors.centerIn: parent; spacing: 12
          Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 22; height: 22; radius: 4; color: "#ffffff" }
          Column {
            anchors.verticalCenter: parent.verticalCenter; spacing: 2
            Text { text: shot.stopping ? Tr.t("Saving...") : Tr.t("Stop recording"); color: "#ffffff"; font.pixelSize: 15; font.weight: Font.DemiBold }
            Text { text: Tr.t("Recording now  -  the dock camera has a red dot"); color: Qt.alpha("#ffffff", 0.85); font.pixelSize: 12 }
          }
        }
        MouseArea { id: stopm; anchors.fill: parent; hoverEnabled: true; onClicked: shot.stopRecording() }
      }

      // ---- sound for the recording
      Row {
        visible: shot.rec && !shot.recording
        spacing: 10
        Repeater {
          model: [{ key: "rec_sound", on: shot.recSound, l: "Computer sound" },
                  { key: "rec_mic", on: shot.recMic, l: "Microphone" }]
          delegate: Rectangle {
            required property var modelData
            width: 212; height: 40; radius: 10
            color: am.containsMouse ? Qt.alpha("#ffffff", 0.1) : Qt.alpha("#ffffff", 0.05)
            Text {
              anchors.left: parent.left; anchors.leftMargin: 12; anchors.right: sw.left; anchors.rightMargin: 8
              anchors.verticalCenter: parent.verticalCenter; text: modelData.l; color: "#ffffff"; font.pixelSize: 12; elide: Text.ElideRight
            }
            Rectangle {
              id: sw; anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
              width: 36; height: 20; radius: 10; color: modelData.on ? shot.red : Qt.alpha("#ffffff", 0.22)
              Rectangle {
                width: 16; height: 16; radius: 8; y: 2; x: modelData.on ? parent.width - 18 : 2; color: "#ffffff"
                Behavior on x { NumberAnimation { duration: 110 } }
              }
            }
            MouseArea { id: am; anchors.fill: parent; hoverEnabled: true; onClicked: shot.setSwitch(modelData.key, !modelData.on) }
          }
        }
      }

      Text {
        width: parent.width; elide: Text.ElideRight
        text: shot.rec ? Tr.t("Videos are saved in Videos. Click the red dot on the dock to stop.")
                       : "Every screenshot is copied (Ctrl + V) and saved in Pictures."
        color: Qt.alpha("#ffffff", 0.6); font.pixelSize: 12
      }
    }
  }

  // ================================================================ the picker: one overlay per screen
  Variants {
    model: shot.picking ? shot.overlayModel() : []
    delegate: PanelWindow {
      id: ow
      required property var modelData
      readonly property string sname: modelData.name
      readonly property var mbox: shot.boxOf(sname) || { x: 0, y: 0, w: width, h: height }
      readonly property bool onThis: shot.selScreen === sname
      readonly property real dimTop: (onThis && shot.sh > 0) ? shot.sy : ow.height
      readonly property real dimBottom: (onThis && shot.sh > 0) ? ow.height - (shot.sy + shot.sh) : 0
      readonly property real dimLeft: (onThis && shot.sh > 0) ? shot.sx : 0
      readonly property real dimRight: (onThis && shot.sh > 0) ? ow.width - (shot.sx + shot.sw) : 0

      screen: modelData.screen
      anchors { top: true; bottom: true; left: true; right: true }
      color: "transparent"
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.namespace: "snapdock-shot"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: shot.keyScreen === sname ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
      onWidthChanged: shot.note("overlay " + sname + " " + width + "x" + height)

      Item {
        id: pkeys
        anchors.fill: parent
        focus: shot.keyScreen === ow.sname
        Component.onCompleted: if (shot.keyScreen === ow.sname) forceActiveFocus()
        Connections {
          target: shot
          function onKeyScreenChanged() { if (shot.keyScreen === ow.sname) pkeys.forceActiveFocus() }
        }
        Keys.onEscapePressed: shot.cancelPick()
      }

      // dimming: four bands around the box so the choice stays at full brightness
      Rectangle { x: 0; y: 0; width: ow.width; height: Math.max(0, ow.dimTop); color: shot.dim }
      Rectangle { x: 0; y: ow.height - Math.max(0, ow.dimBottom); width: ow.width; height: Math.max(0, ow.dimBottom); color: shot.dim }
      Rectangle { x: 0; y: Math.max(0, ow.dimTop); width: Math.max(0, ow.dimLeft); height: Math.max(0, ow.height - ow.dimTop - ow.dimBottom); color: shot.dim }
      Rectangle { x: ow.width - Math.max(0, ow.dimRight); y: Math.max(0, ow.dimTop); width: Math.max(0, ow.dimRight); height: Math.max(0, ow.height - ow.dimTop - ow.dimBottom); color: shot.dim }

      // window mode: this screen's windows only (so they are grouped by monitor by construction)
      Repeater {
        model: shot.picking && shot.pickMode === "window" ? shot.winsOn(ow.sname) : []
        delegate: Rectangle {
          required property var modelData
          readonly property bool lit: shot.hoverAddr === String(modelData.address)
          x: modelData.x - ow.mbox.x; y: modelData.y - ow.mbox.y
          width: modelData.w; height: modelData.h
          color: lit ? Qt.alpha(shot.accent, 0.22) : "transparent"
          border.width: lit ? 3 : 1
          border.color: lit ? shot.accent : Qt.alpha("#ffffff", 0.35)
          radius: 3
          Text {
            visible: lit
            x: 8; y: 8; width: parent.width - 16; elide: Text.ElideRight
            text: (modelData.class || "?") + "  \u00b7  " + modelData.w + "\u00d7" + modelData.h + "  \u00b7  " + ow.sname
            color: "#ffffff"; font.pixelSize: 13; font.weight: Font.DemiBold
            style: Text.Outline; styleColor: Qt.alpha("#000000", 0.85)
          }
        }
      }

      // crosshair (only on the screen the pointer is on, never while dragging)
      Rectangle {
        visible: shot.pickMode === "area" && shot.hoverScreen === ow.sname && !shot.dragging
        x: 0; y: mouse.pointerY; width: ow.width; height: 1; color: Qt.alpha("#ffffff", 0.55)
      }
      Rectangle {
        visible: shot.pickMode === "area" && shot.hoverScreen === ow.sname && !shot.dragging
        x: mouse.pointerX; y: 0; width: 1; height: ow.height; color: Qt.alpha("#ffffff", 0.55)
      }

      // the chosen box
      Rectangle {
        visible: ow.onThis && shot.sw > 0 && shot.sh > 0
        x: shot.sx; y: shot.sy; width: shot.sw; height: shot.sh
        color: "transparent"; border.width: 2; border.color: shot.accent
        Rectangle { width: 7; height: 7; radius: 3.5; x: -3; y: -3; color: shot.accent }
        Rectangle { width: 7; height: 7; radius: 3.5; x: parent.width - 4; y: -3; color: shot.accent }
        Rectangle { width: 7; height: 7; radius: 3.5; x: -3; y: parent.height - 4; color: shot.accent }
        Rectangle { width: 7; height: 7; radius: 3.5; x: parent.width - 4; y: parent.height - 4; color: shot.accent }
        Rectangle {
          x: Math.max(0, Math.min(parent.width - width, (parent.width - width) / 2))
          y: parent.y > 34 ? -30 : parent.height + 6
          width: sizeLabel.implicitWidth + 16; height: 24; radius: 7; color: Qt.alpha("#000000", 0.72)
          Text {
            id: sizeLabel; anchors.centerIn: parent
            text: Math.round(shot.sw) + " \u00d7 " + Math.round(shot.sh)
            color: "#ffffff"; font.pixelSize: 12; font.weight: Font.DemiBold
          }
        }
      }

      // the pointer: drag a box, click a window, right click or Esc to cancel
      MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: shot.pickMode === "window" ? Qt.PointingHandCursor : Qt.CrossCursor
        property real pointerX: 0
        property real pointerY: 0
        function at(mx, my) { return { x: Math.max(0, Math.min(ow.width, mx)), y: Math.max(0, Math.min(ow.height, my)) } }
        onEntered: {
          if (shot.keyScreen !== ow.sname) shot.keyScreen = ow.sname
          shot.hoverScreen = ow.sname
          pkeys.forceActiveFocus()
        }
        onPositionChanged: function (m) {
          var p = at(m.x, m.y)
          pointerX = p.x; pointerY = p.y
          if (shot.hoverScreen !== ow.sname) shot.hoverScreen = ow.sname
          if (shot.pickMode === "window") {
            var a = shot.winAt(ow.sname, p.x, p.y)
            if (a !== shot.hoverAddr) shot.hoverAddr = a
          } else if (shot.dragging && shot.selScreen === ow.sname) {
            shot.sx = Math.min(shot.anchorX, p.x); shot.sy = Math.min(shot.anchorY, p.y)
            shot.sw = Math.abs(p.x - shot.anchorX); shot.sh = Math.abs(p.y - shot.anchorY)
          }
        }
        onPressed: function (m) {
          if (m.button !== Qt.LeftButton || shot.pickMode === "window") return
          var p = at(m.x, m.y)
          shot.selScreen = ow.sname
          shot.anchorX = p.x; shot.anchorY = p.y
          shot.sx = p.x; shot.sy = p.y; shot.sw = 0; shot.sh = 0
          shot.dragging = true
        }
        onReleased: function (m) {
          if (m.button !== Qt.LeftButton) return
          var p = at(m.x, m.y)
          if (shot.pickMode === "window") {
            var a = shot.winAt(ow.sname, p.x, p.y)
            if (a) shot.finishWindow(a)
            return
          }
          if (!shot.dragging) return
          shot.dragging = false
          if (shot.sw >= shot.minBox && shot.sh >= shot.minBox) {
            var b = shot.boxOf(ow.sname)          // local -> global: this screen's offset
            shot.finishPick((b ? b.x : 0) + shot.sx, (b ? b.y : 0) + shot.sy, shot.sw, shot.sh)
          } else {
            var addr = shot.winAt(ow.sname, p.x, p.y)   // a bare click: the window under it, else nothing
            shot.selScreen = ""
            if (addr) shot.finishWindow(addr)
            else shot.cancelPick()
          }
        }
        onExited: if (shot.hoverScreen === ow.sname) shot.hoverScreen = ""
        onClicked: function (m) { if (m.button === Qt.RightButton) shot.cancelPick() }
      }

      // what to do, said once per screen
      Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 26; width: hint.implicitWidth + 28; height: 34; radius: 17
        color: Qt.alpha("#000000", 0.7)
        Text {
          id: hint; anchors.centerIn: parent
          text: (shot.pickFor === "rec" ? "Recording: " : "") + (shot.pickMode === "window"
                ? "Click a window to capture it  \u00b7  Esc cancels"
                : "Drag a box, or click a window  \u00b7  Esc cancels")
          color: "#ffffff"; font.pixelSize: 13
        }
      }
    }
  }
}
