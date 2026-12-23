// Desktop widgets: small see-through boxes (Crypto, Stocks, Flights, Sports, Weather, AI fuel, Clock) you turn on from a right-click on the dock.
// Its OWN program (own quickshell, own service): if it stops, the dock and the top bar do not notice. It never touches the compositor config.
// Reads ~/.config/snapdock/settings.json (widgets, widgetPos, ticker, weather). The only things it writes, through sd-settings and only after YOU
// drag, resize or close a widget: widgets and widgetPos (numbers and a fixed list of names).
import QtQuick
import Quickshell
import Quickshell.Io

ShellRoot {
  id: root
  readonly property string cfgDir: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/snapdock"
  readonly property var kindIds: ["crypto", "stocks", "flights", "sports", "weather", "fuel", "clock"]

  WModel { id: wmodel }

  FileView {
    id: sf
    path: root.cfgDir + "/settings.json"
    watchChanges: true
    onFileChanged: reload()
    onLoaded: {
      try {
        var d = JSON.parse(text())
        var tk = d.ticker || {}
        wmodel.tickerSig = JSON.stringify(tk)
        wmodel.clock24h = d.clock24h === true
        var wl = d["weather.location"]
        wmodel.weatherF = d["weather.unit"] === "F"
        wmodel.weatherSig = JSON.stringify(d["weather.location"] || null)
        wmodel.weatherOk = !!wl && typeof wl === "object" && typeof wl.lat === "number" && typeof wl.lon === "number"
        var pos = (d.widgetPos && typeof d.widgetPos === "object") ? d.widgetPos : {}
        wmodel.pos = pos
        // an unknown name is dropped here too (the dock's settings helper already did it; this is the second lock)
        wmodel.kinds = (Array.isArray(d.widgets) ? d.widgets : []).filter(function(x, i, a) { return typeof x === "string" && root.kindIds.indexOf(x) >= 0 && a.indexOf(x) === i }).slice(0, 20)
      } catch (e) { }
    }
  }

  WLayer { wm: wmodel; front: false }
  WLayer { wm: wmodel; front: true }

  IpcHandler {
    target: "snapdockwidgets"
    function ping(): string { return "pong" }
    function status(): string { return "widgets=" + wmodel.kinds.join(",") + " screens=" + Quickshell.screens.length + " items=" + wmodel.items.length + " wx=" + (wmodel.weatherText !== "" ? 1 : 0) + " fuel=" + wmodel.fuelPct }
  }
}
