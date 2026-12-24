// Dock looks card: a PICTURE of every dock look (Classic, Glass A, B, C, WAVE, then More looks), one tap applies a look to the dock AND the menus.
// Opened from right-click on the dock ("Dock looks...") and, once after an update, as a notice ("New dock looks: Wave, Glass A, B, C. Try them")
// with a "Keep Classic" button. The notice only shows the pictures and two buttons; it never runs anything.
import QtQuick

Card {
  id: lc
  required property var root
  property bool notice: false           // opened by itself after an update (shown once)
  title: notice ? Tr.t("New dock looks") : Tr.t("Dock looks")
  cw: 470; ch: notice ? 470 : 420
  onOpenChanged: if (!open) notice = false

  Text {
    id: lead
    visible: lc.notice
    textFormat: Text.PlainText
    anchors { top: parent.top; left: parent.left; right: parent.right }
    wrapMode: Text.WordWrap
    text: Tr.t("New dock looks: Wave, Glass A, B and C. Tap a picture to try it on your dock and menus. Nothing changes until you tap one.")
    color: "#ccffffff"; font.pixelSize: 13
  }
  Flickable {
    id: fl
    anchors { top: lc.notice ? lead.bottom : parent.top; topMargin: lc.notice ? 12 : 0; left: parent.left; right: parent.right; bottom: lc.notice ? keep.top : parent.bottom; bottomMargin: lc.notice ? 10 : 0 }
    contentHeight: pk.height + 4; clip: true
    DockLookPicker { id: pk; root: lc.root; family: true; width: parent.width - 4 }
  }
  Pill {
    id: keep
    visible: lc.notice
    anchors { bottom: parent.bottom; left: parent.left }
    label: lc.root.dockStyle === "classic" ? Tr.t("Keep Classic") : Tr.t("Back to Classic")
    onClicked: { if (lc.root.dockStyle !== "classic") lc.root.settingsCmd(["set", "glassFamily", "classic"]); lc.open = false }
  }
  Pill {
    visible: lc.notice
    anchors { bottom: parent.bottom; right: parent.right }
    label: Tr.t("Close")
    onClicked: lc.open = false
  }
}
