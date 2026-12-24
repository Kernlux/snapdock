// Clock suite: Clock (12/24h), Timer, Countdown, Alarms (multiple), World clocks.
import QtQuick
import Quickshell

Card {
  id: cc
  required property var root
  readonly property var w: root.wid
  title: Tr.t("Clock")
  cw: 400; ch: 520
  onOpenChanged: { w.clockCardOpen = open; if (open) { w.alarmList(); w.worldRefresh() } }

  function showFaces() { tabs.index = 5 }
  TabBar { id: tabs; tabs: ["Clock", "Timer", "Countdown", "Alarms", "World", "Faces"] }
  Flickable {   // the pictures of every clock face; one click uses it
    visible: tabs.index === 5
    anchors { top: tabs.bottom; topMargin: 14; left: parent.left; right: parent.right; bottom: parent.bottom }
    contentHeight: faces.height; clip: true
    ClockPicker { id: faces; root: cc.root; width: parent.width - 4 }
  }
  Item {
    anchors { top: tabs.bottom; topMargin: 14; left: parent.left; right: parent.right; bottom: parent.bottom }

    // --- Clock ---
    Column {
      visible: tabs.index === 0; anchors.centerIn: parent; spacing: 8
      Text { anchors.horizontalCenter: parent.horizontalCenter; text: cc.w.timeText + (cc.w.h24 ? "" : " " + cc.w.ampm(cc.w.now.getHours())); color: "#ffffff"; font.pixelSize: 46; font.weight: Font.Light }
      Text { anchors.horizontalCenter: parent.horizontalCenter; text: Qt.formatDate(cc.w.now, "dddd, d MMMM yyyy"); color: "#aaffffff"; font.pixelSize: 14 }
      Row { anchors.horizontalCenter: parent.horizontalCenter; spacing: 8
        Pill { label: "12h"; accent: !cc.w.h24; onClicked: cc.root.settingsCmd(["set", "clock24h", "false"]) }
        Pill { label: "24h"; accent: cc.w.h24; onClicked: cc.root.settingsCmd(["set", "clock24h", "true"]) } }
    }

    // --- Timer (count up) ---
    Column {
      visible: tabs.index === 1; anchors.centerIn: parent; spacing: 14
      Text { anchors.horizontalCenter: parent.horizontalCenter; text: cc.w.mmss(cc.w.timerSecs); color: "#ffffff"; font.pixelSize: 46; font.weight: Font.Light }
      Row { anchors.horizontalCenter: parent.horizontalCenter; spacing: 8
        Pill { label: cc.w.timerRunning ? Tr.t("Pause") : Tr.t("Start"); accent: true; onClicked: cc.w.timerRunning = !cc.w.timerRunning }
        Pill { label: Tr.t("Reset"); onClicked: { cc.w.timerRunning = false; cc.w.timerSecs = 0 } } }
    }

    // --- Countdown ---
    Column {
      visible: tabs.index === 2; anchors.centerIn: parent; spacing: 14
      Text { anchors.horizontalCenter: parent.horizontalCenter; text: cc.w.cdDone ? Tr.t("Time is up") : cc.w.mmss(cc.w.cdLeft); color: cc.w.cdDone ? "#ff8080" : "#ffffff"; font.pixelSize: 46; font.weight: Font.Light }
      Row { anchors.horizontalCenter: parent.horizontalCenter; spacing: 6
        Repeater { model: [60, 300, 600, 900, 1800]; delegate: Pill { required property int modelData; label: (modelData / 60) + "m"; accent: cc.w.cdTotal === modelData; onClicked: cc.w.cdSet(modelData) } } }
      Row { anchors.horizontalCenter: parent.horizontalCenter; spacing: 8
        Pill { label: cc.w.cdRunning ? Tr.t("Pause") : Tr.t("Start"); accent: true; onClicked: { if (cc.w.cdLeft <= 0) cc.w.cdSet(cc.w.cdTotal); cc.w.cdDone = false; cc.w.cdRunning = !cc.w.cdRunning } }
        Pill { label: Tr.t("Reset"); onClicked: cc.w.cdSet(cc.w.cdTotal) } }
    }

    // --- Alarms ---
    Item {
      visible: tabs.index === 3; anchors.fill: parent
      Row { id: addRow; spacing: 6
        Pill { label: "−"; onClicked: addTime.mins = (addTime.mins + 1440 - 5) % 1440 }
        Text { id: addTime; property int mins: 7 * 60 + 30; anchors.verticalCenter: parent.verticalCenter; width: 70; horizontalAlignment: Text.AlignHCenter
          text: cc.w.pad(Math.floor(mins / 60)) + ":" + cc.w.pad(mins % 60); color: "#ffffff"; font.pixelSize: 20 }
        Pill { label: "+"; onClicked: addTime.mins = (addTime.mins + 5) % 1440 }
        Pill { label: Tr.t("Add alarm"); accent: true; onClicked: cc.w.alarmDo(["add", addTime.text, "Alarm"]) }
      }
      Column {
        anchors { top: addRow.bottom; topMargin: 10; left: parent.left; right: parent.right } spacing: 6
        Text { visible: cc.w.alarms.length === 0; text: Tr.t("No alarms"); color: "#88ffffff"; font.pixelSize: 12 }
        Repeater {
          model: cc.w.alarms
          delegate: Rectangle {
            required property var modelData
            width: parent.width; height: 34; radius: 8; color: "#1c1f2b"
            Text { x: 10; anchors.verticalCenter: parent.verticalCenter; color: modelData.enabled ? "#ffffff" : "#77ffffff"; font.pixelSize: 14
              text: modelData.time + "  " + (modelData.label || "") + "  · " + modelData.days_text }
            Row { anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter; spacing: 4
              Pill { height: 24; label: modelData.ringing ? Tr.t("Dismiss") : (modelData.enabled ? "On" : Tr.t("Off")); accent: modelData.enabled
                onClicked: modelData.ringing ? cc.w.alarmDo(["dismiss", modelData.id]) : cc.w.alarmDo([modelData.enabled ? "off" : "on", modelData.id]) }
              Pill { height: 24; label: "✕"; onClicked: cc.w.alarmDo(["rm", modelData.id]) } }
          }
        }
      }
    }

    // --- World clocks ---
    Item {
      visible: tabs.index === 4; anchors.fill: parent
      Column { spacing: 6; width: parent.width
        Repeater {
          model: cc.w.world
          delegate: Rectangle {
            required property var modelData
            width: parent.width; height: 34; radius: 8; color: "#1c1f2b"
            Text { x: 10; anchors.verticalCenter: parent.verticalCenter; color: "#ffffff"; font.pixelSize: 14; text: modelData.city }
            Text { anchors.right: parent.right; anchors.rightMargin: 40; anchors.verticalCenter: parent.verticalCenter; color: "#ffffff"; font.pixelSize: 14
              text: cc.w.fmt(modelData.h, modelData.m) + " " + cc.w.ampm(modelData.h) + "  " + modelData.date }
            Pill { height: 24; anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter; label: "✕"
              onClicked: cc.root.settingsCmd(["world-rm", modelData.zone]) }
          }
        }
        Row { spacing: 6
          Repeater { model: ["Europe/London", "Asia/Tokyo", "America/Los_Angeles", "Australia/Sydney"]
            delegate: Pill { required property string modelData; label: "+ " + modelData.split("/")[1].replace("_", " "); onClicked: cc.root.settingsCmd(["world-add", modelData]) } } }
      }
    }
  }
}
