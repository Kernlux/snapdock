pragma Singleton
// SnapDock's languages: Tr.t("English text") gives the text in the chosen language, or the English text itself when there is no translation.
// The catalogues are plain data files (i18n/<code>.json: English text -> translated text) shipped with the package; only a code from the fixed
// list below ever reaches a file name, a catalogue is read as data (never run), every entry must be a short string without markup characters.
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
  id: tr
  readonly property var codes: ["en", "es", "fr", "de", "pt", "it", "nl", "pl", "sv", "da", "nb", "fi", "is", "tr", "el", "hu", "lt", "ga", "ca", "bs", "ar", "ur", "hi", "bn", "ta", "si", "th", "vi", "fil", "ja", "ko", "zh", "uz"]
  property string code: "en"              // the language in use (set by shell.qml from the setting "language")
  property var table: ({})                // English text -> translated text, for `code`
  readonly property bool rtl: code === "ar" || code === "ur"
  function t(s) { var v = table[s]; return (typeof v === "string" && v.length > 0) ? v : s }
  // a setting ("auto" or a code) and the computer's language (LC_ALL / LC_MESSAGES / LANG) -> a shipped code, else English
  function pick(setting, system) {
    var c = String(setting || "auto")
    if (c === "auto") c = norm(system)
    return codes.indexOf(c) >= 0 ? c : "en"
  }
  function norm(v) {
    var c = String(v || "").split(".")[0].split("@")[0].toLowerCase().replace(/-/g, "_")
    if (/^(no|nb|nn)(_|$)/.test(c)) return "nb"
    if (/^(fil|tl)(_|$)/.test(c)) return "fil"
    return c.split("_")[0]
  }
  function load(text) {
    var out = {}, d = null
    try { d = JSON.parse(text) } catch (e) { d = null }
    if (d && typeof d === "object" && !Array.isArray(d)) {
      var n = 0
      for (var k in d) {
        var v = d[k]
        if (typeof k !== "string" || typeof v !== "string" || k.length > 600 || v.length > 900 || v.length === 0) continue
        if (/[<>]/.test(v) && !/[<>]/.test(k)) continue     // markup characters only where the English has them
        out[k] = v
        if (++n > 3000) break
      }
    }
    table = out
  }
  FileView {
    // the catalogues sit next to the shell folder: <install>/shell/Tr.qml -> <install>/i18n/<code>.json (the code is one of the fixed list, nothing else reaches the name)
    path: (tr.code === "en" || tr.codes.indexOf(tr.code) < 0) ? "" : String(Quickshell.shellDir) + "/../i18n/" + tr.code + ".json"
    onLoaded: tr.load(text())
    onLoadFailed: tr.table = ({})
  }
}
