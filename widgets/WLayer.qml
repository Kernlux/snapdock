// One screen-sized see-through window that holds every widget of one layer (behind windows, or in front).
// It takes the mouse only inside the boxes. Two of these exist at most, however many widgets are on.
import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
  id: root
  required property var wm
  required property bool front
  anchors { top: true; left: true; right: true; bottom: true }
  exclusionMode: ExclusionMode.Ignore
  color: "transparent"
  WlrLayershell.namespace: front ? "snapdock-widgets-front" : "snapdock-widgets-back"
  WlrLayershell.layer: front ? WlrLayer.Top : WlrLayer.Bottom
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
  // nothing to draw (and no surface at all) while no widget lives in this layer
  visible: Quickshell.screens.length > 0 && (b0.active || b1.active || b2.active || b3.active || b4.active || b5.active || b6.active)
  mask: Region {
    regions: [
      Region { item: b0 },
      Region { item: b1 },
      Region { item: b2 },
      Region { item: b3 },
      Region { item: b4 },
      Region { item: b5 },
      Region { item: b6 }
    ]
  }
  WBox { id: b0; kind: "crypto"; wm: root.wm; layerFront: root.front; order: 0 }
  WBox { id: b1; kind: "stocks"; wm: root.wm; layerFront: root.front; order: 1 }
  WBox { id: b2; kind: "flights"; wm: root.wm; layerFront: root.front; order: 2 }
  WBox { id: b3; kind: "sports"; wm: root.wm; layerFront: root.front; order: 3 }
  WBox { id: b4; kind: "weather"; wm: root.wm; layerFront: root.front; order: 4 }
  WBox { id: b5; kind: "fuel"; wm: root.wm; layerFront: root.front; order: 5 }
  WBox { id: b6; kind: "clock"; wm: root.wm; layerFront: root.front; order: 6 }
}
