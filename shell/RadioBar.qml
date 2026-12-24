// 1UP Radio in the top bar: a small player pill drawn in the strip of the Omarchy top bar (SnapDock never edits Omarchy's own bar).
// Shows the station + what is playing, a play/pause button, "open the full player" and "take it out of the bar". Drag it along the bar
// to put it where you like; the spot (and the screen) is remembered. While it is shown the radio counts as "open", so music does not stop
// after the idle timeout; it still NEVER starts by itself - only the play button does.
// The window is as wide as the screen and as tall as the bar, and takes input only where the pill is (so the bar underneath keeps working).
import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
  id: rb
  required property var root
  required property var card                       // the RadioCard (its state and controls are reused)
  readonly property var cfg: root.settingsRaw.radiobar && typeof root.settingsRaw.radiobar === "object" ? root.settingsRaw.radiobar : ({})
  readonly property bool wanted: cfg.on === true
  readonly property var scr: { var sc = Quickshell.screens; for (var i = 0; i < sc.length; i++) if (sc[i].name === cfg.screen) return sc[i]; return sc.length ? sc[0] : null }
  readonly property int barH: 26
  readonly property real pillW: Math.min(360, Math.max(240, (scr ? scr.width : 1280) * 0.3))
  property real fx: typeof cfg.x === "number" && isFinite(cfg.x) ? Math.max(0, Math.min(1, cfg.x)) : 0.28

  screen: scr
  visible: wanted && scr !== null
  anchors { top: true; left: true; right: true }
  margins { top: 0; left: 0; right: 0 }
  implicitHeight: barH + 2
  exclusionMode: ExclusionMode.Ignore
  color: "transparent"
  mask: Region { item: pill }
  WlrLayershell.layer: WlrLayer.Top
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
  WlrLayershell.namespace: "snapdock-radiobar"

  onVisibleChanged: { root.wid.radioOpen = card.open || visible; if (visible) root.wid.radioRefresh() }
  function save(on, screenName, x) { root.settingsCmd(["set", "radiobar", JSON.stringify({ on: on, screen: screenName, x: Math.round(x * 1000) / 1000 })]) }
  function dockHere(screenName) { save(true, screenName || (scr ? scr.name : ""), fx) }
  function remove() { save(false, cfg.screen || "", fx) }

  Rectangle {
    id: pill
    height: rb.barH - 4; y: 2; width: rb.pillW; radius: height / 2
    x: Math.max(4, Math.min(rb.width - width - 4, rb.fx * Math.max(1, rb.width - width - 8) + 4))
    color: "#e61a1c26"; border.color: grab.pressed ? "#664CC2FF" : "#33ffffff"; border.width: 1
    Image { id: art; x: 4; anchors.verticalCenter: parent.verticalCenter; width: 18; height: 18; fillMode: Image.PreserveAspectFit; sourceSize: Qt.size(48, 48); asynchronous: true; source: rb.card.art(rb.card.station) }
    Text { id: line; anchors { left: art.right; leftMargin: 7; right: ctl.left; rightMargin: 6; verticalCenter: parent.verticalCenter } elide: Text.ElideRight
      color: "#ffffff"; font.pixelSize: 11; font.weight: Font.DemiBold
      text: (rb.card.playing ? "\u25cf " : "") + (rb.card.nowLine || rb.card.station.name || Tr.t("1UP Radio")) + (rb.card.nowTitle ? "  \u00b7  " + rb.card.nowTitle : "") }
    // drag along the bar
    MouseArea {
      id: grab; anchors.fill: parent; anchors.rightMargin: 78; cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
      property real startX; property real startPill
      onPressed: function(m) { startX = mapToItem(rb.contentItem, m.x, 0).x; startPill = pill.x }
      onPositionChanged: function(m) {
        if (!pressed) return
        var nx = Math.max(4, Math.min(rb.width - pill.width - 4, startPill + mapToItem(rb.contentItem, m.x, 0).x - startX))
        rb.fx = (nx - 4) / Math.max(1, rb.width - pill.width - 8)
      }
      onReleased: rb.save(true, rb.scr ? rb.scr.name : "", rb.fx)
    }
    Row {
      id: ctl; anchors { right: parent.right; rightMargin: 3; verticalCenter: parent.verticalCenter } spacing: 2
      Repeater {
        model: [
          { g: rb.card.playing ? "\u275a\u275a" : (rb.card.busy || rb.card.buffering ? "\u2026" : "\u25b6"), t: "play / pause", a: 0 },
          { g: "\u2197", t: "open the full player", a: 1 },
          { g: "\u2715", t: "take it out of the bar", a: 2 } ]
        delegate: Rectangle {
          required property var modelData
          width: 24; height: 20; radius: 10; color: bm.containsMouse ? "#33ffffff" : (modelData.a === 0 ? "#552F6BFF" : "transparent")
          Text { anchors.centerIn: parent; text: modelData.g; color: "#ffffff"; font.pixelSize: modelData.a === 0 ? 9 : 11 }
          MouseArea { id: bm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onClicked: { if (modelData.a === 0) rb.card.playPause(); else if (modelData.a === 1) { Where.screenName = rb.scr ? rb.scr.name : ""; Where.anchorX = pill.x + pill.width / 2; rb.root.toggleCard("radio", Where.screenName, Where.anchorX) } else rb.remove() } }
        }
      }
    }
  }
}
