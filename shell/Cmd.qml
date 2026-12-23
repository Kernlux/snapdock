// Runs one backend command at a time; stdout parsed as JSON; stderr is ALWAYS
// logged (never swallowed). `done(data, ok)` fires when the output is complete.
import QtQuick
import Quickshell.Io

Item {
  id: c
  required property var root
  property string tag: "cmd"
  property bool wantJson: true
  property bool busy: p.running
  property int lastCode: 0
  signal done(var data, bool ok)
  function run(args) {
    if (p.running) { root.log(tag + ": busy, dropped " + JSON.stringify(args)); return false }
    var bin = root.binDir
    p.command = [bin ? bin + "/" + args[0] : args[0]].concat(args.slice(1)); p.running = true; return true
  }
  Process {
    id: p
    stdout: StdioCollector {
      onStreamFinished: {
        var d = null, ok = true
        if (c.wantJson) { try { d = JSON.parse(text) } catch (e) { ok = false; root.log(c.tag + ": bad JSON: " + e) } }
        else d = text
        c.done(d, ok)
      }
    }
    stderr: StdioCollector { onStreamFinished: if (text.length) root.log(c.tag + " stderr: " + text.trim()) }
    onExited: function(code) { c.lastCode = code; if (code !== 0) root.log(c.tag + " exit " + code) }
  }
}
