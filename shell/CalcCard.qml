// In-dock calculator: basic + scientific, keyboard input, history of the last 5, copy via wl-copy.
// The expression evaluator is a hand-written tokenizer + shunting-yard parser (no eval, no
// Function, no Qt.binding on user text): every user string goes through evaluate() below, which
// returns {ok, value, text, err, incomplete} and never throws.
// Nothing runs while the card is closed (no timers; wl-copy only when you press copy).
import QtQuick
import Quickshell
import Quickshell.Io

Card {
  id: cc
  required property var root
  title: Tr.t("Calculator")
  cw: 344; ch: sci ? 704 : 596

  property bool sci: false
  property bool deg: true                      // angle unit for sin/cos/tan and inverses
  property string expr: ""
  property bool justEvaluated: false           // the last key was "=": a digit starts afresh
  property string errText: ""
  property var history: []                     // newest first: [{expr, result}] (max 5)
  property bool hasWlCopy: false
  property string copied: ""                   // brief "Copied" note

  // ============================================================ evaluator
  readonly property var fnNames: ["sin", "cos", "tan", "asin", "acos", "atan", "ln", "log", "sqrt", "abs", "exp"]
  readonly property var constants: ({ pi: Math.PI, e: Math.E })

  function menuTest() { ctx.show(120, 120, "Calculator", calcEntries()) }
  function calcEntries() { return [
            { label: Tr.t("Copy the result"), disabled: !hasWlCopy, run: function() { copyResult() } },
            { label: Tr.t("Copy the expression"), disabled: expr === "" || !hasWlCopy, run: function() { Quickshell.execDetached(["wl-copy", expr]) } },
            { sep: true },
            { label: Tr.t("Clear"), run: function() { expr = "" } },
            { label: Tr.t("History: clear all"), disabled: history.length === 0, run: function() { history = [] } } ] }
  function fail(msg, incomplete) { throw { calc: true, msg: msg, incomplete: incomplete === true } }

  function tokenize(src) {
    var s = String(src), out = [], i = 0, m
    var isOperand = function (t) { return t && (t.t === "n" || t.t === ")" || t.t === "post") }
    while (i < s.length) {
      var ch = s.charAt(i)
      if (ch === " " || ch === "\t" || ch === "\n" || ch === ",") { i++; continue }
      var prev = out.length ? out[out.length - 1] : null
      var startsOperand = false, tok = null
      if ((ch >= "0" && ch <= "9") || ch === ".") {
        m = /^(\d+\.?\d*|\.\d+)(?:[eE][+-]?\d+)?/.exec(s.substring(i))
        if (!m) fail("Malformed number '" + ch + "'")
        i += m[0].length
        if (s.charAt(i) === ".") fail("Malformed number")
        tok = { t: "n", v: parseFloat(m[0]) }; startsOperand = true
      } else if ((ch >= "a" && ch <= "z") || (ch >= "A" && ch <= "Z")) {
        m = /^[A-Za-z]+/.exec(s.substring(i)); i += m[0].length
        var name = m[0].toLowerCase()
        if (constants[name] !== undefined && constants.hasOwnProperty(name)) { tok = { t: "n", v: constants[name] }; startsOperand = true }
        else if (fnNames.indexOf(name) >= 0) tok = { t: "f", n: name }
        else fail("Unknown name '" + m[0] + "'")
      } else if (ch === "π") { i++; tok = { t: "n", v: Math.PI }; startsOperand = true }
      else if (ch === "√") { i++; tok = { t: "f", n: "sqrt" } }
      else if ("+-*/^%!()".indexOf(ch) >= 0) { i++; tok = { t: ch === "%" || ch === "!" ? "post" : (ch === "(" || ch === ")" ? ch : "op"), o: ch } }
      else if (ch === "×" || ch === "·") { i++; tok = { t: "op", o: "*" } }
      else if (ch === "÷") { i++; tok = { t: "op", o: "/" } }
      else if (ch === "−" || ch === "–") { i++; tok = { t: "op", o: "-" } }
      else fail("Unexpected '" + ch + "'")
      // implicit multiplication: 2(3), 2pi, (1)(2), 3sin(1), pi 2
      var startsValue = startsOperand || tok.t === "(" || tok.t === "f"
      if (isOperand(prev) && startsValue) out.push({ t: "op", o: "*" })
      out.push(tok)
    }
    return out
  }

  // tokens -> reverse Polish notation. Throws calc errors; "incomplete" ones mean "still typing".
  function toRpn(tokens) {
    var out = [], st = [], prevOperand = false, depth = 0
    var prec = { "+": 1, "-": 1, "*": 2, "/": 2, "neg": 3, "^": 4 }
    var rightAssoc = { "^": true, "neg": true }
    for (var i = 0; i < tokens.length; i++) {
      var t = tokens[i]
      if (t.t === "n") { out.push(t); prevOperand = true }
      else if (t.t === "f") {
        var nx = tokens[i + 1]
        if (!nx) fail("Function needs ( )", true)
        if (nx.t !== "(") fail(t.n + " needs ( )")
        st.push(t); prevOperand = false
      }
      else if (t.t === "(") { st.push(t); depth++; prevOperand = false }
      else if (t.t === ")") {
        if (depth === 0) fail("Unmatched )")
        if (!prevOperand) fail(i > 0 && tokens[i - 1].t === "(" ? "Empty ( )" : "Missing value before )")
        while (st.length && st[st.length - 1].t !== "(") out.push(st.pop())
        st.pop(); depth--
        if (st.length && st[st.length - 1].t === "f") out.push(st.pop())
        prevOperand = true
      }
      else if (t.t === "post") {
        if (!prevOperand) fail("Misplaced " + t.o)
        out.push(t)
      }
      else if (t.t === "op") {
        var o = t.o
        if (!prevOperand) {
          if (o === "-") { st.push({ t: "op", o: "neg" }); continue }       // prefix: pops nothing
          if (o === "+") continue
          fail("Misplaced " + o)
        }
        while (st.length) {
          var top = st[st.length - 1]
          if (top.t !== "op") break
          var tp = prec[top.o], op = prec[o]
          if (tp > op || (tp === op && !rightAssoc[o])) out.push(st.pop()); else break
        }
        st.push(t); prevOperand = false
      }
    }
    if (!tokens.length) fail("Empty", true)
    if (!prevOperand) fail("Incomplete expression", true)
    while (st.length) {                       // auto-close missing ")"
      var x = st.pop()
      if (x.t === "(") continue
      out.push(x)
    }
    return out
  }

  function fact(n) {
    if (n < 0 || n !== Math.floor(n)) fail("Factorial needs a whole number ≥ 0")
    if (n > 170) fail("Result too large")
    var r = 1
    for (var i = 2; i <= n; i++) r *= i
    return r
  }
  function rad(x) { return deg ? x * Math.PI / 180 : x }
  function snap(r) { return Math.abs(r) < 1e-12 ? 0 : r }
  function callFn(n, x) {
    switch (n) {
      case "sin": return snap(Math.sin(rad(x)))
      case "cos": return snap(Math.cos(rad(x)))
      case "tan":
        if (deg ? (Math.abs(((x % 180) + 180) % 180 - 90) < 1e-9) : (Math.abs(Math.cos(x)) < 1e-12)) fail("tan is undefined here")
        return snap(Math.tan(rad(x)))
      case "asin": if (x < -1 || x > 1) fail("asin needs −1…1"); return snap(deg ? Math.asin(x) * 180 / Math.PI : Math.asin(x))
      case "acos": if (x < -1 || x > 1) fail("acos needs −1…1"); return snap(deg ? Math.acos(x) * 180 / Math.PI : Math.acos(x))
      case "atan": return snap(deg ? Math.atan(x) * 180 / Math.PI : Math.atan(x))
      case "ln": if (x <= 0) fail("ln needs a positive number"); return Math.log(x)
      case "log": if (x <= 0) fail("log needs a positive number"); return snap(Math.log(x) / Math.LN10)
      case "sqrt": if (x < 0) fail("sqrt of a negative number"); return Math.sqrt(x)
      case "abs": return Math.abs(x)
      case "exp": return Math.exp(x)
    }
    fail("Unknown function " + n)
  }

  function evalRpn(rpn) {
    var st = []
    for (var i = 0; i < rpn.length; i++) {
      var t = rpn[i], a, b, r
      if (t.t === "n") { st.push(t.v); continue }
      if (t.t === "f") {
        if (!sci) fail("'" + t.n + "' needs Scientific mode")
        if (!st.length) fail("Malformed expression")
        r = callFn(t.n, st.pop())
      } else if (t.t === "post") {
        if (!st.length) fail("Malformed expression")
        a = st.pop()
        if (t.o === "%") r = a / 100
        else { if (!sci) fail("'!' needs Scientific mode"); r = fact(a) }
      } else if (t.o === "neg") {
        if (!st.length) fail("Malformed expression")
        r = -st.pop()
      } else {
        if (st.length < 2) fail("Malformed expression")
        b = st.pop(); a = st.pop()
        if (t.o === "+") r = a + b
        else if (t.o === "-") r = a - b
        else if (t.o === "*") r = a * b
        else if (t.o === "/") { if (b === 0) fail("Division by zero"); r = a / b }
        else if (t.o === "^") {
          r = Math.pow(a, b)
          if (a === 0 && b < 0) fail("Division by zero")
        }
        else fail("Unknown operator")
      }
      if (typeof r !== "number" || isNaN(r)) fail("Undefined")
      if (!isFinite(r)) fail("Result too large")
      st.push(r)
    }
    if (st.length !== 1) fail("Malformed expression")
    return st[0]
  }

  function fmt(v) {
    if (v === 0) return "0"
    var n = Number(v.toPrecision(12))
    var a = Math.abs(n)
    if (a >= 1e15 || a < 1e-9) return n.toExponential(8).replace(/\.?0+e/, "e")
    return String(n)
  }

  // the single entry point for user text. Never throws.
  function evaluate(src) {
    try {
      var v = evalRpn(toRpn(tokenize(src)))
      return { ok: true, value: v, text: fmt(v), err: "", incomplete: false }
    } catch (e) {
      if (e && e.calc) return { ok: false, value: NaN, text: "", err: e.msg, incomplete: e.incomplete }
      root.log("calc: unexpected evaluator error: " + e)
      return { ok: false, value: NaN, text: "", err: "Error", incomplete: false }
    }
  }

  // ============================================================ the keypad logic
  readonly property var live: expr === "" ? ({ ok: false, text: "", err: "", incomplete: true }) : evaluate(expr)
  readonly property string shown: expr

  function isOpChar(c) { return "+-*/^".indexOf(c) >= 0 }
  function press(s) {                          // a key or a pasted/typed piece of an expression
    errText = ""; copied = ""
    if (justEvaluated) {
      // after "=": an operator continues with the result, anything else starts a new sum
      if (!(s.length === 1 && (isOpChar(s) || s === "%" || s === "!"))) expr = ""
      justEvaluated = false
    }
    expr = expr + s
  }
  function back() {
    errText = ""; justEvaluated = false
    var m = /(asin|acos|atan|sqrt|sin|cos|tan|log|abs|exp|ln)\($/.exec(expr)
    expr = m ? expr.substring(0, expr.length - m[0].length) : expr.substring(0, expr.length - 1)
  }
  function clear() { expr = ""; errText = ""; justEvaluated = false; copied = "" }
  function equals() {
    if (expr === "") return
    var r = evaluate(expr)
    if (!r.ok) { errText = r.incomplete ? "Incomplete expression" : r.err; return }
    errText = ""
    history = [{ expr: expr, result: r.text }].concat(history).slice(0, 5)
    expr = r.text; justEvaluated = true
  }
  function useHistory(i) { if (i < history.length) { expr = history[i].result; justEvaluated = true; errText = "" } }

  function copyResult() {
    var txt = justEvaluated ? expr : (live.ok ? live.text : "")
    if (!txt || !hasWlCopy) return
    copier.command = ["wl-copy", txt]; copier.running = true
    copied = "Copied " + txt
  }
  Process {
    id: copier
    stderr: StdioCollector { onStreamFinished: if (text.length) cc.root.log("calc wl-copy stderr: " + text.trim()) }
    onExited: function (code) { if (code !== 0) { cc.root.log("calc: wl-copy exit " + code); cc.copied = "" } }
  }
  Process {
    id: probe
    command: ["sh", "-c", "command -v wl-copy"]
    stdout: StdioCollector { onStreamFinished: cc.hasWlCopy = text.trim().length > 0 }
    stderr: StdioCollector { onStreamFinished: if (text.length) cc.root.log("calc probe stderr: " + text.trim()) }
  }
  onOpenChanged: { if (open) { probe.running = true; keys.forceActiveFocus() } }

  // keyboard: digits, operators, letters (sin, cos, pi…), Enter/=, Backspace, Esc/Delete clear, Ctrl+C copy
  Item {
    id: keys
    anchors.fill: parent
    focus: true
    Keys.onPressed: function (ev) {
      var k = ev.key, tx = ev.text
      if ((ev.modifiers & Qt.ControlModifier) && k === Qt.Key_C) { cc.copyResult(); ev.accepted = true; return }
      if (k === Qt.Key_Return || k === Qt.Key_Enter || tx === "=") { cc.equals(); ev.accepted = true }
      else if (k === Qt.Key_Backspace) { cc.back(); ev.accepted = true }
      else if (k === Qt.Key_Delete) { cc.clear(); ev.accepted = true }
      else if (k === Qt.Key_Escape) { if (cc.expr !== "") cc.clear(); else cc.open = false; ev.accepted = true }
      else if (tx.length === 1 && /[0-9.+\-*\/^()%!a-zA-Z×÷π√]/.test(tx)) {
        cc.press(tx === "x" || tx === "X" ? "*" : tx)
        ev.accepted = true
      }
    }
  }

  // ============================================================ UI
  function pretty(s) { return s.replace(/\*/g, "×").replace(/\//g, "÷").replace(/pi/g, "π").replace(/-/g, "−") }

  Column {
    anchors.fill: parent; spacing: 8

    // mode row
    Row {
      spacing: 6
      Pill { label: Tr.t("Basic"); accent: !cc.sci; onClicked: cc.sci = false }
      Pill { label: Tr.t("Scientific"); accent: cc.sci; onClicked: cc.sci = true }
      Item { width: 12; height: 1 }
      Pill { visible: cc.sci; label: Tr.t("Deg"); accent: cc.deg; onClicked: cc.deg = true }
      Pill { visible: cc.sci; label: Tr.t("Rad"); accent: !cc.deg; onClicked: cc.deg = false }
    }

    // display
    Rectangle {
      id: dispBox
      width: parent.width; height: 74; radius: 12; color: "#11141c"; border.color: "#22ffffff"; border.width: 1
      MouseArea { anchors.fill: parent; acceptedButtons: Qt.RightButton
        onClicked: function(m) {
          cc.menuAt(dispBox, m.x, m.y, "Calculator", cc.calcEntries())
        } }
      Text {
        x: 12; y: 8; width: parent.width - 24; horizontalAlignment: Text.AlignRight; elide: Text.ElideLeft
        text: cc.pretty(cc.shown) || "0"; color: cc.expr === "" ? "#66ffffff" : "#ffffff"; font.pixelSize: 20
      }
      Text {
        id: resLine
        x: 12; y: 40; width: parent.width - 24 - (cc.hasWlCopy ? 56 : 0); horizontalAlignment: Text.AlignRight; elide: Text.ElideRight
        text: cc.errText !== "" ? cc.errText
              : (cc.justEvaluated ? "" : (cc.live.ok ? "= " + cc.live.text : (!cc.live.incomplete ? cc.live.err : "")))
        color: cc.errText !== "" ? "#ff8080" : (cc.live.ok || cc.justEvaluated ? "#4CC2FF" : "#99ff9a9a"); font.pixelSize: 15
      }
      Pill {
        visible: cc.hasWlCopy
        anchors { left: parent.left; bottom: parent.bottom; margins: 8 }
        height: 22; label: cc.copied !== "" ? Tr.t("Copied") : Tr.t("Copy")
        onClicked: cc.copyResult()
      }
    }

    // history
    Column {
      width: parent.width; spacing: 1
      Text { visible: cc.history.length === 0; text: Tr.t("History: last 5 results appear here"); color: "#66ffffff"; font.pixelSize: 11 }
      Repeater {
        model: cc.history
        delegate: Rectangle {
          required property var modelData
          required property int index
          width: parent.width; height: 18; radius: 4; color: hm.containsMouse ? "#2a3346" : "transparent"
          Text { x: 6; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 100; elide: Text.ElideLeft; color: "#99ffffff"; font.pixelSize: 11; text: cc.pretty(modelData.expr) }
          Text { anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter; color: "#ffffff"; font.pixelSize: 12; text: "= " + modelData.result }
          MouseArea { id: hm; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: function(m) {
              if (m.button !== Qt.RightButton) { cc.useHistory(index); return }
              cc.menuAt(hm, m.x, m.y, cc.pretty(modelData.expr) + " = " + modelData.result, [
                { label: Tr.t("Use this result"), run: function() { cc.useHistory(index) } },
                { label: Tr.t("Copy result"), run: function() { Quickshell.execDetached(["wl-copy", String(modelData.result)]) } },
                { label: Tr.t("Copy expression"), run: function() { Quickshell.execDetached(["wl-copy", String(modelData.expr)]) } },
                { label: Tr.t("Remove from history"), danger: true, run: function() { cc.history = cc.history.filter(function(h, i) { return i !== index }) } }
              ])
            } }
        }
      }
    }

    // scientific keys
    Grid {
      visible: cc.sci; columns: 5; spacing: 6; width: parent.width
      Repeater {
        model: [["sin", "sin("], ["cos", "cos("], ["tan", "tan("], ["ln", "ln("], ["log", "log("],
                ["√", "sqrt("], ["xʸ", "^"], ["x!", "!"], ["π", "pi"], ["e", "e"],
                ["asin", "asin("], ["acos", "acos("], ["atan", "atan("], ["abs", "abs("], ["x²", "^2"]]
        delegate: Rectangle {
          required property var modelData
          width: (parent.width - 4 * 6) / 5; height: 30; radius: 8
          color: sm.containsMouse ? "#2a3346" : "#161a24"; border.color: "#22ffffff"; border.width: 1
          Text { anchors.centerIn: parent; text: modelData[0]; color: "#4CC2FF"; font.pixelSize: 13 }
          MouseArea { id: sm; anchors.fill: parent; hoverEnabled: true; onClicked: cc.press(modelData[1]) }
        }
      }
    }

    // keypad
    Grid {
      columns: 4; spacing: 6; width: parent.width
      Repeater {
        model: [["C", "C"], ["(", "("], [")", ")"], ["⌫", "B"],
                ["7", "7"], ["8", "8"], ["9", "9"], ["÷", "/"],
                ["4", "4"], ["5", "5"], ["6", "6"], ["×", "*"],
                ["1", "1"], ["2", "2"], ["3", "3"], ["−", "-"],
                ["0", "0"], [".", "."], ["%", "%"], ["+", "+"]]
        delegate: Rectangle {
          required property var modelData
          readonly property bool isOp: "÷×−+".indexOf(modelData[0]) >= 0
          width: (parent.width - 3 * 6) / 4; height: 40; radius: 10
          color: km.containsMouse ? "#2a3346" : (isOp ? "#1f2a40" : "#1c1f2b"); border.color: "#33ffffff"; border.width: 1
          Text { anchors.centerIn: parent; text: modelData[0]; color: isOp || modelData[0] === "C" ? "#4CC2FF" : "#ffffff"; font.pixelSize: 17 }
          MouseArea {
            id: km; anchors.fill: parent; hoverEnabled: true
            onClicked: { var k = modelData[1]; if (k === "C") cc.clear(); else if (k === "B") cc.back(); else cc.press(k); keys.forceActiveFocus() }
          }
        }
      }
    }
    Rectangle {
      width: parent.width; height: 40; radius: 10; color: eqm.containsMouse ? "#6fd0ff" : "#4CC2FF"
      Text { anchors.centerIn: parent; text: "="; color: "#0b1220"; font.pixelSize: 20; font.weight: Font.DemiBold }
      MouseArea { id: eqm; anchors.fill: parent; hoverEnabled: true; onClicked: { cc.equals(); keys.forceActiveFocus() } }
    }
  }
}
