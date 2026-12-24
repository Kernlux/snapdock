// Weather card: where you are, now / feels like / wind, the next 12 hours, the week, C / F, city search, refresh.
// Data comes from bin/sd-weather (Open-Meteo, https, no key). Opening the card only reads the cache; the only network calls are the refresh
// and the city search, both started by a click. Changing the city writes weather.location through the settings helper.
import QtQuick
import Quickshell

Card {
  id: wc
  required property var root
  readonly property var w: root.wid
  title: Tr.t("Weather")
  cw: 460; ch: 560
  mini: Text { textFormat: Text.PlainText; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; color: "#ffffff"; font.pixelSize: 13; font.weight: Font.DemiBold; text: wc.has ? wc.deg(wc.d.temp) + "  " + (wc.d.text || "") : "" }
  property string query: ""
  property var results: []
  property bool searching: false
  property string note: ""
  readonly property var d: w.weather || ({})
  readonly property bool has: d.temp !== undefined && d.problem !== "no-location"
  readonly property bool fahrenheit: (root.settingsRaw["weather.unit"] || "C") === "F"
  function deg(c) { if (c === undefined || c === null) return "-"; return Math.round(fahrenheit ? c * 9 / 5 + 32 : c) + "\u00b0" }
  function iconName(code, day) {
    if (code === 0) return day ? "weather-sun" : "weather-night-clear"
    if (code === 1 || code === 2) return day ? "weather-partly-cloudy" : "weather-night-cloud"
    if (code === 3) return "weather-cloud"
    if (code === 45 || code === 48) return "weather-fog"
    if (code >= 95) return "weather-storm"
    if ((code >= 71 && code <= 77) || code === 85 || code === 86) return "weather-snow"
    if (code >= 51) return "weather-rain"
    return "weather-cloud"
  }
  function icon(code, day) { return Qt.resolvedUrl("icons/" + iconName(code, day) + "@64.png") }
  function dayName(iso) { var p = String(iso).split("-"); if (p.length < 3) return ""; var dt = new Date(+p[0], +p[1] - 1, +p[2]); return Qt.formatDate(dt, "ddd d") }
  function hourName(iso) { var m = /T(\d\d):/.exec(String(iso)); return m ? m[1] + ":00" : "" }
  function ago() { return d.updated ? Math.max(0, Math.round((Date.now() / 1000 - d.updated) / 60)) : -1 }
  function setUnit(u) { root.settingsCmd(["set", "weather.unit", u]) }
  function pick(r) {
    var loc = { name: r.name, lat: r.lat, lon: r.lon, country: r.country || "" }
    root.settingsCmd(["set", "weather.location", JSON.stringify(loc)])
    results = []; query = ""; note = "Showing " + r.name; refreshTimer.restart()
  }
  Timer { id: refreshTimer; interval: 700; onTriggered: wc.w.weatherRefresh(true) }
  onOpenChanged: if (open) { note = ""; results = []; w.weatherRefresh(false) }
  Cmd { id: sCmd; root: wc.root; tag: "weather-search"
    onDone: function(data, ok) { wc.searching = false; wc.results = ok && Array.isArray(data) ? data : []; wc.note = wc.results.length === 0 ? "No city found. Check the spelling or are you offline?" : "" } }
  function doSearch() { if (query.trim().length < 2 || searching) return; searching = true; note = ""; sCmd.run(["sd-weather", "search", query.trim()]) }

  Flickable {
    anchors.fill: parent; clip: true; contentHeight: col.implicitHeight + 6; boundsBehavior: Flickable.StopAtBounds
    Column {
      id: col; width: parent.width; spacing: 10
      // change city
      Text { textFormat: Text.PlainText; text: wc.has ? Tr.t("CHANGE CITY") : Tr.t("PICK YOUR CITY"); color: "#88ffffff"; font { pixelSize: 10; letterSpacing: 1.2; weight: Font.DemiBold } }
      Row {
        width: parent.width; spacing: 8
        Rectangle {
          width: parent.width - sb.width - 8; height: 32; radius: 16; color: "#1c1f2b"; border.color: ti.activeFocus ? "#4CC2FF" : "#33ffffff"; border.width: 1
          TextInput { id: ti; anchors { fill: parent; leftMargin: 14; rightMargin: 14 } verticalAlignment: TextInput.AlignVCenter; color: "#ffffff"; font.pixelSize: 13; clip: true; selectByMouse: true
            text: wc.query; onTextChanged: wc.query = text; Keys.onReturnPressed: wc.doSearch(); Keys.onEnterPressed: wc.doSearch()
            Text { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; visible: ti.text === ""; color: "#66ffffff"; font.pixelSize: 13; text: Tr.t("City name, then Enter") } }
        }
        Pill { id: sb; anchors.verticalCenter: parent.verticalCenter; label: wc.searching ? "..." : Tr.t("Search"); accent: true; onClicked: wc.doSearch() }
      }
      Text { textFormat: Text.PlainText; visible: wc.note !== ""; width: parent.width; wrapMode: Text.Wrap; color: "#ffb454"; font.pixelSize: 11; text: wc.note }
      Repeater {
        model: wc.results
        delegate: Rectangle {
          required property var modelData
          width: col.width; height: 36; radius: 9; color: rm.containsMouse ? "#2a3346" : "#12ffffff"
          Text { x: 12; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 24; elide: Text.ElideRight; color: "#ffffff"; font.pixelSize: 12
            text: modelData.name + (modelData.region ? ", " + modelData.region : "") + (modelData.country ? "  -  " + modelData.country : "") }
          MouseArea { id: rm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: wc.pick(modelData) }
        }
      }
      // now
      Row {
        width: parent.width; spacing: 14; visible: wc.has
        Image { width: 84; height: 84; source: wc.icon(wc.d.code, wc.d.isDay !== false); sourceSize: Qt.size(96, 96); smooth: true }
        Column {
          anchors.verticalCenter: parent.verticalCenter; spacing: 1
          Text { textFormat: Text.PlainText; text: wc.d.place || Tr.t("Weather"); color: "#ccffffff"; font.pixelSize: 13 }
          Text { textFormat: Text.PlainText; text: wc.deg(wc.d.temp); color: "#ffffff"; font.pixelSize: 46; font.weight: Font.Bold }
          Text { textFormat: Text.PlainText; text: (wc.d.text || "") + "   -   feels like " + wc.deg(wc.d.feels) + (wc.d.wind !== undefined ? "   -   wind " + wc.d.wind + " km/h" : ""); color: "#b3ffffff"; font.pixelSize: 12 }
        }
      }
      Text { visible: !wc.has; width: parent.width; wrapMode: Text.Wrap; color: "#ffb454"; font.pixelSize: 13
        text: wc.d.problem === "no-location" ? Tr.t("Pick your city above to see the weather.") : (wc.d.problem === "offline" ? Tr.t("Can not reach the weather service right now. Showing nothing rather than guessing.") : Tr.t("Loading the weather...")) }
      Text { visible: wc.has && (wc.d.stale === true || wc.d.problem === "offline"); width: parent.width; color: "#ffb454"; font.pixelSize: 11; wrapMode: Text.Wrap
        text: Tr.t("Offline - these numbers are from ") + wc.ago() + " minutes ago." }
      Row {
        spacing: 8
        Pill { label: Tr.t("Refresh"); onClicked: wc.w.weatherRefresh(true) }
        Pill { label: "\u00b0C"; accent: !wc.fahrenheit; onClicked: wc.setUnit("C") }
        Pill { label: "\u00b0F"; accent: wc.fahrenheit; onClicked: wc.setUnit("F") }
        Text { textFormat: Text.PlainText; visible: wc.has && wc.ago() >= 0; anchors.verticalCenter: parent.verticalCenter; color: "#80ffffff"; font.pixelSize: 11; text: Tr.t("updated ") + wc.ago() + " min ago" }
      }
      // next hours
      Text { visible: wc.has && (wc.d.hourly || []).length > 0; text: "NEXT HOURS"; color: "#88ffffff"; font { pixelSize: 10; letterSpacing: 1.2; weight: Font.DemiBold } }
      ListView {
        visible: wc.has && (wc.d.hourly || []).length > 0
        width: parent.width; height: 92; orientation: ListView.Horizontal; spacing: 6; clip: true; boundsBehavior: Flickable.StopAtBounds
        model: wc.d.hourly || []
        delegate: Rectangle {
          required property var modelData
          width: 56; height: 90; radius: 10; color: "#12ffffff"
          Column { anchors.centerIn: parent; spacing: 2
            Text { textFormat: Text.PlainText; anchors.horizontalCenter: parent.horizontalCenter; text: wc.hourName(modelData.t); color: "#b3ffffff"; font.pixelSize: 10 }
            Image { anchors.horizontalCenter: parent.horizontalCenter; width: 32; height: 32; source: wc.icon(modelData.code, true); sourceSize: Qt.size(48, 48); smooth: true }
            Text { textFormat: Text.PlainText; anchors.horizontalCenter: parent.horizontalCenter; text: wc.deg(modelData.temp); color: "#ffffff"; font.pixelSize: 13; font.weight: Font.DemiBold }
            Text { textFormat: Text.PlainText; anchors.horizontalCenter: parent.horizontalCenter; text: modelData.rain > 0 ? modelData.rain + "%" : " "; color: "#4CC2FF"; font.pixelSize: 9 } }
        }
      }
      // the week
      Text { visible: wc.has && (wc.d.daily || []).length > 0; text: "THE WEEK"; color: "#88ffffff"; font { pixelSize: 10; letterSpacing: 1.2; weight: Font.DemiBold } }
      Repeater {
        model: wc.has ? (wc.d.daily || []) : []
        delegate: Rectangle {
          required property var modelData
          width: col.width; height: 38; radius: 9; color: "#0cffffff"
          Text { textFormat: Text.PlainText; x: 12; anchors.verticalCenter: parent.verticalCenter; width: 62; text: wc.dayName(modelData.d); color: "#ffffff"; font.pixelSize: 12 }
          Image { x: 78; anchors.verticalCenter: parent.verticalCenter; width: 28; height: 28; source: wc.icon(modelData.code, true); sourceSize: Qt.size(48, 48); smooth: true }
          Text { textFormat: Text.PlainText; x: 114; anchors.verticalCenter: parent.verticalCenter; text: (modelData.rain > 0 ? modelData.rain + "% rain" : ""); color: "#4CC2FF"; font.pixelSize: 11 }
          Text { textFormat: Text.PlainText; anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; text: wc.deg(modelData.hi) + "  /  " + wc.deg(modelData.lo); color: "#ffffff"; font.pixelSize: 12 }
        }
      }
    }
  }
}
