// The text of one menu row. The panel is as wide as the DOCK allows, never as wide as its longest word, so a long label WRAPS onto a second line
// (two lines normally, three at most; the last line ends with an ellipsis only as a last resort). A long hint goes under the label in small type; a short one
// (a tick, a value such as "Left") stays at the row's far end. `need` is the row height the text wants: a two-line row is 48 px, a comfortable touch target.
// Used by every menu row that slides out of the dock (dock tool menu, card right-click menu). Layout mirroring (right-to-left) comes from the parent.
import QtQuick

Item {
  id: ml
  property string label: ""
  property string sub: ""
  property bool danger: false
  property bool off: false
  property real lead: 10                 // where the label starts, from the row's leading edge
  property real labelOpacity: 1
  property real subOpacity: 1
  readonly property bool subRight: sub.length > 0 && sub.length <= 6
  readonly property bool subBelow: sub.length > 6
  readonly property int lines: lab.lineCount
  readonly property real need: Math.max((lab.lineCount > 1 || subBelow) ? 48 : 0, 2 * 7 + lab.implicitHeight + (subBelow ? subT.implicitHeight + 1 : 0))

  Column {
    anchors { left: parent.left; leftMargin: ml.lead; right: parent.right; rightMargin: ml.subRight ? subR.implicitWidth + 16 : 10; verticalCenter: parent.verticalCenter }
    spacing: 1
    Text {
      id: lab
      textFormat: Text.PlainText
      width: parent.width; wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight; horizontalAlignment: Text.AlignLeft
      text: ml.label; color: ml.danger ? "#ff8a8a" : "#ffffff"; font.pixelSize: 12; opacity: ml.off ? 0.4 : ml.labelOpacity
    }
    Text {
      id: subT
      textFormat: Text.PlainText
      visible: ml.subBelow; width: parent.width; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight; horizontalAlignment: Text.AlignLeft
      text: ml.subBelow ? ml.sub : ""; color: "#77ffffff"; font.pixelSize: 10; opacity: ml.subOpacity
    }
  }
  Text {
    id: subR
    textFormat: Text.PlainText
    visible: ml.subRight
    anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
    text: ml.subRight ? ml.sub : ""; color: "#77ffffff"; font.pixelSize: 10; opacity: ml.subOpacity
  }
}
