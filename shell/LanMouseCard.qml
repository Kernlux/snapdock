// "Share mouse & keyboard" card (Lan Mouse). A picture of THIS computer's screens with every shared
// computer drawn on the side it sits on; per-computer on/off, move-side, remove; an "Add a computer"
// flow; "Take the mouse back". All state comes from `sd-lanmouse` (a wrapper over `lan-mouse cli`).
// Rules: never runs sudo (it PRINTS the ufw line), never starts/stops the daemon, never exposes
// enter-hook, never reads the private key. Polls ONLY while the card is open.
import QtQuick
import Quickshell
import Quickshell.Io

Card {
  id: lm
  required property var root
  title: Tr.t("Share mouse & keyboard")
  cw: 470
  ch: Math.min(780, Math.max(460, (Quickshell.screens.length ? Quickshell.screens[0].height : 900) - 220))

  property var st: null            // last `sd-lanmouse status` JSON
  property string msg: ""          // last action result / error
  property bool msgOk: true
  property bool adding: false
  property string copied: ""
  property string confirmId: ""    // device id armed for "remove" (second click removes)
  property string myIp: ""         // our address as seen from the typed IP (for the other side's ufw line)
  property string newSide: "left"
  property int actStamp: 0
  property int pollStamp: 0
  readonly property bool installed: st !== null && st.installed
  readonly property bool running: st !== null && st.installed && st.daemon.running
  readonly property var devs: running ? st.devices : []

  // ---- backend plumbing -------------------------------------------------------------------
  function applyState(d, ok) {
    if (d && d.installed !== undefined) lm.st = d
    if (d && d.action) { lm.msg = d.action; lm.msgOk = true }
    else if (d && d.error) { lm.msg = d.error; lm.msgOk = false }
    else if (!ok) { lm.msg = "sd-lanmouse gave no usable answer (see the dock log)"; lm.msgOk = false }
  }
  function refresh() { pollStamp = actStamp; poller.run(["sd-lanmouse", "status"]) }
  function act(args) { actStamp++; if (!acter.run(["sd-lanmouse"].concat(args))) { lm.msg = "busy, try again"; lm.msgOk = false } }
  function toggleDev(id, on) { lm.act([on ? "on" : "off", String(id)]) }
  function moveDev(id, side) { lm.act(["move", String(id), side]) }
  function removeDev(id) {
    if (confirmId === String(id)) { confirmId = ""; lm.act(["remove", String(id)]) }
    else { confirmId = String(id); confirmTimer.restart() }
  }
  function takeBack() { lm.act(["release"]) }
  function setAutostart(on) { lm.act(["autostart", on ? "on" : "off"]) }
  function addComputer() {
    var fp = normFp(fpIn.text)
    lm.act(["add", nameIn.text.trim(), ipIn.text.trim(), fp, "--side", newSide])
  }
  function setFields(n, ip, fp) { nameIn.text = n; ipIn.text = ip; fpIn.text = fp }
  function copy(text) { copier.command = ["wl-copy", "--", text]; copier.running = true; copied = text; copiedTimer.restart() }

  // lowercase + canonical form of a SHA-256 fingerprint ("" if it is not one). The backend re-checks.
  function normFp(s) {
    var t = (s || "").trim().replace(/^(sha-?256\s*)?fingerprint\s*[=:]\s*/i, "").replace(/\s+/g, "").toLowerCase()
    if (/^[0-9a-f]{64}$/.test(t)) t = t.replace(/(..)(?!$)/g, "$1:")
    return /^([0-9a-f]{2}:){31}[0-9a-f]{2}$/.test(t) ? t : ""
  }
  readonly property bool nameOk: /^[A-Za-z0-9][A-Za-z0-9._-]{0,39}$/.test(nameIn.text.trim())
  readonly property bool ipOk: /^(\d{1,3}\.){3}\d{1,3}$/.test(ipIn.text.trim()) || /^[0-9a-fA-F:]+:[0-9a-fA-F:]*$/.test(ipIn.text.trim())
  readonly property string theirFp: normFp(fpIn.text)
  readonly property string thisName: st && st.hostname ? st.hostname : "this-pc"
  readonly property string thisFp: st && st.fingerprint ? st.fingerprint : ""
  readonly property int thisPort: st && st.port ? st.port : 4242
  readonly property string authCmd: "lan-mouse cli authorize-key " + thisName + " " + (thisFp || "<this computer's fingerprint>")
  readonly property string ufwHere: ipOk ? "sudo ufw allow from " + ipIn.text.trim() + " to any port " + thisPort + " proto udp" : ""
  readonly property string ufwThere: myIp !== "" ? "sudo ufw allow from " + myIp + " to any port 4242 proto udp" : ""

  onOpenChanged: if (open) { msg = ""; confirmId = ""; refresh() } else { adding = false }

  Cmd { id: poller; root: lm.root; tag: "lanmouse"; onDone: function(d, ok) { if (lm.pollStamp === lm.actStamp) lm.applyState(d, ok) } }
  Cmd { id: acter;  root: lm.root; tag: "lanmouse"; onDone: function(d, ok) { lm.applyState(d, ok); lm.confirmId = ""
      if (ok && d && d.ok && lm.adding && d.action && d.action.indexOf("added") === 0) { nameIn.text = ""; ipIn.text = ""; fpIn.text = ""; lm.adding = false } } }
  Cmd { id: ipper;  root: lm.root; tag: "lanmouse"; onDone: function(d, ok) { lm.myIp = ok && d && d.my_ip ? d.my_ip : "" } }
  Process {
    id: copier
    stderr: StdioCollector { onStreamFinished: if (text.length) lm.root.log("lanmouse wl-copy stderr: " + text.trim()) }
  }
  // timers exist only while the card is open (or while armed by a click)
  Timer { interval: 3000; repeat: true; running: lm.open; onTriggered: if (!acter.busy && !poller.busy) lm.refresh() }
  Timer { id: confirmTimer; interval: 3000; onTriggered: lm.confirmId = "" }
  Timer { id: copiedTimer; interval: 1500; onTriggered: lm.copied = "" }
  Timer { id: ipTimer; interval: 450; onTriggered: if (lm.ipOk && !ipper.busy) ipper.run(["sd-lanmouse", "myip", ipIn.text.trim()]) }

  // ---- little building blocks ---------------------------------------------------------------
  component Sw: Rectangle {
    id: sw
    property bool on: false
    property bool enabledSw: true
    signal flipped(bool v)
    width: 40; height: 22; radius: 11
    color: on ? "#4CC2FF" : "#2a3346"; opacity: enabledSw ? 1 : 0.4
    border.color: "#33ffffff"; border.width: 1
    Rectangle { y: 3; x: sw.on ? 21 : 3; width: 16; height: 16; radius: 8; color: "#ffffff"; Behavior on x { NumberAnimation { duration: 120 } } }
    MouseArea { anchors.fill: parent; enabled: sw.enabledSw; onClicked: sw.flipped(!sw.on) }
  }
  component Field: Rectangle {
    id: fld
    property alias text: ti.text
    property string hint: ""
    property bool bad: false
    height: 28; radius: 7; color: "#0f1118"
    border.color: bad ? "#ff8080" : (ti.activeFocus ? "#4CC2FF" : "#33ffffff"); border.width: 1
    TextInput { id: ti; anchors { fill: parent; leftMargin: 8; rightMargin: 8 } verticalAlignment: TextInput.AlignVCenter
      color: "#ffffff"; font.pixelSize: 12; clip: true; selectByMouse: true }
    Text { visible: ti.text.length === 0 && !ti.activeFocus; anchors { left: parent.left; leftMargin: 8; verticalCenter: parent.verticalCenter }
      text: fld.hint; color: "#66ffffff"; font.pixelSize: 12 }
  }
  // selectable monospace text + optional Copy button
  component CodeBox: Item {
    id: cb
    property string code: ""
    property bool copyable: true
    width: parent ? parent.width : 300
    height: Math.max(box.height, 28)
    Rectangle {
      id: box
      width: cb.width - (cb.copyable ? 66 : 0); height: tx.implicitHeight + 14; radius: 7; color: "#0f1118"; border.color: "#22ffffff"; border.width: 1
      TextEdit { id: tx; x: 8; y: 7; width: parent.width - 16; text: cb.code; readOnly: true; selectByMouse: true; wrapMode: TextEdit.WrapAnywhere
        color: "#d8e6ff"; font.family: "monospace"; font.pixelSize: 11 }
    }
    Pill { visible: cb.copyable; x: cb.width - 60; width: 60; label: lm.copied === cb.code && cb.code !== "" ? Tr.t("Copied") : Tr.t("Copy")
      onClicked: lm.copy(cb.code) }
  }

  // thin scroll indicator (the card scrolls with the wheel / touchpad when it is taller than the screen allows)
  Rectangle { visible: fl.contentHeight > fl.height + 2; x: fl.width + 6; width: 3; radius: 1.5; color: "#55ffffff"
    y: fl.height * (fl.contentY / fl.contentHeight); height: Math.max(24, fl.height * fl.height / fl.contentHeight) }
  Flickable {
    id: fl
    anchors.fill: parent
    anchors.rightMargin: 6
    contentWidth: width; contentHeight: col.height + 8
    clip: true; boundsBehavior: Flickable.StopAtBounds
    Column {
      id: col
      width: fl.width - 8; spacing: 10

      // ---- status line ----
      Row {
        spacing: 8
        Rectangle { width: 10; height: 10; radius: 5; anchors.verticalCenter: parent.verticalCenter
          color: lm.running ? "#46d36b" : (lm.st === null ? "#888888" : "#ffb347") }
        Text { anchors.verticalCenter: parent.verticalCenter; color: "#ffffff"; font.pixelSize: 13
          text: lm.st === null ? Tr.t("Checking Lan Mouse…") : !lm.installed ? Tr.t("Lan Mouse is not installed") : lm.running ? "Lan Mouse is running" + (lm.devs.length ? "" : " — no computers shared yet") : Tr.t("Lan Mouse is not running") }
      }

      // not installed
      Column { visible: lm.st !== null && !lm.installed; width: parent.width; spacing: 6
        Text { width: parent.width; wrapMode: Text.Wrap; color: "#ccffffff"; font.pixelSize: 13
          text: Tr.t("Share your mouse and keyboard with another computer on your network. This needs the free Lan Mouse program. SnapDock never downloads or installs it for you — run this in a terminal:") }
        Text { text: Tr.t("Install Lan Mouse"); color: "#4CC2FF"; font.pixelSize: 13; font.weight: Font.DemiBold }
        CodeBox { code: lm.st ? lm.st.install_cmd : "" }
      }

      // installed but daemon down
      Column { visible: lm.installed && !lm.running; width: parent.width; spacing: 6
        Text { width: parent.width; wrapMode: Text.Wrap; color: "#ff8080"; font.pixelSize: 12; text: lm.st && lm.st.daemon.error ? lm.st.daemon.error : "" }
        Text { text: Tr.t("Start it with this command (SnapDock does not start it behind your back):"); color: "#ccffffff"; font.pixelSize: 12; width: parent.width; wrapMode: Text.Wrap }
        CodeBox { code: lm.st ? lm.st.start_cmd : "" }
      }

      // ---- screen picture ----
      Item {
        id: pic
        visible: lm.running
        width: parent.width; height: 178
        readonly property real sideW: 84
        readonly property real topH: 34
        readonly property real cx0: sideW + 4
        readonly property real cy0: topH + 4
        readonly property real cw0: width - 2 * (sideW + 4)
        readonly property real ch0: height - 2 * (topH + 4)
        // bounding box of this computer's monitors, scaled to fit the middle of the picture
        readonly property var scr: {
          var a = [], s = Quickshell.screens
          for (var i = 0; i < s.length; i++) a.push({ name: s[i].name, x: s[i].x, y: s[i].y, w: s[i].width, h: s[i].height })
          return a
        }
        readonly property var bb: {
          if (!scr.length) return { x: 0, y: 0, w: 1920, h: 1080 }
          var x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9
          for (var i = 0; i < scr.length; i++) { x0 = Math.min(x0, scr[i].x); y0 = Math.min(y0, scr[i].y); x1 = Math.max(x1, scr[i].x + scr[i].w); y1 = Math.max(y1, scr[i].y + scr[i].h) }
          return { x: x0, y: y0, w: Math.max(1, x1 - x0), h: Math.max(1, y1 - y0) }
        }
        readonly property real sc: Math.min(cw0 / bb.w, ch0 / bb.h)
        readonly property real offX: cx0 + (cw0 - bb.w * sc) / 2
        readonly property real offY: cy0 + (ch0 - bb.h * sc) / 2
        // device boxes: grouped by side, stacked along that side
        readonly property var boxes: {
          var out = [], bySide = { left: [], right: [], top: [], bottom: [] }
          for (var i = 0; i < lm.devs.length; i++) bySide[lm.devs[i].pos].push(lm.devs[i])
          var L = offX, R = offX + bb.w * sc, T = offY, B = offY + bb.h * sc
          var mx = cx0 + cw0 / 2, my = cy0 + ch0 / 2
          for (var side in bySide) {
            var g = bySide[side], n = g.length
            for (var k = 0; k < n; k++) {
              var vert = side === "left" || side === "right"
              var bh = vert ? Math.max(16, Math.min(32, (ch0 - 4 * (n - 1)) / n)) : topH - 4
              var bw = vert ? sideW - 8 : Math.max(50, Math.min(sideW, (cw0 - 4 * (n - 1)) / n))
              var along = (k - (n - 1) / 2)
              var x = side === "left" ? Math.max(2, L - bw - 6) : side === "right" ? Math.min(width - bw - 2, R + 6) : mx - bw / 2 + along * (bw + 4)
              var y = side === "top" ? Math.max(0, T - bh - 6) : side === "bottom" ? Math.min(height - bh, B + 6) : my - bh / 2 + along * (bh + 4)
              out.push({ x: x, y: y, w: bw, h: bh, name: g[k].host, active: g[k].active, connected: g[k].connected === true })
            }
          }
          return out
        }
        Rectangle { anchors.fill: parent; radius: 10; color: "#0f1118"; border.color: "#22ffffff"; border.width: 1 }
        Repeater {
          model: pic.scr
          delegate: Rectangle {
            required property var modelData
            required property int index
            x: pic.offX + (modelData.x - pic.bb.x) * pic.sc; y: pic.offY + (modelData.y - pic.bb.y) * pic.sc
            width: modelData.w * pic.sc - 2; height: modelData.h * pic.sc - 2
            radius: 4; color: "#1c2a3d"; border.color: "#4CC2FF"; border.width: 1
            Column { anchors.centerIn: parent; spacing: 0
              Text { anchors.horizontalCenter: parent.horizontalCenter; text: Tr.t("This computer"); color: "#ffffff"; font.pixelSize: 10; visible: parent.parent.width > 70 && index === 0
                font.weight: Font.DemiBold }
              Text { textFormat: Text.PlainText; anchors.horizontalCenter: parent.horizontalCenter; text: modelData.name + " " + modelData.w + "×" + modelData.h; color: "#99ffffff"; font.pixelSize: 9; visible: parent.parent.width > 70 }
            }
          }
        }
        Repeater {
          model: pic.boxes
          delegate: Rectangle {
            required property var modelData
            x: modelData.x; y: modelData.y; width: modelData.w; height: modelData.h
            radius: 5; color: modelData.active ? "#26405f" : "#1c1f2b"; opacity: modelData.active ? 1 : 0.6
            border.color: modelData.connected ? "#46d36b" : (modelData.active ? "#ffb347" : "#44ffffff"); border.width: 1
            Text { textFormat: Text.PlainText; anchors { fill: parent; margins: 3 } text: modelData.name; color: "#ffffff"; font.pixelSize: 11; elide: Text.ElideRight
              horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
          }
        }
      }

      // ---- take the mouse back ----
      Column { visible: lm.running; width: parent.width; spacing: 4
        Row { spacing: 10
          Pill { accent: true; label: Tr.t("Take the mouse back"); onClicked: lm.takeBack() }
          Text { anchors.verticalCenter: parent.verticalCenter; color: "#99ffffff"; font.pixelSize: 11; width: 270; wrapMode: Text.Wrap
            text: Tr.t("Switches every shared computer off. Stuck on the other screen? Press ") + (lm.st ? lm.st.hotkey : Tr.t("Ctrl+Shift+Super+Alt")) + " together." }
        }
      }

      // ---- shared computers ----
      Column {
        visible: lm.running; width: parent.width; spacing: 6
        Text { color: "#77ffffff"; font.pixelSize: 11; text: lm.devs.length ? Tr.t("Shared computers") : Tr.t("No computers yet. Sharing stays off until you add one and confirm its fingerprint on both computers.") }
        Repeater {
          model: lm.devs
          delegate: Rectangle {
            id: dcard
            required property var modelData
            readonly property var dev: modelData
            width: col.width; height: dcol.height + 16; radius: 10; color: "#141722"; border.color: "#22ffffff"; border.width: 1
            Column {
              id: dcol
              x: 10; y: 8; width: parent.width - 20; spacing: 6
              Item { width: parent.width; height: 24
                Rectangle { id: light; x: 0; anchors.verticalCenter: parent.verticalCenter; width: 10; height: 10; radius: 5
                  color: !modelData.active ? "#555a66" : modelData.connected === true ? "#46d36b" : "#ffb347" }
                Text { x: 18; anchors.verticalCenter: parent.verticalCenter; color: "#ffffff"; font.pixelSize: 13; font.weight: Font.DemiBold; text: modelData.host }
                Text { x: 24 + 9 * Math.min(modelData.host.length, 18); anchors.verticalCenter: parent.verticalCenter; color: "#88ffffff"; font.pixelSize: 11
                  text: (modelData.ips.length ? modelData.ips[0] : "no IP") + ":" + modelData.port + "  ·  " + (!modelData.active ? Tr.t("off") : modelData.connected === true ? Tr.t("connected") : Tr.t("waiting for it")) }
                Pill { anchors { right: sw.left; rightMargin: 10; verticalCenter: parent.verticalCenter } height: 24
                  label: lm.confirmId === String(modelData.id) ? Tr.t("Really remove?") : Tr.t("Remove")
                  onClicked: lm.removeDev(modelData.id) }
                Sw { id: sw; anchors { right: parent.right; verticalCenter: parent.verticalCenter } on: modelData.active; onFlipped: function(v) { lm.toggleDev(modelData.id, v) } }
              }
              Row { spacing: 5
                Text { anchors.verticalCenter: parent.verticalCenter; color: "#88ffffff"; font.pixelSize: 11; text: Tr.t("Sits on the") }
                Repeater {
                  model: lm.st ? lm.st.sides : []
                  delegate: Pill { required property string modelData
                    height: 24; label: ({ left: "← left", right: "right →", top: "↑ top", bottom: "↓ bottom" })[modelData]
                    accent: dcard.dev.pos === modelData
                    onClicked: if (dcard.dev.pos !== modelData) lm.moveDev(dcard.dev.id, modelData) }
                }
              }
              Column { visible: modelData.active && modelData.connected !== true; width: parent.width; spacing: 4
                Text { width: parent.width; wrapMode: Text.Wrap; color: "#99ffffff"; font.pixelSize: 11
                  text: Tr.t("Not reachable yet. Check Lan Mouse is running there and, if you use the ufw firewall, run this on this computer (SnapDock never runs sudo):") }
                CodeBox { code: modelData.ufw ? modelData.ufw : "" }
              }
            }
          }
        }
      }

      // ---- add a computer ----
      Column {
        visible: lm.running; width: parent.width; spacing: 6
        Pill { label: lm.adding ? Tr.t("Close") : Tr.t("Add a computer"); accent: !lm.adding; onClicked: lm.adding = !lm.adding }
        Column {
          visible: lm.adding; width: parent.width; spacing: 6
          Text { width: parent.width; wrapMode: Text.Wrap; color: "#ccffffff"; font.pixelSize: 12
            text: Tr.t("1. Give the other computer this computer's fingerprint (it proves it is you):") }
          CodeBox { code: lm.thisFp; copyable: lm.st && lm.st.has_wl_copy && lm.thisFp !== "" }
          Text { visible: lm.st && !lm.st.has_wl_copy; color: "#99ffffff"; font.pixelSize: 11; text: Tr.t("wl-copy is not installed, so there is no Copy button: select the text and copy it.") }
          Text { width: parent.width; wrapMode: Text.Wrap; color: "#ccffffff"; font.pixelSize: 12
            text: Tr.t("2. On the other computer, run this one line (SnapDock can only trust the other side from here — it can't reach into that computer):") }
          CodeBox { code: lm.authCmd }
          Text { width: parent.width; wrapMode: Text.Wrap; color: "#ccffffff"; font.pixelSize: 12
            text: Tr.t("3. Fill in the other computer, then Add. Its fingerprint is shown by Lan Mouse there; any capitalisation works, it is saved in lower case.") }
          Field { id: nameIn; width: parent.width; hint: "Name (e.g. devpc)"; bad: text.length > 0 && !lm.nameOk }
          Field { id: ipIn; width: parent.width; hint: "Its IP address"; bad: text.length > 0 && !lm.ipOk
            onTextChanged: { lm.myIp = ""; if (lm.ipOk) ipTimer.restart() } }
          Field { id: fpIn; width: parent.width; hint: "Its fingerprint (aa:bb:cc:… 32 pairs)"; bad: text.length > 0 && lm.theirFp === "" }
          Text { visible: lm.theirFp !== ""; width: parent.width; wrapMode: Text.WrapAnywhere; color: "#88ffffff"; font.pixelSize: 10; font.family: "monospace"; text: Tr.t("will be saved as ") + lm.theirFp }
          Row { spacing: 5
            Text { anchors.verticalCenter: parent.verticalCenter; color: "#88ffffff"; font.pixelSize: 11; text: Tr.t("It sits on the") }
            Repeater { model: lm.st ? lm.st.sides : []
              delegate: Pill { required property string modelData; height: 24
                label: ({ left: "← left", right: "right →", top: "↑ top", bottom: "↓ bottom" })[modelData]; accent: lm.newSide === modelData
                onClicked: lm.newSide = modelData } }
          }
          Pill { accent: true; opacity: lm.nameOk && lm.ipOk && lm.theirFp !== "" ? 1 : 0.4; label: Tr.t("Add this computer")
            onClicked: if (lm.nameOk && lm.ipOk && lm.theirFp !== "") lm.addComputer() }
          Text { width: parent.width; wrapMode: Text.Wrap; color: "#ccffffff"; font.pixelSize: 12
            text: Tr.t("4. Firewall. If either computer uses ufw, each one needs a rule that needs your password, so you run it. On this computer:") }
          CodeBox { code: lm.ufwHere !== "" ? lm.ufwHere : "sudo ufw allow from <its IP> to any port " + lm.thisPort + " proto udp"; copyable: lm.ufwHere !== "" }
          Text { width: parent.width; wrapMode: Text.Wrap; color: "#ccffffff"; font.pixelSize: 12; text: Tr.t("On the other computer:") }
          CodeBox { code: lm.ufwThere !== "" ? lm.ufwThere : "sudo ufw allow from <this computer's IP> to any port 4242 proto udp"; copyable: lm.ufwThere !== "" }
        }
      }

      // ---- autostart (opt-in) ----
      Column {
        visible: lm.installed; width: parent.width; spacing: 6
        Item { width: parent.width; height: 24
          Text { anchors.verticalCenter: parent.verticalCenter; color: "#ffffff"; font.pixelSize: 13; text: Tr.t("Start Lan Mouse when I log in") }
          Sw { anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            on: lm.st ? (lm.st.autostart.on || lm.st.autostart.other_unit !== null) : false
            enabledSw: lm.st !== null && lm.st.autostart.other_unit === null
            onFlipped: function(v) { lm.setAutostart(v) } }
        }
        Text { width: parent.width; wrapMode: Text.Wrap; color: "#99ffffff"; font.pixelSize: 11; text: lm.st ? lm.st.autostart.note : "" }
        Text { visible: lm.st !== null && lm.st.autostart.other_unit === null; color: "#77ffffff"; font.pixelSize: 11
          text: Tr.t("The file this switch writes (") + (lm.st ? lm.st.autostart.unit_path : "") + "):" }
        CodeBox { visible: lm.st !== null && lm.st.autostart.other_unit === null; code: lm.st ? lm.st.autostart.unit_text : ""; copyable: false }
      }

      // ---- plain notes ----
      Column { visible: lm.st !== null; width: parent.width; spacing: 4
        Repeater { model: lm.st ? lm.st.notes : []
          delegate: Text { required property string modelData; width: col.width; wrapMode: Text.Wrap; color: "#88ffffff"; font.pixelSize: 11; text: "• " + modelData } }
      }

      // ---- result / error line ----
      Text { visible: lm.msg !== ""; width: parent.width; wrapMode: Text.Wrap; font.pixelSize: 12; color: lm.msgOk ? "#46d36b" : "#ff8080"; text: lm.msg }
    }
  }
}
