// A right-click menu, used inside every card and by the dock's own icons.
//   ctx.show(x, y, "Title", [ { label: "Do it", sub: "hint", run: function() {...} }, { sep: true }, { label: "Danger", danger: true, run: ... } ])
// Click anywhere else, press Esc, or pick an entry to close it. Always stays inside its parent (never off-screen).
// It owns no timers and does nothing while hidden.
import QtQuick

Item {
  id: m
  visible: false
  z: 100
  property var entries: []
  property string title: ""
  property real px: 0
  property real py: 0
  readonly property bool shown: visible
  function show(x, y, t, e) { title = t || ""; entries = e || []; px = x; py = y; visible = true; forceActiveFocus() }
  function hide() { visible = false }
  focus: visible
  Keys.onEscapePressed: m.hide()

  MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onPressed: function(e) { e.accepted = true; m.hide() } }

  Rectangle {
    id: box
    width: Math.min(232, Where.menuW)           // as wide as the dock allows (long labels wrap), never wider than before
    height: col.implicitHeight + 12
    x: Math.max(6, Math.min(m.width - width - 6, m.px))
    y: Math.max(6, Math.min(m.height - height - 6, m.py))
    radius: 12
    color: Where.glassMenus ? "transparent" : "#f4181a24"; border.color: "#44ffffff"; border.width: Where.glassMenus ? 0 : 1
    Rectangle { visible: !Where.glassMenus; anchors.fill: parent; anchors.margins: -1; z: -1; radius: 13; color: "#55000000" }   // soft edge so it lifts off the card
    LayoutMirroring.enabled: Where.rtl && Where.glassMenus; LayoutMirroring.childrenInherit: true
    MenuGlass { anchors.fill: parent; visible: Where.glassMenus; edge: Where.edge; z: -1 }
    MenuGlide { id: glide; visible: Where.glassMenus; rtl: Where.rtl }
    Column {
      id: col
      x: 6; y: 6; width: parent.width - 12; spacing: 2
      Text { visible: m.title !== ""; width: parent.width; horizontalAlignment: Text.AlignLeft; leftPadding: (Where.glassMenus && Where.rtl) ? 0 : (Where.glassMenus ? Where.textX : 8); rightPadding: (Where.glassMenus && Where.rtl) ? Where.textX : 0; topPadding: 2; bottomPadding: 4; wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight
        text: m.title; color: "#99ffffff"; font { pixelSize: 11; weight: Font.DemiBold } }
      Repeater {
        model: m.entries
        delegate: Item {
          id: row
          required property var modelData
          readonly property bool isSep: modelData.sep === true
          readonly property bool off: modelData.disabled === true
          readonly property bool lit: Where.glassMenus && glide.hot === row
          width: col.width; height: isSep ? 9 : Math.max(Where.glassMenus ? Where.rowH : 28, ml.need)
          Rectangle { visible: row.isSep; anchors.centerIn: parent; width: parent.width - 16; height: 1; color: "#22ffffff" }
          Rectangle { visible: !row.isSep; anchors.fill: parent; radius: 8
            color: rm.containsMouse && !row.off && !Where.glassMenus ? (modelData.danger ? "#55ff5555" : "#2a3346") : "transparent" }
          MenuLabel { id: ml; visible: !row.isSep; anchors.fill: parent; lead: Where.glassMenus ? Where.textX : 10; label: modelData.label || ""; sub: modelData.sub || ""; danger: modelData.danger === true; off: row.off
            labelOpacity: Where.glassMenus ? (row.lit ? 0.92 + 0.08 * glide.arrive : 0.92) : 1; subOpacity: Where.glassMenus ? (row.lit ? 0.66 + 0.34 * glide.arrive : 0.66) : 1 }
          MenuGlyph { visible: Where.glassMenus && !row.isSep; anchors { left: parent.left; leftMargin: Where.slotCX - 9; verticalCenter: parent.verticalCenter } lit: row.lit; checked: (modelData.sub || "").indexOf("\u2713") >= 0; danger: modelData.danger === true }
          MouseArea { id: rm; visible: !row.isSep; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: row.off ? Qt.ArrowCursor : Qt.PointingHandCursor
            onContainsMouseChanged: if (Where.glassMenus && !row.off) { if (containsMouse) glide.enter(row, modelData.danger === true); else glide.leave(row) }
            onClicked: { if (row.off) return; m.hide(); if (modelData.run) { try { modelData.run() } catch (e) { console.log("[snapdock] menu action failed: " + e) } } } }
        }
      }
    }
  }
}
