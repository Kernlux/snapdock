import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui

// SnapDock strip for the Omarchy bar: the SnapDock label, the apps you pinned (SnapDock Settings > Top bar > Apps in the bar) and the dock tools you
// chose (Settings > Top bar > Dock tools in the bar). Safety:
//  - the lists come from ~/.config/snapdock/settings.json and are treated as DATA: an app id must look like a desktop-file id, a tool id must be one
//    of the fixed ids below, anything else is ignored;
//  - an app is started with Quickshell's own DesktopEntries (no shell, no command line is ever built from the list);
//  - a tool opens its card by a local call to the running SnapDock dock (fixed command, the id is checked against the fixed list first);
//  - the AI fuel gauge asks SnapDock's own local helper (sd-fuel status) every two minutes, only while the gauge is chosen.
BarWidget {
  id: root
  moduleName: "kernlux.snapdock-strip"
  // The bar's own slots align a widget to the TOP of the bar, so a widget that is shorter than the bar sits too high ("SnapDock" pill 4 px above
  // the workspace numbers). A widget on a horizontal bar is therefore exactly as tall as the bar and centres its content inside itself; a widget on a vertical
  // bar is as wide as the bar.
  readonly property int edge: 6          // a little room before and after the strip, so it does not touch the workspace numbers
  readonly property int cell: Math.max(14, barSize - 8)   // one icon cell: every app icon, every tool glyph and the label's height use it
  implicitWidth: root.vertical ? root.barSize : grid.implicitWidth + 2 * edge
  implicitHeight: root.vertical ? grid.implicitHeight : root.barSize

  readonly property var toolIds: ["fuel", "clock", "calendar", "calc", "notes", "radio", "tv", "wallpaper", "saver", "launchpad", "shot", "snap", "lanmouse", "displays", "settings"]
  readonly property var toolGlyph: ({
    fuel: "\u{F0F7B}", clock: "\u{F0150}", calendar: "\u{F00ED}", calc: "\u{F00EC}", notes: "\u{F09ED}", radio: "\u{F0439}", tv: "\u{F0502}",
    wallpaper: "\u{F0976}", saver: "\u{F0594}", launchpad: "\u{F0349}", shot: "\u{F0100}", snap: "\u{F0570}", lanmouse: "\u{F037D}", displays: "\u{F0379}", settings: "\u{F0493}"
  })
  readonly property var toolName: ({
    fuel: "AI fuel gauge", clock: "Clock", calendar: "Calendar", calc: "Calculator", notes: "Notes", radio: "Radio", tv: "TV", wallpaper: "Wallpaper",
    saver: "Screensaver", launchpad: "Search", shot: "Screenshot", snap: "Snap layouts", lanmouse: "Share mouse and keyboard", displays: "Displays", settings: "SnapDock settings"
  })

  property var apps: []
  property var tools: []
  property bool showLabel: true
  property int fuelPct: -1
  readonly property string snapdockQs: "/usr/share/snapdock/shell"

  function cleanApps(v) {
    var out = []
    if (!Array.isArray(v)) return out
    for (var i = 0; i < v.length && out.length < 12; i++) {
      var s = String(v[i])
      if (/^[A-Za-z0-9][A-Za-z0-9._:@+-]{0,119}$/.test(s) && s.indexOf("..") < 0 && out.indexOf(s) < 0) out.push(s)
    }
    return out
  }
  function cleanTools(v) {
    var out = []
    if (!Array.isArray(v)) return out
    for (var i = 0; i < v.length && out.length < 12; i++) {
      var s = String(v[i])
      if (toolIds.indexOf(s) >= 0 && out.indexOf(s) < 0) out.push(s)
    }
    return out
  }
  function readSettings(text) {
    var d = null
    try { d = JSON.parse(text) } catch (e) { return }
    if (!d || typeof d !== "object") return
    apps = cleanApps(d.barApps)
    tools = cleanTools(d.barTools)
    showLabel = d.barLabel !== false
    if (tools.indexOf("fuel") < 0) fuelPct = -1
  }
  function openCard(id) {
    if (toolIds.indexOf(id) < 0) return
    Quickshell.execDetached(["quickshell", "ipc", "-p", snapdockQs, "call", "snapdock", "card", id])
  }

  FileView {
    id: settingsFile
    path: Quickshell.env("HOME") + "/.config/snapdock/settings.json"
    watchChanges: true
    onFileChanged: reload()
    onLoaded: root.readSettings(text())
  }

  Process {
    id: fuelP
    command: ["/usr/share/snapdock/bin/sd-fuel", "status"]
    stdout: StdioCollector {
      onStreamFinished: {
        var d = null
        try { d = JSON.parse(text) } catch (e) { return }
        if (d && typeof d.level === "number" && isFinite(d.level) && d.level >= 0 && d.level <= 1.0001) root.fuelPct = Math.round(d.level * 100)
      }
    }
  }
  Timer {
    interval: 120000; repeat: true; triggeredOnStart: true
    running: root.tools.indexOf("fuel") >= 0
    onTriggered: if (!fuelP.running) fuelP.running = true
  }

  Grid {
    id: grid
    columns: root.vertical ? 1 : 100
    spacing: 8
    padding: 0
    x: root.vertical ? 0 : root.edge
    anchors.verticalCenter: root.vertical ? undefined : parent.verticalCenter
    anchors.horizontalCenter: root.vertical ? parent.horizontalCenter : undefined

    Rectangle {   // the SnapDock label: one click opens SnapDock settings
      visible: root.showLabel
      width: label.implicitWidth + 16; height: root.cell; radius: height / 2
      color: labelHit.containsMouse ? Qt.rgba(0.31, 0.55, 1, 0.38) : Qt.rgba(0.31, 0.55, 1, 0.20)
      border.width: 1; border.color: Qt.rgba(0.31, 0.55, 1, 0.75)
      Text {
        id: label
        anchors.centerIn: parent
        textFormat: Text.PlainText
        text: "SnapDock"
        color: root.bar ? root.bar.barForeground : "#ffffff"
        font.family: Style.font.family
        font.pixelSize: Math.max(10, root.barSize * 0.42)
        font.weight: Font.DemiBold
      }
      MouseArea {
        id: labelHit
        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        onClicked: root.openCard("settings")
      }
    }

    Repeater {
      model: root.apps
      delegate: Item {
        id: appItem
        required property string modelData
        readonly property var entry: { var all = DesktopEntries.applications.values; return all.length >= 0 ? DesktopEntries.byId(modelData) : null }
        readonly property string iconSrc: entry && entry.icon ? (["com.omarchystore.Store", "omarchy-store", "omarchy-store-desktop"].indexOf(entry.icon) >= 0 ? Qt.resolvedUrl("omarchy-store.png") : Quickshell.iconPath(entry.icon, true)) : ""
        readonly property int px: root.cell
        width: px; height: px
        Image {
          anchors.fill: parent; visible: appItem.iconSrc !== ""; source: appItem.iconSrc
          sourceSize: Qt.size(appItem.px * 2, appItem.px * 2); smooth: true; asynchronous: true; cache: true
          opacity: appHit.containsMouse ? 1 : 0.9
        }
        Rectangle {   // no icon found: a letter tile, so the app is still there
          anchors.fill: parent; visible: appItem.iconSrc === ""; radius: 5; color: Qt.rgba(0.31, 0.55, 1, 0.3)
          Text {
            textFormat: Text.PlainText; anchors.centerIn: parent
            text: (appItem.entry && appItem.entry.name ? appItem.entry.name : appItem.modelData).charAt(0).toUpperCase()
            color: root.bar ? root.bar.barForeground : "#ffffff"; font.pixelSize: appItem.px * 0.55; font.bold: true
          }
        }
        MouseArea {
          id: appHit
          anchors.fill: parent; anchors.margins: -2; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
          onClicked: { if (appItem.entry) appItem.entry.execute() }
        }
      }
    }

    Repeater {
      model: root.tools
      delegate: Item {
        id: toolItem
        required property string modelData
        readonly property bool isFuel: modelData === "fuel"
        implicitWidth: Math.max(root.cell, tRow.implicitWidth); implicitHeight: root.cell   // every tool is at least one icon cell wide: even spacing
        width: implicitWidth; height: implicitHeight
        Row {
          id: tRow
          spacing: 4
          anchors.verticalCenter: parent.verticalCenter
          anchors.horizontalCenter: parent.horizontalCenter
          Text {
            textFormat: Text.PlainText
            text: root.toolGlyph[toolItem.modelData] || ""
            color: toolItem.isFuel && root.fuelPct >= 0 && root.fuelPct < 15 ? "#ef5b5b" : (root.bar ? root.bar.barForeground : "#ffffff")
            font.family: root.bar ? root.bar.fontFamily : Style.font.family
            font.pixelSize: Math.max(12, root.barSize * 0.6)
            anchors.verticalCenter: parent.verticalCenter
            opacity: toolHit.containsMouse ? 1 : 0.85
          }
          Text {
            visible: toolItem.isFuel && root.fuelPct >= 0
            textFormat: Text.PlainText
            text: root.fuelPct + "%"
            color: root.bar ? root.bar.barForeground : "#ffffff"
            font.family: Style.font.family
            font.pixelSize: Math.max(10, root.barSize * 0.45)
            anchors.verticalCenter: parent.verticalCenter
          }
        }
        MouseArea {
          id: toolHit
          anchors.fill: parent; anchors.margins: -3; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
          onClicked: root.openCard(toolItem.modelData)
        }
      }
    }
  }
}
