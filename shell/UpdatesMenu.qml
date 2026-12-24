// The right-click menu on the Omarchy Store icon: three lines, each with its own count and its own "Check now".
//   Omarchy Store update       the Store app itself
//   App updates                only apps you already have (hover a line, or open it, to see their names)
//   Omarchy system updates     Omarchy's own read-only check
// A line with nothing waiting says "up to date" in plain text (no colour, no icon change). Then: Check all now, Open updates in the Store.
// Nothing here installs anything. Clicking a line shows what is pending and tells you to run the updater yourself where that applies.
// Pure view over `root.updData` (sd-updates status) + three actions; it owns no timers and runs nothing while hidden.
import QtQuick

Item {
  id: um
  required property var root
  property string shown: ""            // which group's details are open: "" | "store" | "apps" | "system"
  readonly property var d: (root && root.updData) ? root.updData : ({})
  readonly property var g: (d && d.groups) ? d.groups : ({ store: 0, apps: 0, system: 0 })
  implicitWidth: Math.min(320, Where.menuW)        // set by the dock (about 1.6 x its thickness); long words wrap
  property var col0: null                 // QA: the row column (menu geometry)
  implicitHeight: col.implicitHeight + 16

  function plural(n, one, many) { return n + " " + (n === 1 ? one : many) }
  function line(group) {
    if (root && root.updChecking && root.updCheckingGroup === group) return "checking…"
    if (!d || (!d.ok && !d.checked_at)) return "not checked yet"
    var n = g[group] || 0
    if (n === 0) return "up to date"
    if (group === "store") return "update available" + (d && d.store && d.store.latest ? "  (" + d.store.installed + " → " + d.store.latest + ")" : "")
    return plural(n, "update", "updates")
  }
  function names(group) {
    if (!d) return []
    if (group === "apps") return (d.apps || []).map(function(a) { return a.name + "   " + a.installed + " → " + a.latest })
    if (group === "system") return d.system || []
    if (group === "store") return d.store && d.store.count ? ["Omarchy Store   " + d.store.installed + " → " + d.store.latest] : []
    return []
  }

  Rectangle {
    anchors.fill: parent; radius: 14; color: Where.glassMenus ? "transparent" : "#ee1a1c26"; border.color: "#33ffffff"; border.width: Where.glassMenus ? 0 : 1
    LayoutMirroring.enabled: um.root && um.root.rtl && Where.glassMenus; LayoutMirroring.childrenInherit: true
    MenuGlass { anchors.fill: parent; visible: Where.glassMenus; edge: Where.edge; z: -1 }
    MenuGlide { id: glide; visible: Where.glassMenus; rtl: um.root && um.root.rtl }
    Column {
      id: col
      Component.onCompleted: um.col0 = col
      x: 8; y: 8; width: parent.width - 16; spacing: 4
      Text { text: Tr.t("Updates"); color: "#ffffff"; font.pixelSize: 13; font.weight: Font.DemiBold; leftPadding: 4 }
      Text { visible: !!d && !!d.problem && !d.ok; text: Tr.t("Last check did not finish (offline?). Showing nothing."); color: "#99ffffff"; font.pixelSize: 11; leftPadding: 4; width: parent.width; wrapMode: Text.Wrap }

      Repeater {
        model: [ { id: "store", title: Tr.t("Omarchy Store update") }, { id: "apps", title: Tr.t("App updates") }, { id: "system", title: Tr.t("Omarchy system updates") } ]
        delegate: Column {
          id: row
          required property var modelData
          width: col.width; spacing: 2
          readonly property int n: g[modelData.id] || 0
          Item {
            id: urow
            width: parent.width; height: 8 + utxt.implicitHeight + 6 + 26 + 8      // the name and state, then this line's "Check now" under them
            readonly property bool lit: Where.glassMenus && glide.hot === urow
            Rectangle { anchors.fill: parent; radius: 9; color: Where.glassMenus ? "transparent" : (rowMa.containsMouse ? "#2a3346" : "#1c1f2b"); border.color: Where.glassMenus ? "#14ffffff" : "#22ffffff"; border.width: 1 }
            MenuGlyph { visible: Where.glassMenus && true; anchors { left: parent.left; leftMargin: Where.slotCX - 9; top: parent.top; topMargin: 8 } lit: urow.lit; checked: row.n === 0; danger: false }
            Column {
              id: utxt
              anchors { left: parent.left; leftMargin: Where.glassMenus ? Where.textX : 10; right: parent.right; rightMargin: 8; top: parent.top; topMargin: 8 }
              spacing: 1
              opacity: Where.glassMenus ? (urow.lit ? 0.92 + 0.08 * glide.arrive : 0.92) : 1
              Text { textFormat: Text.PlainText; text: row.modelData.title; color: "#ffffff"; font.pixelSize: 12; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight; width: parent.width; horizontalAlignment: Text.AlignLeft }
              Text { text: um.line(row.modelData.id); color: row.n > 0 ? "#ffb4a8" : "#99ffffff"; font.pixelSize: 11; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight; width: parent.width; horizontalAlignment: Text.AlignLeft }
            }
            Rectangle {
              id: chk
              z: 2
              anchors { left: parent.left; leftMargin: Where.glassMenus ? Where.textX : 10; bottom: parent.bottom; bottomMargin: 8 }
              width: 84; height: 26; radius: 13; color: chkMa.containsMouse ? "#3a4a6a" : "#2b3142"
              Text { anchors.centerIn: parent; text: Tr.t("Check now"); color: "#fff"; font.pixelSize: 11 }
              MouseArea { id: chkMa; anchors.fill: parent; hoverEnabled: true; onClicked: um.root.checkUpdatesGroup(row.modelData.id) }
            }
            MouseArea { id: rowMa; anchors.fill: parent; hoverEnabled: true
              onContainsMouseChanged: if (Where.glassMenus) { if (containsMouse) glide.enter(urow, false); else glide.leave(urow) }
              onClicked: um.shown = (um.shown === row.modelData.id ? "" : row.modelData.id) }
          }
          // the names (hover list / details): only for a group that has something
          Column {
            visible: um.shown === row.modelData.id && row.n > 0
            width: parent.width; spacing: 3; topPadding: 2; bottomPadding: 6
            Repeater {
              model: um.shown === row.modelData.id ? um.names(row.modelData.id).slice(0, 12) : []
              delegate: Text { required property var modelData; text: "•  " + modelData; color: "#e3f1f7"; font.pixelSize: 12; width: col.width - 12; leftPadding: 12; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight; horizontalAlignment: Text.AlignLeft }
            }
            Text { visible: um.names(row.modelData.id).length > 12; text: "+ " + (um.names(row.modelData.id).length - 12) + " more, in the Store"; color: "#99ffffff"; font.pixelSize: 11; leftPadding: 10 }
            Text {
              visible: row.modelData.id === "system"
              width: col.width - 12; leftPadding: 10; wrapMode: Text.Wrap; color: "#ffcf8a"; font.pixelSize: 11
              text: Tr.t("SnapDock does not install updates. To update Omarchy, run it yourself in a terminal: omarchy-update")
            }
          }
        }
      }

      Item { width: 1; height: 2 }
      Column {
        width: parent.width; spacing: 6
        Rectangle { width: parent.width; height: Math.max(30, t1.implicitHeight + 14); radius: 15; color: allMa.containsMouse ? "#3a4a6a" : "#2b3142"
          Text { id: t1; anchors { verticalCenter: parent.verticalCenter; left: parent.left; right: parent.right; leftMargin: 10; rightMargin: 10 } horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
            text: (um.root && um.root.updChecking) ? Tr.t("Checking…") : Tr.t("Check all now"); color: "#fff"; font.pixelSize: 12 }
          MouseArea { id: allMa; anchors.fill: parent; hoverEnabled: true; onClicked: um.root.checkUpdatesGroup("") } }
        Rectangle { width: parent.width; height: Math.max(30, t2.implicitHeight + 14); radius: 15; color: opMa.containsMouse ? "#2f6bff" : "#2457d6"
          Text { id: t2; anchors { verticalCenter: parent.verticalCenter; left: parent.left; right: parent.right; leftMargin: 10; rightMargin: 10 } horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
            text: Tr.t("Open the Store"); color: "#fff"; font.pixelSize: 12 }
          MouseArea { id: opMa; anchors.fill: parent; hoverEnabled: true; onClicked: um.root.openStoreUpdates() } }
      }
    }
  }
}
