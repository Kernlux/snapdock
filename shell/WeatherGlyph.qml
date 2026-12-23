// WeatherGlyph — the dock weather as a large glossy object + a bold temperature (SnapDock 4.0).
//   WeatherGlyph { size: 64; code: widgets.weather.code; isDay: widgets.weather.isDay; temp: widgets.weatherText }
// `size` is the icon's edge (the lead picks ~1.4 x the app icon size). The temperature sits to its
// right, so the whole thing is (size + label) wide and `size` tall. Rest state = one flat PNG and one
// Text: no timers, no animations, no polling.
// The code -> icon mapping is exactly Weather.qml's iconName() from 3.5.7 and is unit-tested in
// sdx-clock/shell.qml (ipc `wxtest`).
import QtQuick

Item {
  id: wg
  property real size: 64
  property int code: 3
  property bool isDay: true
  property string temp: "--"
  property bool stale: false
  property bool showTemp: true

  // 0 clear | 1-2 partly | 3 cloud | 45/48 fog | >=95 storm | 71-77,85,86 snow | >=51 rain | else cloud
  function iconName(c, day) {
    if (c === 0) return day ? "weather-sun" : "weather-night-clear"
    if (c === 1 || c === 2) return day ? "weather-partly-cloudy" : "weather-night-cloud"
    if (c === 3) return "weather-cloud"
    if (c === 45 || c === 48) return "weather-fog"
    if (c >= 95) return "weather-storm"
    if ((c >= 71 && c <= 77) || c === 85 || c === 86) return "weather-snow"
    if (c >= 51) return "weather-rain"
    return "weather-cloud"
  }
  readonly property int bucket: size <= 48 ? 48 : size <= 64 ? 64 : size <= 96 ? 96 : 128
  readonly property string name: iconName(code, isDay)

  implicitWidth: showTemp ? size + lbl.implicitWidth + size * 0.04 : size
  implicitHeight: size
  width: implicitWidth; height: implicitHeight

  Image {
    id: ico
    width: wg.size; height: wg.size
    source: Qt.resolvedUrl("icons/" + wg.name + "@" + wg.bucket + ".png")
    sourceSize: Qt.size(wg.bucket, wg.bucket)
    smooth: true; mipmap: true; cache: true; asynchronous: false
  }
  Text {
    id: lbl
    visible: wg.showTemp
    x: wg.size + wg.size * 0.02
    anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: wg.size * 0.02
    text: wg.temp + (wg.stale ? "*" : "")
    color: "#ffffff"
    font.pixelSize: Math.round(wg.size * 0.42); font.weight: Font.Bold
    style: Text.Outline; styleColor: Qt.alpha("#000000", 0.55)
  }
}
