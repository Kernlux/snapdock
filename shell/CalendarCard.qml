// Calendar card: month grid with today highlighted, prev/next month, a Today button, a strip of
// the coming days, the number of alarms (from the clock suite, when it exists) and a "week starts
// on" switch. Setting: "clock.week_start" = "monday" | "sunday" (read from settings.json when the
// card opens, written through sd-settings). Timer (1/min, refreshes "today") runs only while open.
import QtQuick
import Quickshell
import Quickshell.Io

Card {
  id: cal
  required property var root
  title: Tr.t("Calendar")
  cw: 360; ch: 520

  property bool mondayFirst: true
  property date today: new Date()
  property int year: today.getFullYear()
  property int month: today.getMonth()              // 0..11
  readonly property bool viewingToday: year === today.getFullYear() && month === today.getMonth()
  // alarms from the clock suite; guarded: the widgets layer may be absent or not loaded yet
  readonly property int alarmCount: (root && root.wid && root.wid.alarms !== undefined && root.wid.alarms !== null) ? root.wid.alarms.length : -1
  readonly property int alarmsOn: {
    if (alarmCount < 0) return 0
    var n = 0, a = root.wid.alarms
    for (var i = 0; i < a.length; i++) if (a[i].enabled) n++
    return n
  }

  // ---- pure date maths (also what the test harness exercises)
  function daysIn(y, m) { return new Date(y, m + 1, 0).getDate() }
  function leading(y, m, mondayFirstWeek) { return (new Date(y, m, 1).getDay() - (mondayFirstWeek ? 1 : 0) + 7) % 7 }
  function sameDay(a, b) { return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate() }
  function buildCells(y, m, mondayFirstWeek, now) {
    var lead = leading(y, m, mondayFirstWeek), out = []
    for (var i = 0; i < 42; i++) {
      var d = new Date(y, m, 1 - lead + i)
      out.push({ day: d.getDate(), inMonth: d.getMonth() === m, today: sameDay(d, now), weekend: d.getDay() === 0 || d.getDay() === 6, y: d.getFullYear(), m: d.getMonth() })
    }
    return out
  }
  readonly property var cells: buildCells(year, month, mondayFirst, today)
  readonly property var dayNames: {
    var out = []
    for (var i = 0; i < 7; i++) out.push(Qt.formatDate(new Date(2024, 0, 7 + i + (mondayFirst ? 1 : 0)), "ddd"))
    return out
  }
  readonly property var upcoming: { var out = []; for (var i = 0; i < 8; i++) out.push(new Date(today.getFullYear(), today.getMonth(), today.getDate() + i)); return out }

  function menuTest() { ctx.show(120, 120, "Calendar", calEntries()) }
  function calEntries() { return [
                { label: Tr.t("Go to today"), run: function() { goToday() } },
                { label: Tr.t("Previous month"), run: function() { step(-1) } },
                { label: Tr.t("Next month"), run: function() { step(1) } },
                { sep: true },
                { label: Tr.t("Week starts on Monday"), sub: mondayFirst ? "✓" : "", run: function() { setWeekStart("monday") } },
                { label: Tr.t("Week starts on Sunday"), sub: mondayFirst ? "" : "✓", run: function() { setWeekStart("sunday") } } ] }
  function step(n) { var d = new Date(year, month + n, 1); year = d.getFullYear(); month = d.getMonth() }
  function goToday() { today = new Date(); year = today.getFullYear(); month = today.getMonth() }
  function setWeekStart(v) {
    mondayFirst = v !== "sunday"
    root.settingsCmd(["set", "clock.week_start", JSON.stringify(v)])
  }

  FileView {
    id: sf
    path: cal.root.cfgDir + "/settings.json"
    onLoaded: { try { var d = JSON.parse(text()); cal.mondayFirst = (d["clock.week_start"] || "monday") !== "sunday" } catch (e) { cal.root.log("calendar: settings parse: " + e) } }
    onLoadFailed: function (err) { cal.root.log("calendar: settings not read (" + err + "), week starts Monday") }
  }
  Timer { interval: 60000; running: cal.open; repeat: true; onTriggered: cal.today = new Date() }
  onOpenChanged: if (open) { goToday(); sf.reload() }

  Column {
    id: content
    anchors.fill: parent; spacing: 8

    // today
    Item {
      width: parent.width; height: 46
      Column {
        anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter; spacing: 1
        Text { text: Qt.formatDate(cal.today, "dddd"); color: "#4CC2FF"; font.pixelSize: 13; font.weight: Font.DemiBold }
        Text { text: Qt.formatDate(cal.today, "d MMMM yyyy"); color: "#ffffff"; font.pixelSize: 20; font.weight: Font.DemiBold }
      }
      Text { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: Qt.formatTime(cal.today, "HH:mm"); color: "#99ffffff"; font.pixelSize: 16; font.family: "monospace" }
    }

    // coming days
    Row {
      width: parent.width; spacing: 4
      Repeater {
        model: cal.upcoming
        delegate: Rectangle {
          required property var modelData
          required property int index
          readonly property bool isToday: index === 0
          width: (content.width - 4 * 7) / 8; height: 48; radius: 9
          color: isToday ? "#cc4CC2FF" : um.containsMouse ? "#2a3346" : "#1c1f2b"
          border.width: 1; border.color: isToday ? "#40ffffff" : "#14ffffff"
          Column {
            anchors.centerIn: parent; spacing: 1
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: isToday ? Tr.t("Today") : Qt.formatDate(modelData, "ddd"); color: isToday ? "#0b1220" : "#99ffffff"; font.pixelSize: 9; font.capitalization: Font.AllUppercase }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.getDate(); color: isToday ? "#0b1220" : "#ffffff"; font.pixelSize: 16; font.weight: Font.DemiBold }
          }
          MouseArea { id: um; anchors.fill: parent; hoverEnabled: true; onClicked: { cal.year = modelData.getFullYear(); cal.month = modelData.getMonth() } }
        }
      }
    }

    Rectangle { width: parent.width; height: 1; color: "#1affffff" }

    // month navigation
    Item {
      width: parent.width; height: 30
      Text { anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
        text: Qt.formatDate(new Date(cal.year, cal.month, 1), "MMMM yyyy"); color: "#ffffff"; font.pixelSize: 15; font.weight: Font.DemiBold }
      Row {
        anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 6
        Pill { label: Tr.t("Today"); accent: !cal.viewingToday; onClicked: cal.goToday() }
        MenuBtn { width: 28; height: 28; sym: "‹"; tip: Tr.t("previous month"); onClicked: cal.step(-1) }
        MenuBtn { width: 28; height: 28; sym: "›"; tip: Tr.t("next month"); onClicked: cal.step(1) }
      }
    }

    Row {
      width: parent.width
      Repeater {
        model: cal.dayNames
        delegate: Text { required property string modelData; width: content.width / 7; horizontalAlignment: Text.AlignHCenter; text: modelData; color: "#80ffffff"; font.pixelSize: 10; font.capitalization: Font.AllUppercase }
      }
    }

    Grid {
      width: parent.width; columns: 7; rowSpacing: 2
      Repeater {
        model: cal.cells
        delegate: Item {
          required property var modelData
          width: content.width / 7; height: 32
          Rectangle {
            anchors.centerIn: parent; width: 29; height: 29; radius: 15
            color: modelData.today ? "#4CC2FF" : dm.containsMouse ? "#2a3346" : "transparent"
            Text {
              anchors.centerIn: parent; text: modelData.day
              color: modelData.today ? "#0b1220" : !modelData.inMonth ? "#40ffffff" : modelData.weekend ? "#a6ffffff" : "#ffffff"
              font.pixelSize: 13; font.weight: modelData.today ? Font.Bold : Font.Normal
            }
          }
          MouseArea { id: dm; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: function(m) {
              if (m.button !== Qt.RightButton) return
              var label = modelData.day + " " + Qt.formatDate(new Date(cal.year, cal.month, 1), "MMMM yyyy")
              cal.menuAt(dm, m.x, m.y, label, cal.calEntries())
            } }
        }
      }
    }

    Rectangle { width: parent.width; height: 1; color: "#1affffff" }

    // alarms + week start
    Item {
      width: parent.width; height: 28
      Text {
        anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
        color: "#99ffffff"; font.pixelSize: 12
        text: cal.alarmCount < 0 ? Tr.t("Alarms: n/a") : (cal.alarmCount === 0 ? Tr.t("No alarms") : cal.alarmsOn + " of " + cal.alarmCount + (cal.alarmCount === 1 ? " alarm on" : " alarms on"))
      }
      Row {
        anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 4
        Text { anchors.verticalCenter: parent.verticalCenter; text: Tr.t("Week starts"); color: "#99ffffff"; font.pixelSize: 11; rightPadding: 4 }
        Pill { label: Tr.t("Mon"); accent: cal.mondayFirst; onClicked: cal.setWeekStart("monday") }
        Pill { label: Tr.t("Sun"); accent: !cal.mondayFirst; onClicked: cal.setWeekStart("sunday") }
      }
    }
  }
}
