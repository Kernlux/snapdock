// The one-time voice question, shown by Search and by Help (same wording, same answers, one place).
// Shown only when `sd-voice status` says needs_choice: this computer is too slow for private on-device voice.
// "Yes" is the ONLY thing that can ever turn cloud voice on, and it is remembered per provider. Nothing is sent by showing this.
import QtQuick

Rectangle {
  id: vc
  required property var root
  property var st: null                 // sd-voice status
  signal answered()
  visible: st !== null && st.needs_choice === true
  height: visible ? col.height + 20 : 0
  radius: 12; color: "#262014"; border.color: "#ffb347"

  Cmd { id: choose; root: vc.root; tag: "voice-choose"; onDone: function(d, ok) { vc.answered() } }
  function answer(what) { choose.run(["sd-voice", "choose", what, vc.st ? vc.st.provider : "groq"]) }

  Column {
    id: col; x: 12; y: 10; width: parent.width - 24; spacing: 8
    Text { width: parent.width; wrapMode: Text.Wrap; color: "#ffcf8a"; font.pixelSize: 13; font.weight: Font.DemiBold
           text: vc.st ? vc.st.prompt : "" }
    Text { width: parent.width; wrapMode: Text.Wrap; color: "#ddd"; font.pixelSize: 11
           text: Tr.t("Only a short recording (up to 12 seconds) is sent, only while you hold the microphone, over a secure connection, with your own key from Settings. Nothing is sent until you also add that key.") }
    Row { spacing: 8
      Rectangle { width: 70; height: 30; radius: 15; color: "#2457d6"; Text { anchors.centerIn: parent; text: Tr.t("Yes"); color: "#fff"; font.pixelSize: 12 }
        MouseArea { anchors.fill: parent; onClicked: vc.answer("cloud") } }
      Rectangle { width: 70; height: 30; radius: 15; color: "#33ffffff"; Text { anchors.centerIn: parent; text: "No"; color: "#fff"; font.pixelSize: 12 }
        MouseArea { anchors.fill: parent; onClicked: vc.answer("no-cloud") } }
      Rectangle { width: 130; height: 30; radius: 15; color: "#33ffffff"; Text { anchors.centerIn: parent; text: Tr.t("Use typing only"); color: "#fff"; font.pixelSize: 12 }
        MouseArea { anchors.fill: parent; onClicked: vc.answer("typing") } }
    }
  }
}
