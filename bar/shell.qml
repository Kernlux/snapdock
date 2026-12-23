// SnapDock top bar: its OWN program, separate from the dock and from the Omarchy shell. If it stops, bin/snapdock-bar brings the stock bar back.
// Reads: ~/.config/snapdock/settings.json (barLook = a | b | c, clock24h). Writes nothing.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

ShellRoot {
  id: root
  property string look: "a"
  readonly property string cfgDir: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/snapdock"

  FileView {
    id: sf
    path: root.cfgDir + "/settings.json"
    watchChanges: true
    onFileChanged: reload()
    onLoaded: {
      try {
        var d = JSON.parse(text())
        root.look = (d.barLook === "b" || d.barLook === "c") ? d.barLook : "a"     // anything else is "a": a bad file can never break the bar
        barModel.clock24h = d.clock24h === true
        barModel.menuMotion = d.menus === "slide" && d.animations !== false && d.lite !== "on"
        var tk = d.ticker || {}
        barModel.tickerSig = JSON.stringify(tk)
        var wl = d["weather.location"]
        barModel.weatherF = d["weather.unit"] === "F"
        barModel.weatherOn = !!wl && typeof wl === "object" && typeof wl.lat === "number" && typeof wl.lon === "number"
        barModel.tickerOn = tk.crypto === true || tk.stocks === true || tk.flights === true || tk.sports === true
        barModel.tools = (Array.isArray(d.barTools) ? d.barTools : []).filter(function(x, i, a) { return typeof x === "string" && barModel.toolIds.indexOf(x) >= 0 && a.indexOf(x) === i }).slice(0, 10)
        barModel.apps = (Array.isArray(d.barApps) ? d.barApps : []).filter(function(x) { return typeof x === "string" && /^[A-Za-z0-9][A-Za-z0-9._:@+-]{0,119}$/.test(x) && x.indexOf("..") < 0 }).slice(0, 12)
      } catch (e) { }
    }
  }

  BarModel { id: barModel }

  // the window list is loaded lazily by the compositor link: ask once at start and whenever a window opens (cheap, local), so the lane in look C
  // always knows the title of the window you are in
  Component.onCompleted: Hyprland.refreshToplevels()
  Connections { target: Hyprland; function onRawEvent(ev) { if (ev.name === "openwindow" || ev.name === "closewindow") Hyprland.refreshToplevels() } }

  Variants {
    model: Quickshell.screens
    BarWindow { bm: barModel; look: root.look }
  }

  IpcHandler {
    target: "snapdockbar"
    function ping(): string { return "pong" }
    function status(): string { return "look=" + root.look + " screens=" + Quickshell.screens.length + " active=" + (Hyprland.activeToplevel ? ("[" + Hyprland.activeToplevel.title + "]") : "none") + " toplevels=" + Hyprland.toplevels.values.length + " apps=" + barModel.apps.length + " lane=" + barModel.laneItems.length + " alert=" + (barModel.alertText !== "" ? 1 : 0) + " tools=" + barModel.tools.length + " fuel=" + barModel.fuelPct + " wx=" + (barModel.weatherText !== "" ? 1 : 0) + " maxlen=" + barModel.laneItems.reduce(function(a, x) { return Math.max(a, x.text.length) }, 0) }
  }
}
