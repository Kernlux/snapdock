// Floating card: shared chrome for the clock / fuel / radio / settings / calculator ... cards.
// - Opens right above the dock icon that was clicked (on the screen of that click), not in the middle of the screen.
// - Drag it by its title bar to put it anywhere on the screen. The pin button keeps it exactly there (remembered across restarts) and lets it
//   stay open while you use another card. Unpin and it opens above its icon again.
// - The minimise button folds it to its title bar (the radio keeps playing and shows its play button there); click again to open it.
// The window itself is a transparent screen-sized layer that only takes input where the card is, so dragging never moves a window under the pointer.
import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
  id: card
  property bool open: false
  property string title: ""
  property string cardId: ""              // set by shell.qml from the card map (plain word); remembers the pinned spot
  property int cw: 380
  property int ch: 360
  property bool collapsed: false
  property bool slim: false               // a menu-like card (Power): only the close button, so the card can be as narrow as a menu
  property bool moved: false              // dragged this session
  property real mx: 0                     // top-left of the face on the screen while moved
  property real my: 0
  readonly property bool pinned: cardId !== "" && Where.pinned[cardId] !== undefined
  property alias mini: miniSlot.data      // what the folded title bar shows on its right (the radio puts play/pause here)
  property string miniText: ""
  default property alias content: body.data
  // ---- slide out of the dock (Settings > Dock motion > Menus): the face grows from the dock edge, away from the screen edge it sits on ----
  property real p: 0                        // 0 = folded into the dock, 1 = open (the spring passes 1 by about 6 %)
  property real revealMs: 0                 // time since the shape settled: content fades in after it, rows 20 ms apart (rowAmt)
  readonly property bool slide: Where.motion
  function rowAmt(i) { return slide ? Math.max(0, Math.min(1, (revealMs - 20 * Math.min(i, 24)) / 150)) : 1 }
  visible: open || (slide && p > 0.02)
  onOpenChanged: {
    openA.stop(); closeA.stop(); revealA.stop()
    if (!slide) { p = open ? 1 : 0; revealMs = open ? 1000 : 0; return }
    revealMs = 0
    if (open) { p = 0; armed = true; armT.restart() } else { armed = false; closeA.start() }
  }
  // The spring starts when the card's FIRST frame has been drawn, not when it is asked to open. The card is a screen-sized layer: on a big screen with a
  // modest GPU (3440x1440 on an Intel iGPU) creating and mapping it takes 100-150 ms, and a spring started at the click had already finished by the time
  // anything could be seen, so the card appeared at full size ("the old way"). The timer is only a safety net if no frame signal arrives.
  property bool armed: false
  function go() { if (!armed) return; armed = false; armT.stop(); if (open && slide) openA.start() }
  Timer { id: armT; interval: 100; onTriggered: card.go() }
  onBackingWindowVisibleChanged: if (backingWindowVisible) card.go()
  Connections { target: card.contentItem ? card.contentItem.Window.window : null; function onFrameSwapped() { card.go() } }
  onPChanged: if (open && slide && p >= 0.85 && !revealA.running && revealMs === 0) revealA.start()
  SpringAnimation { id: openA; target: card; property: "p"; to: 1; spring: 1.7; damping: 0.28; mass: 1; epsilon: 0.002 }
  NumberAnimation { id: closeA; target: card; property: "p"; to: 0; duration: 160; easing.type: Easing.InCubic }
  NumberAnimation { id: revealA; target: card; property: "revealMs"; from: 1; to: 20 * 24 + 160; duration: 20 * 24 + 160 }
  // the point on the dock edge the face grows from (the clicked icon), in screen coordinates
  readonly property real ox: Where.edge === "left" ? 0 : Where.edge === "right" ? sw : (Where.anchorX >= 0 ? Where.anchorX : sw / 2)
  readonly property real oy: Where.edge === "top" ? 0 : Where.edge === "bottom" ? sh : (Where.anchorX >= 0 ? Where.anchorX : sh / 2)
  screen: Where.screen()
  anchors { top: true; bottom: true; left: true; right: true }
  margins { top: 0; bottom: 0; left: 0; right: 0 }
  exclusionMode: ExclusionMode.Ignore
  color: "transparent"
  mask: Region { item: hit }   // the UNSCALED face rectangle: the mask is not recomputed while the slide-out transform animates, a stale one swallowed clicks on the dock
  WlrLayershell.layer: WlrLayer.Top
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
  WlrLayershell.namespace: "snapdock-card"
  property alias face: face
  property alias ctx: ctxm
  // open the card's right-click menu at (mx,my) inside `item` (e.g. the mouse position in a list row)
  function menuAt(item, mx, my, ttl, entries) { var p = item.mapToItem(face, mx, my); ctxm.show(p.x, p.y, ttl, entries) }
  Connections { target: card; function onOpenChanged() { if (!card.open) ctxm.hide(); else card.place() } }   // a derived card's own onOpenChanged cannot replace this
  onCwChanged: clampSoon.restart()
  onChChanged: clampSoon.restart()
  onCollapsedChanged: clampSoon.restart()
  Timer { id: clampSoon; interval: 1; onTriggered: card.clamp() }

  readonly property real sw: width > 0 ? width : (screen ? screen.width : 1280)
  readonly property real sh: height > 0 ? height : (screen ? screen.height : 800)
  readonly property real faceW: Math.min(cw, sw - 16)
  readonly property real faceH: collapsed ? 44 : Math.min(ch, sh - 16)
  function clampX(x) { return Math.max(8, Math.min(sw - faceW - 8, x)) }
  function clampY(y) { return Math.max(8, Math.min(sh - faceH - 8, y)) }
  function clamp() { face.x = clampX(face.x); face.y = clampY(face.y) }
  // where the face goes when the card opens: the pinned spot, else right above the clicked icon
  function place() {
    var p = cardId !== "" ? Where.pinned[cardId] : undefined
    moved = false; collapsed = false
    if (p) { face.x = clampX(p.x * Math.max(1, sw - faceW - 16) + 8); face.y = clampY(p.y * Math.max(1, sh - faceH - 16) + 8); return }
    var cx = Where.anchorX >= 0 ? Where.anchorX : sw / 2, e = Where.edge, gap = 110
    if (e === "left" || e === "right") {              // a dock on a side: the card opens beside it, level with the icon
      face.y = clampY(cx - faceH / 2)
      face.x = clampX(e === "left" ? gap : sw - gap - faceW)
    } else {
      face.x = clampX(cx - faceW / 2)
      face.y = clampY(e === "top" ? gap + 30 : sh - gap - faceH)
    }
  }
  function fractions() { return { x: (face.x - 8) / Math.max(1, sw - faceW - 16), y: (face.y - 8) / Math.max(1, sh - faceH - 16) } }
  function togglePin() {
    if (cardId === "") return
    if (pinned) Where.unpin(cardId)
    else { var f = fractions(); Where.pin(cardId, Math.max(0, Math.min(1, f.x)), Math.max(0, Math.min(1, f.y))) }
  }
  Component.onCompleted: place()

  Item {
   id: stage
   anchors.fill: parent
   Item { id: hit; x: face.x; y: face.y; width: face.width; height: face.height }
   Rectangle {
    id: face
    width: card.faceW; height: card.faceH; radius: 18
    readonly property real sc: card.slide ? Math.max(0.02, card.p) : 1
    opacity: card.slide ? Math.min(1, card.p * 4) : 1
    transform: Scale {
      origin.x: card.ox - face.x; origin.y: card.oy - face.y
      xScale: (Where.edge === "left" || Where.edge === "right") ? face.sc : 0.55 + 0.45 * Math.min(face.sc, 1.1)
      yScale: (Where.edge === "left" || Where.edge === "right") ? 0.55 + 0.45 * Math.min(face.sc, 1.1) : face.sc
    }
    color: Where.glassMenus ? "transparent" : "#f01a1c26"; border.color: card.pinned ? "#664CC2FF" : "#33ffffff"; border.width: Where.glassMenus ? (card.pinned ? 1 : 0) : 1
    MenuGlass { anchors.fill: parent; visible: Where.glassMenus; radius: 18; lift: 0.8; edge: Where.edge; z: -1 }
    // drag by the title bar
    MouseArea {
      id: grab
      x: 0; y: 0; width: parent.width - (card.slim ? 44 : card.cardId !== "" ? 108 : 72); height: 44
      cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
      property point startPt; property point startFace
      onPressed: function(m) { var p = mapToItem(stage, m.x, m.y); startPt = Qt.point(p.x, p.y); startFace = Qt.point(face.x, face.y) }
      onPositionChanged: function(m) {
        if (!pressed) return
        var p = mapToItem(stage, m.x, m.y)
        face.x = card.clampX(startFace.x + p.x - startPt.x); face.y = card.clampY(startFace.y + p.y - startPt.y); card.moved = true
      }
      onReleased: if (card.pinned && card.moved) { var f = card.fractions(); Where.pin(card.cardId, Math.max(0, Math.min(1, f.x)), Math.max(0, Math.min(1, f.y))) }   // a pinned card that is dragged stays pinned at the new spot
      onDoubleClicked: card.collapsed = !card.collapsed
    }
    Text { x: 16; y: 12; width: Math.max(0, parent.width - (card.slim ? 56 : card.collapsed && card.mini.length > 0 ? 270 : 130)); elide: Text.ElideRight; text: card.title; color: "#ffffff"; font.pixelSize: 15; font.weight: Font.DemiBold }
    Item {   // folded title bar: what the card wants to show while minimised (set by the card)
      id: miniSlot
      visible: card.collapsed
      anchors { right: parent.right; rightMargin: card.cardId !== "" ? 116 : 80; verticalCenter: parent.top; verticalCenterOffset: 22 }
      width: 130; height: 30
    }
    Row {
      anchors { right: parent.right; top: parent.top; margins: 8 }
      spacing: 4
      MenuBtn { visible: card.cardId !== "" && !card.slim; sym: card.pinned ? "◉" : "○"; tip: card.pinned ? Tr.t("unpin (opens above its icon again)") : Tr.t("pin here (keeps this spot)"); onClicked: card.togglePin() }
      MenuBtn { visible: !card.slim; sym: card.collapsed ? "▢" : "–"; tip: card.collapsed ? Tr.t("open") : Tr.t("minimise"); onClicked: card.collapsed = !card.collapsed }
      MenuBtn { sym: "✕"; tip: Tr.t("close"); onClicked: card.open = false }
    }
    Item { id: body; x: 16; y: 48; width: parent.width - 32; height: parent.height - 64; visible: !card.collapsed; opacity: card.rowAmt(0) }
    CtxMenu { id: ctxm; anchors.fill: parent }   // right-click menu, drawn above everything in the card
  }
   }
}
