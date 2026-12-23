// What one dock cell takes from the lens: a scale (about the bottom centre) and a sideways shift, as GPU transforms.
// Used by DockIcon, the clock block, the fuel gauge and the separators so the whole row moves as one lens.
import QtQuick

QtObject {
  id: lf
  property Item host: null
  property var lens: null
  readonly property int idx: { if (lens) lens.version; return (lens && host) ? lens.indexOf(host) : -1 }
  readonly property real s: lens && idx >= 0 ? lens.sOf(idx) : 1
  readonly property real x: lens && idx >= 0 ? lens.xOf(idx) : 0
}
