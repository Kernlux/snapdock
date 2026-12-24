// Power: sleep / restart / shut down / log out. Each needs a confirm click
// (second click on the same row) so nothing destructive fires by accident.
import QtQuick
import Quickshell
import Quickshell.Io

Card {
  id: pm
  required property var root
  property string armed: ""
  title: Tr.t("Power")
  slim: true
  cw: Math.round(Math.min(180, Where.menuW + 26)); ch: Math.max(250, 64 + pcol.implicitHeight)          // as wide as the dock allows
  onOpenChanged: armed = ""
  readonly property var actions: [
    { id: "sleep",   label: Tr.t("Sleep"),     cmd: ["systemctl", "suspend"] },
    { id: "restart", label: Tr.t("Restart"),   cmd: ["systemctl", "reboot"] },
    { id: "shutdown", label: Tr.t("Shut down"), cmd: ["systemctl", "poweroff"] },
    { id: "logout",  label: Tr.t("Log out"),   cmd: ["hyprctl", "dispatch", "exit"] }
  ]
  function fire(a) { root.log("power: " + a.id); runner.command = a.cmd; runner.running = true; open = false }
  MenuGlide { id: glide; visible: Where.glassMenus; rtl: Where.rtl }
  Column {
    id: pcol
    LayoutMirroring.enabled: Where.rtl && Where.glassMenus; LayoutMirroring.childrenInherit: true
    anchors.fill: parent; spacing: 8
    Repeater {
      model: pm.actions
      delegate: Rectangle {
        id: prow
        required property var modelData
        required property int index
        readonly property bool lit: Where.glassMenus && glide.hot === prow
        opacity: pm.rowAmt(index + 1)
        width: parent.width; height: Math.max(Where.glassMenus ? Where.rowH + 4 : 38, ptxt.implicitHeight + 16, ptxt.lineCount > 1 ? 48 : 0); radius: 9
        color: pm.armed === modelData.id ? "#7a2a2a" : (Where.glassMenus ? "transparent" : "#1c1f2b")
        border.color: Where.glassMenus ? "#1fffffff" : "#33ffffff"; border.width: 1
        MenuGlyph { visible: Where.glassMenus && true; anchors { left: parent.left; leftMargin: Where.slotCX - 9; verticalCenter: parent.verticalCenter } lit: prow.lit; checked: pm.armed === modelData.id; danger: modelData.id === "shutdown" || modelData.id === "logout" }
        Text { textFormat: Text.PlainText; anchors { left: parent.left; leftMargin: Where.glassMenus ? Where.textX : 8; right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter } id: ptxt; horizontalAlignment: Where.glassMenus ? Text.AlignLeft : Text.AlignHCenter; wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight; color: "#ffffff"; font.pixelSize: 14; text: pm.armed === modelData.id ? "Click again to " + modelData.label.toLowerCase() : modelData.label
          opacity: Where.glassMenus ? (prow.lit ? 0.92 + 0.08 * glide.arrive : 0.92) : 1 }
        MouseArea { anchors.fill: parent; hoverEnabled: true
          onContainsMouseChanged: if (Where.glassMenus) { if (containsMouse) glide.enter(prow, modelData.id === "shutdown" || modelData.id === "logout"); else glide.leave(prow) }
          onClicked: { if (pm.armed === modelData.id) pm.fire(modelData); else pm.armed = modelData.id } }
      }
    }
  }
  Process { id: runner; stderr: StdioCollector { onStreamFinished: if (text.length) pm.root.log("power stderr: " + text.trim()) } }
}
