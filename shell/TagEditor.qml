// A list of chips you can add to (type it and press Enter, or tap a suggestion) and take out of (tap the x). Used by Settings > Scroller for coins, stocks,
// flights and teams: whatever you type is cleaned and checked by the settings helper before it is kept.
import QtQuick

Column {
  id: te
  property string title: ""
  property string placeholder: Tr.t("Type and press Enter")
  property var items: []                 // what is chosen now (strings)
  property var labels: ({})              // optional: id -> text to show on the chip
  property var suggestions: []           // [{ id, label }] tap to add
  property bool searchMode: false        // Enter asks the parent to search (coins) instead of adding the text
  property int maxLen: 40
  property string note: ""
  signal addValue(string value)
  signal removeValue(string value)
  signal search(string text)
  spacing: 6
  width: parent ? parent.width : 400
  height: implicitHeight

  Text { x: 12; text: te.title + " (" + te.items.length + ")"; color: "#fff"; font.pixelSize: 12 }
  Flow {
    x: 12; width: parent.width - 24; spacing: 6
    visible: te.items.length > 0
    Repeater {
      model: te.items
      delegate: Rectangle {
        id: chip
        required property string modelData
        width: ct.implicitWidth + 34; height: 26; radius: 13; color: "#2f84ff"
        Text { id: ct; x: 12; anchors.verticalCenter: parent.verticalCenter; text: te.labels[chip.modelData] || chip.modelData; color: "#fff"; font.pixelSize: 11 }
        Text { x: parent.width - 20; anchors.verticalCenter: parent.verticalCenter; text: "\u00D7"; color: "#fff"; font.pixelSize: 14 }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: te.removeValue(chip.modelData) }
      }
    }
  }
  Rectangle {
    x: 12; width: parent.width - 24; height: 30; radius: 15; color: "#1c1f2b"; border.color: inp.activeFocus ? "#4c9bff" : "#33ffffff"
    TextInput {
      id: inp
      anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
      verticalAlignment: TextInput.AlignVCenter; color: "#fff"; font.pixelSize: 12; maximumLength: te.maxLen; clip: true
      onAccepted: { var t = text.trim(); if (t === "") return; if (te.searchMode) te.search(t); else { te.addValue(t); text = "" } }
      Text { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; color: "#66ffffff"; font.pixelSize: 12; visible: inp.text === "" && !inp.activeFocus; text: te.placeholder }
    }
    Rectangle {   // the Enter button, for touch screens
      anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
      width: 44; height: 22; radius: 11; color: "#2457d6"; opacity: inp.text.trim() !== "" ? 1 : 0.4
      Text { anchors.centerIn: parent; text: te.searchMode ? Tr.t("Find") : "Add"; color: "#fff"; font.pixelSize: 11 }
      MouseArea { anchors.fill: parent; onClicked: inp.accepted() }
    }
  }
  Text { x: 12; width: parent.width - 24; wrapMode: Text.Wrap; visible: te.note !== ""; text: te.note; color: "#ffcba8"; font.pixelSize: 11 }
  Flow {
    x: 12; width: parent.width - 24; spacing: 6
    visible: te.suggestions.length > 0
    Repeater {
      model: te.suggestions
      delegate: Rectangle {
        id: sg
        required property var modelData
        visible: te.items.indexOf(modelData.id) < 0
        width: visible ? st.implicitWidth + 18 : 0; height: visible ? 26 : 0; radius: 13; color: "#2b3142"; border.color: "#33ffffff"
        Text { textFormat: Text.PlainText; id: st; anchors.centerIn: parent; text: "+ " + sg.modelData.label; color: "#fff"; font.pixelSize: 11 }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: te.addValue(sg.modelData.id) }
      }
    }
  }
}
