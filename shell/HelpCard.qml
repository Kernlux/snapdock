// Help card: the offline Guide (always works) and, if the user turned it on, the Help helper (an AI that answers ONLY from the guide).
//   * Search box -> ranked guide pages (sd-help search). Click a page to read it. No network, no AI.
//   * "Ask" sends the question: with the helper OFF, or no key, or offline, you get the closest guide page (never an error wall).
//   * With the helper ON and a hosted provider, the first Ask shows EXACTLY what would leave this computer, to whom, and waits for
//     "Send". Nothing is sent without that click, for every question.
//   * The model's answer is shown as plain text. It cannot run commands, open links or change settings: nothing here reads it as code.
//   * Voice: hold the microphone to speak the question (the same engine choice as voice search: local only unless approved).
// Nothing is loaded until the card is opened; nothing runs in the background.
import QtQuick
import Quickshell
import Quickshell.Io

Card {
  id: hc
  required property var root
  title: Tr.t("Help")
  cw: 460; ch: Math.min(700, (Quickshell.screens.length ? Quickshell.screens[0].height : 900) - 160)

  property string q: ""
  property var results: []            // [{file,title,summary,excerpt}]
  property string page: ""            // open guide page file name
  property string pageText: ""
  property string pageTitle: ""
  property var answer: null           // result of ask
  property var pending: null          // { preview } waiting for the user's OK to send
  property bool thinking: false
  property var st: null               // sd-help status
  property string note: ""
  property bool listening: false

  readonly property bool helperReady: st !== null && st.ready === true
  property var voiceSt: null
  readonly property bool micShown: root.settingsRaw && root.settingsRaw.voice === true && voiceReady && !(voiceSt && voiceSt.needs_choice)
  property bool voiceReady: false

  onOpenChanged: if (open) { q = ""; results = []; page = ""; answer = null; pending = null; note = ""; cmdStatus.run(["sd-help", "status"]); cmdVoice.run(["sd-voice", "status"]); cmdSearch.run(["sd-help", "search", "start here"]) ; box.forceActiveFocus() }

  Cmd { id: cmdStatus; root: hc.root; tag: "help-status"; onDone: function(d, ok) { if (ok && d) hc.st = d } }
  Cmd { id: cmdVoice; root: hc.root; tag: "help-voice-status"; onDone: function(d, ok) { hc.voiceSt = ok ? d : null; hc.voiceReady = ok && d && d.mic === true } }
  Cmd { id: cmdCancel; root: hc.root; tag: "help-listen-cancel"; wantJson: false }
  Cmd { id: cmdSearch; root: hc.root; tag: "help-search"; onDone: function(d, ok) { if (ok && d && d.results) hc.results = d.results } }
  Cmd { id: cmdPage; root: hc.root; tag: "help-page"; onDone: function(d, ok) { if (ok && d && d.ok) hc.pageText = d.text; else hc.pageText = "That page could not be read." } }
  Cmd { id: cmdAsk; root: hc.root; tag: "help-ask"
    onDone: function(d, ok) {
      hc.thinking = false
      if (!ok || !d) { hc.note = "Something went wrong, but the guide still works: try the search above."; return }
      if (d.needs_confirm) { hc.pending = d; hc.answer = null; return }
      hc.pending = null; hc.answer = d; hc.results = d.hits || hc.results
    } }
  Cmd { id: cmdListen; root: hc.root; tag: "help-listen"
    onDone: function(d, ok) {
      hc.listening = false
      if (ok && d && d.ok && d.text) { hc.q = d.text; box.text = d.text; hc.runSearch(); hc.note = "" }
      else if (d && d.cancelled) hc.note = "Cancelled. Nothing was kept and nothing was sent."
      else hc.note = (d && d.error) ? d.error : "I could not hear that."
    } }
  Cmd { id: cmdStop; root: hc.root; tag: "help-listen-stop"; wantJson: false }

  function runSearch() { var t = q.trim(); if (t.length < 2) { cmdSearch.run(["sd-help", "search", "start here"]); return } page = ""; answer = null; pending = null; cmdSearch.run(["sd-help", "search", t]) }
  function openPage(f, title) { page = f; pageTitle = title; pageText = "…"; cmdPage.run(["sd-help", "page", f]) }
  function ask(confirmed) { var t = q.trim(); if (t.length < 2) return; page = ""; thinking = true; note = ""; cmdAsk.run(confirmed ? ["sd-help", "ask", t, "--yes-send"] : ["sd-help", "ask", t]) }
  function micDown() { if (!micShown || listening) return; note = ""; listening = cmdListen.run(["sd-voice", "listen", "10"]) }
  function micUp() { if (listening) cmdStop.run(["sd-voice", "stop"]) }

  Column {
    anchors { fill: parent; margins: 14 }
    spacing: 10

    Row {
      width: parent.width; spacing: 8
      Rectangle {
        width: parent.width - (hc.micShown ? 150 : 98); height: 38; radius: 19; color: "#cc1c1f2b"; border.color: "#33ffffff"
        TextInput {
          id: box
          anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
          verticalAlignment: TextInput.AlignVCenter; color: "#ffffff"; font.pixelSize: 14; clip: true
          onTextChanged: { hc.q = text; deb.restart() }
          Keys.onReturnPressed: { if (hc.helperReady || hc.st) hc.ask(false); }
          Keys.onEscapePressed: { if (hc.listening) { cmdCancel.run(["sd-voice", "cancel"]); return } if (text.length > 0) text = ""; else hc.open = false }
          Text { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; color: "#66ffffff"; font.pixelSize: 14; visible: box.text.length === 0 && !box.activeFocus; text: Tr.t("Search the guide, or ask a question") }
        }
      }
      Rectangle {   // hold to talk
        visible: hc.micShown; width: 44; height: 38; radius: 19
        color: hc.listening ? "#e8343a" : (mic.containsMouse ? "#33ffffff" : "#1fffffff"); border.color: "#33ffffff"
        Text { anchors.centerIn: parent; text: hc.listening ? "●" : "🎙"; color: "#fff"; font.pixelSize: 16 }
        MouseArea { id: mic; anchors.fill: parent; hoverEnabled: true; onPressed: hc.micDown(); onReleased: hc.micUp() }
      }
      Rectangle {
        width: 82; height: 38; radius: 19; color: ask.containsMouse ? "#2f6bff" : "#2457d6"; opacity: hc.q.trim().length > 1 ? 1 : 0.5
        Text { anchors.centerIn: parent; text: Tr.t("Ask"); color: "#fff"; font.pixelSize: 13; font.weight: Font.DemiBold }
        MouseArea { id: ask; anchors.fill: parent; hoverEnabled: true; onClicked: hc.ask(false) }
      }
    }
    Timer { id: deb; interval: 220; onTriggered: hc.runSearch() }

    VoiceChoice { width: parent.width; root: hc.root; st: hc.voiceSt; onAnswered: cmdVoice.run(["sd-voice", "status"]) }

    // status line: what "Ask" will do
    Text {
      width: parent.width; wrapMode: Text.Wrap; font.pixelSize: 11; color: hc.listening && hc.voiceSt && hc.voiceSt.active === "cloud" ? "#ffb347" : "#88ffffff"
      text: hc.listening ? (hc.voiceSt && hc.voiceSt.active === "cloud" ? "Listening… your voice is sent to " + hc.voiceSt.who + " when you let go. Esc cancels." : Tr.t("Listening… on this computer. Esc cancels."))
          : hc.thinking ? "Thinking…" : hc.note !== "" ? hc.note
          : hc.st === null ? ""
          : hc.helperReady ? (hc.st.leaves_computer ? "Helper is on (" + hc.st.who + "). Your question and a few guide paragraphs leave this computer only after you press Send."
                                                   : "Helper is on (" + hc.st.who + ", on this computer). Nothing leaves it.")
          : "Ask shows the closest guide page. The AI helper is off" + (hc.st.enabled ? " until you add your own key in Settings." : "; you can turn it on in Settings.")
    }

    // ---- confirm what would be sent ----
    Rectangle {
      visible: hc.pending !== null
      width: parent.width; height: pcol.height + 20; radius: 12; color: "#262014"; border.color: "#ffb347"
      Column {
        id: pcol; x: 12; y: 10; width: parent.width - 24; spacing: 6
        Text { width: parent.width; wrapMode: Text.Wrap; color: "#ffcf8a"; font.pixelSize: 13; font.weight: Font.DemiBold
               text: hc.pending ? "Send this to " + hc.pending.who + "? It leaves your computer." : "" }
        Text { width: parent.width; wrapMode: Text.Wrap; color: "#ddd"; font.pixelSize: 11; maximumLineCount: 7; elide: Text.ElideRight
               text: hc.pending && hc.pending.preview ? "Your question: " + hc.q.trim() + "\n+ " + Math.max(1, Math.round(hc.pending.preview.chars / 1000)) + " KB of text from the SnapDock guide.\nNo files, settings, names or paths." : "" }
        Row { spacing: 8
          Rectangle { width: 90; height: 30; radius: 15; color: "#2457d6"; Text { anchors.centerIn: parent; text: Tr.t("Send"); color: "#fff"; font.pixelSize: 12 }
            MouseArea { anchors.fill: parent; onClicked: { hc.pending = null; hc.ask(true) } } }
          Rectangle { width: 110; height: 30; radius: 15; color: "#33ffffff"; Text { anchors.centerIn: parent; text: Tr.t("Don't send"); color: "#fff"; font.pixelSize: 12 }
            MouseArea { anchors.fill: parent; onClicked: { var d = hc.pending; hc.pending = null; hc.answer = d } } }
        }
      }
    }

    // ---- answer (plain text only) ----
    Rectangle {
      visible: hc.answer !== null && hc.page === ""
      width: parent.width; height: acol.height + 20; radius: 12; color: "#16202e"; border.color: "#334c6fa0"
      Column {
        id: acol; x: 12; y: 10; width: parent.width - 24; spacing: 6
        Text { width: parent.width; wrapMode: Text.Wrap; color: "#9fd2ff"; font.pixelSize: 11
               text: hc.answer ? (hc.answer.mode === "ai" ? "Answer from the guide, written by " + hc.answer.who : "From the guide" + (hc.answer.why ? "  (" + hc.answer.why + ")" : "")) : "" }
        Text { width: parent.width; wrapMode: Text.Wrap; color: "#fff"; font.pixelSize: 13; textFormat: Text.PlainText; text: hc.answer ? hc.answer.answer : "" }
      }
    }

    // ---- results / page ----
    Item {
      width: parent.width; height: parent.height - 120
      Flickable {
        visible: hc.page === ""
        anchors.fill: parent; clip: true; contentHeight: rcol.height
        Column {
          id: rcol; width: parent.width; spacing: 6
          Repeater {
            model: hc.results
            delegate: Rectangle {
              required property var modelData
              width: rcol.width; height: rt.height + 18; radius: 10; color: rm.containsMouse ? "#222a3b" : "#161a24"; border.color: "#22ffffff"
              Column {
                id: rt; x: 12; y: 9; width: parent.width - 24; spacing: 2
                Text { textFormat: Text.PlainText; width: parent.width; text: modelData.title; color: "#fff"; font.pixelSize: 13; font.weight: Font.DemiBold; elide: Text.ElideRight }
                Text { width: parent.width; text: modelData.excerpt || modelData.summary; color: "#99ffffff"; font.pixelSize: 11; wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight; textFormat: Text.PlainText }
              }
              MouseArea { id: rm; anchors.fill: parent; hoverEnabled: true; onClicked: hc.openPage(modelData.file, modelData.title) }
            }
          }
          Text { visible: hc.results.length === 0 && hc.q.trim().length > 1 && !hc.thinking; width: rcol.width; wrapMode: Text.Wrap; color: "#99ffffff"; font.pixelSize: 12
                 text: Tr.t("Nothing in the guide matches. Try other words, like “snap”, “radio”, “monitor” or “screenshot”.") }
        }
      }
      Column {
        visible: hc.page !== ""
        anchors.fill: parent; spacing: 6
        Row { spacing: 8
          Rectangle { width: 70; height: 28; radius: 14; color: "#33ffffff"; Text { anchors.centerIn: parent; text: Tr.t("‹ Back"); color: "#fff"; font.pixelSize: 12 }
            MouseArea { anchors.fill: parent; onClicked: hc.page = "" } }
          Text { anchors.verticalCenter: parent.verticalCenter; text: hc.pageTitle; color: "#fff"; font.pixelSize: 14; font.weight: Font.DemiBold }
        }
        Flickable {
          width: parent.width; height: parent.height - 40; clip: true; contentHeight: pg.height
          Text { id: pg; width: parent.width - 6; wrapMode: Text.Wrap; color: "#e6ebf5"; font.pixelSize: 12; lineHeight: 1.15; textFormat: Text.PlainText; text: hc.pageText }
        }
      }
    }
  }
}
