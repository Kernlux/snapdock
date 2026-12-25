// One dock icon: flat pre-rendered PNG at rest (no per-frame work), gentle scale on hover,
// label above on hover, optional badge dot / running dot. Click handlers are callback properties
// (signals inside delegates are fragile in Quickshell).
import QtQuick

Item {
  id: di
  property string icon: ""              // name in shell/icons/<name>@<bucket>.png
  property url source: ""               // or an explicit image url (apps use theme icons)
  property string label: ""
  property int size: 48
  property int bucket: 48
  property bool animations: true
  property real labelW: 132             // the width of the name beside the icon (column dock): set by the dock from its expanded width
  property bool labelsOn: false         // the dock is expanded: show the name next to / above / below the icon (away from the screen edge)
  property string dockEdge: "bottom"
  property bool dockVert: false
  property real labelAmt: 0
  // in a column dock a cell narrower than the widest one (the clock block) is centred across the column, not left-aligned
  readonly property real crossShift: (dockVert && parent && parent.width > width) ? (parent.width - width) / 2 : 0
  property bool running: false          // blue dot under the icon
  property bool focused: false          // one of its windows has the keyboard focus (the gliding pill sits behind it)
  property var glide: null              // the dock's shared pill state ({ hoverItem, focusItem }); null = no gliding pills
  property bool active: false           // card open: brighter plate
  property string badge: ""
  property string badgeId: ""                   // QA: which app this icon is (so a test can tell which icons draw a bubble)
  property string glow: ""                // optional soft light behind the icon that breathes (3 s cycle); only drawn while animations are on
  property url cursorSrc: ""            // optional blinking layer drawn on top of the icon (foot: the prompt cursor)
  property var onLeft: null
  property var onRight: null
  property bool hover: false
  // the dock lens (shared by every cell of the dock): scale + sideways shift, applied as GPU transforms
  property var lens: null
  readonly property bool lensOn: lens ? lens.active : false
  readonly property int shownBucket: _tryBucket                 // QA: the PNG size actually loaded
  readonly property int imgState: img.status                   // QA: 1 = ready, 3 = error
  signal hovered(bool over)

  width: size; height: size + 10
  // The wanted size is tried first; if that file does not exist (an icon not yet re-mastered) the next smaller one is used.
  // Sizes that exist are learned once per icon from a failed load, so there is no filesystem scan per frame.
  property int _tryBucket: bucket
  onBucketChanged: _tryBucket = bucket
  readonly property bool sized: source != "" && /@\d+\.png$/.test(source.toString())
  readonly property url src: source == "" ? Qt.resolvedUrl("icons/" + icon + "@" + _tryBucket + ".png")
                           : sized ? Qt.resolvedUrl(source.toString().replace(/@\d+\.png$/, "@" + _tryBucket + ".png"))
                           : source
  LensFollow { id: lf; host: di; lens: di.lens }
  readonly property real lensX: lf.x            // what the lens does to this cell right now (the gliding pill follows the drawn item)
  readonly property real lensS: lf.s
  onHoverChanged: { if (!glide) return; if (hover) glide.hoverItem = di; else if (glide.hoverItem === di) glide.hoverItem = null }
  onFocusedChanged: { if (!glide) return; if (focused) glide.focusItem = di; else if (glide.focusItem === di) glide.focusItem = null }
  Component.onCompleted: { if (glide && focused) glide.focusItem = di }
  Component.onDestruction: { if (glide) { if (glide.hoverItem === di) glide.hoverItem = null; if (glide.focusItem === di) glide.focusItem = null } }
  Item {   // everything drawn for this icon; the wave lifts and slightly enlarges it as one piece (GPU transform only)
    id: vis
    anchors.fill: parent
    transform: [
      Translate { x: lf.x + di.crossShift },
      Scale { origin.x: vis.width / 2; origin.y: vis.height; xScale: lf.s; yScale: lf.s }
    ]
    Rectangle {   // soft plate while its card is open
      visible: di.active
      anchors.horizontalCenter: parent.horizontalCenter; y: -2
      width: di.size + 4; height: di.size + 4; radius: 12; color: "#264CC2FF"; border.color: "#664CC2FF"; border.width: 1
    }
    Image {   // the breathing light (Marquee Socials). No item is drawn and nothing runs unless a glow name is set AND animations are on.
      id: glowImg
      visible: di.glow !== "" && di.animations
      x: 0; y: 0; width: di.size; height: di.size
      source: visible ? Qt.resolvedUrl("icons/" + di.glow + "@" + di._tryBucket + ".png") : ""
      sourceSize: Qt.size(di._tryBucket, di._tryBucket)
      asynchronous: true; cache: true; smooth: true; mipmap: true
      opacity: 0.4; transformOrigin: Item.Center
      ParallelAnimation {
        running: glowImg.visible; loops: Animation.Infinite
        SequentialAnimation {
          NumberAnimation { target: glowImg; property: "opacity"; from: 0.35; to: 1.0; duration: 1500; easing.type: Easing.InOutSine }
          NumberAnimation { target: glowImg; property: "opacity"; from: 1.0; to: 0.35; duration: 1500; easing.type: Easing.InOutSine }
        }
        SequentialAnimation {
          NumberAnimation { target: glowImg; property: "scale"; from: 0.96; to: 1.07; duration: 1500; easing.type: Easing.InOutSine }
          NumberAnimation { target: glowImg; property: "scale"; from: 1.07; to: 0.96; duration: 1500; easing.type: Easing.InOutSine }
        }
      }
    }
    Image {
      id: img
      x: 0; y: 0; width: di.size; height: di.size
      source: di.src
      sourceSize: Qt.size(di._tryBucket, di._tryBucket)
      asynchronous: true; cache: true; smooth: true; mipmap: true
      onStatusChanged: if (status === Image.Error && (di.source == "" || di.sized) && di._tryBucket > 48) di._tryBucket = di._tryBucket > 256 ? 256 : di._tryBucket > 192 ? 192 : di._tryBucket > 128 ? 128 : di._tryBucket > 96 ? 96 : di._tryBucket > 64 ? 64 : 48
      scale: (di.animations && di.hover && !di.lensOn) ? 1.28 : 1.0
      transformOrigin: Item.Bottom
      Behavior on scale { enabled: di.animations; NumberAnimation { duration: 90 } }
      Image {   // blinking prompt cursor. It blinks ONLY while the pointer is over this icon (a living icon on hover),
                // so the dock draws nothing extra at rest: zero idle cost, nothing to run on a weak GPU.
        id: cur
        anchors.fill: parent
        visible: di.cursorSrc != "" && di.animations && (!di.hover || blink.on)
        source: di.animations ? di.cursorSrc : ""
        sourceSize: Qt.size(di.bucket, di.bucket); asynchronous: true; cache: true; smooth: true; mipmap: true
      }
    }
    readonly property bool cursorShown: cur.visible          // QA: is the blink layer drawn right now
    QtObject { id: blink; property bool on: true }
    Timer { interval: 450; repeat: true; running: di.cursorSrc != "" && di.animations && di.hover; onTriggered: blink.on = !blink.on
            onRunningChanged: if (!running) blink.on = true }
    // The update bubble. With no badge text there is NO item at all: a Loader that is not active creates nothing, draws nothing and takes no space.
    Loader {
      id: bubbleLoader
      active: di.badge !== ""
      anchors { right: parent.right; bottom: parent.bottom; bottomMargin: -2 }   // bottom-right: the Store logo has its notch in the TOP-right corner, a bubble there would cover it
      sourceComponent: Rectangle {
        height: 15; width: Math.max(15, bt.implicitWidth + 8); radius: 8; color: "#e8343a"; border.color: "#ffffff"; border.width: 1
        Text { id: bt; anchors.centerIn: parent; text: di.badge; color: "#fff"; font.pixelSize: 9; font.bold: true }
      }
    }
    readonly property bool bubbleExists: bubbleLoader.active && bubbleLoader.item !== null     // QA: is there a bubble item at all
    Rectangle {
      visible: di.running
      width: 5; height: 5; radius: 3; color: "#4CC2FF"
      anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom
    }
  }
  // The name, shown while the dock is expanded: it fades in after the dock has grown, each cell 20 ms after the one before it.
  onLabelsOnChanged: { if (!animations || !label) { labelAmt = labelsOn ? 1 : 0; return } labelAnim.stop(); labelStagger.duration = labelsOn ? Math.min(cellIndex(), 24) * 20 : 0; labelTo.to = labelsOn ? 1 : 0; labelAnim.start() }
  function cellIndex() { var p = parent; if (!p) return 0; var k = p.children, n = 0; for (var i = 0; i < k.length; i++) { if (k[i] === di) return n; if (k[i].visible && k[i].width > 0) n++ } return n }
  SequentialAnimation { id: labelAnim
    PauseAnimation { id: labelStagger; duration: 0 }
    NumberAnimation { id: labelTo; target: di; property: "labelAmt"; to: 1; duration: 160; easing.type: Easing.OutCubic } }
  Text {
    id: nameText
    textFormat: Text.PlainText
    visible: label !== "" && labelAmt > 0.01
    opacity: di.labelAmt
    text: di.label; color: "#f2ffffff"; font.pixelSize: 10; font.weight: Font.Medium
    wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight      // a long name stacks onto a second line instead of widening the dock
    lineHeight: 0.92
    width: di.dockVert ? di.labelW : di.width + 8
    horizontalAlignment: di.dockVert ? (di.dockEdge === "right" ? Text.AlignRight : Text.AlignLeft) : Text.AlignHCenter
    x: di.dockVert ? (di.dockEdge === "left" ? di.width + di.crossShift + 12 : di.crossShift - width - 12) : (di.width - width) / 2
    y: di.dockVert ? (di.size - implicitHeight) / 2 : (di.dockEdge === "bottom" ? -implicitHeight - 3 : di.height + 3)
  }
  // The hit area follows the drawn (lensed) icon: while the lens is on, the icon is bigger and shifted, so the area is too.
  MouseArea {
    x: lf.x + di.crossShift - (lf.s - 1) * di.width / 2; y: -(lf.s - 1) * di.height; width: di.width * lf.s; height: di.height * lf.s
    hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton
    onEntered: { di.hover = true; di.hovered(true) }
    onExited: { di.hover = false; di.hovered(false) }
    onClicked: function(m) { if (m.button === Qt.RightButton) { if (di.onRight) di.onRight() } else if (di.onLeft) di.onLeft() }
  }
}
