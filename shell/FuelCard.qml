// AI fuel gauge card - the full 3.5.7 detail on the 4.0 card pattern (movable / pinnable / minimisable like every card).
// MONEY not tokens: prepaid providers show a wallet, subscription providers show quota windows. Never invents a number.
// Shows: the big dial + headline, the main-gauge picker, one block per provider (tokens today / all time, every limit as a bar with its
// reset time, per-model tokens and cost, a 7-day chart), hide / show gauges, live refresh, and a button for Omarchy's own agents panel.
// Reads only what bin/sd-fuel prints. The only thing it writes is the two settings gauge.provider / gauge.hidden, through the settings helper.
import QtQuick
import Quickshell

Card {
  id: fc
  required property var root
  readonly property var w: root.wid
  title: Tr.t("AI fuel")
  cw: 470
  ch: Math.min(700, (Where.screen() ? Where.screen().height : 800) - 160)
  mini: Text { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; color: "#ffffff"; font.pixelSize: 13; font.weight: Font.DemiBold; text: fc.hasData ? fc.bigText : "" }
  onOpenChanged: if (open) w.fuelRefresh(false)

  // ---------------------------------------------------------------- data
  readonly property var st: w.fuel || ({})
  readonly property bool hasData: st.agents !== undefined
  readonly property string provider: root.settingsRaw["gauge.provider"] || st.provider || "claude"
  readonly property real level: hasData && st.level !== null && st.level !== undefined ? Number(st.level) : -1
  readonly property int pct: level < 0 ? -1 : Math.round(level * 100)
  property date nowT: new Date()
  Timer { interval: 30000; repeat: true; running: fc.open && !fc.collapsed; onTriggered: fc.nowT = new Date() }

  readonly property var autoHidden: hasData ? st.agents.filter(function(a) {
    return !(a.limits && a.limits.length) && !a.balance && !a.wallet && !a.todayTokens && (a.totalTokens || 0) < 1000000 }).map(function(a) { return a.id }) : []
  readonly property var hiddenList: Array.isArray(root.settingsRaw["gauge.hidden"]) ? root.settingsRaw["gauge.hidden"] : autoHidden
  readonly property var shown: hasData ? (function() {
    var l = st.agents.filter(function(a) { return hiddenList.indexOf(a.id) < 0 }), first = null, rest = []
    for (var i = 0; i < l.length; i++) { if (l[i].id === provider) first = l[i]; else rest.push(l[i]) }
    return first ? [first].concat(rest) : l })() : []
  readonly property var addable: hasData ? st.agents.filter(function(a) { return hiddenList.indexOf(a.id) >= 0 }) : []
  readonly property var primaryAgent: { for (var i = 0; i < shown.length; i++) if (shown[i].id === provider) return shown[i]; return null }
  function setHidden(l) { root.settingsCmd(["set", "gauge.hidden", JSON.stringify(l)]); refreshSoon.restart() }
  function hideGauge(id) { var l = hiddenList.slice(); if (l.indexOf(id) < 0) l.push(id); setHidden(l) }
  function showGauge(id) { setHidden(hiddenList.filter(function(x) { return x !== id })) }
  function setPrimary(id) { root.settingsCmd(["set", "gauge.provider", id]); refreshSoon.restart() }
  Timer { id: refreshSoon; interval: 500; onTriggered: fc.w.fuelRefresh(false) }

  // ---------------------------------------------------------------- words and numbers
  function sym() { return st.currencySymbol ? st.currencySymbol : "$" }
  function money(v) { return sym() + (Number(v) || 0).toFixed(2) }
  function fmt(n) { n = Number(n) || 0; if (n >= 1e9) return (n / 1e9).toFixed(2) + " B"; if (n >= 1e6) return (n / 1e6).toFixed(1) + " M"; if (n >= 1e3) return (n / 1e3).toFixed(1) + " k"; return String(n) }
  function resetsIn(iso) {
    if (!iso) return ""
    var ms = new Date(iso).getTime() - nowT.getTime()
    if (isNaN(ms)) return ""
    if (ms <= 0) return "resets now"
    var m = Math.round(ms / 60000), d = Math.floor(m / 1440), h = Math.floor((m % 1440) / 60), mm = m % 60
    return "resets in " + (d > 0 ? d + "d " + h + "h" : h > 0 ? h + "h " + mm + "m" : mm + "m")
  }
  readonly property var primaryWallet: primaryAgent && primaryAgent.wallet ? primaryAgent.wallet : null
  readonly property bool isPrepaid: hasData && st.kind === "prepaid"
  readonly property bool moneyKnown: isPrepaid && primaryWallet !== null && Number(primaryWallet.total) > 0
  readonly property string bigText: !hasData ? "-" : isPrepaid ? (moneyKnown ? money(primaryWallet.remaining) : "no wallet")
    : (pct >= 0 ? pct + "%" : (primaryAgent && primaryAgent.todayTokens ? fmt(primaryAgent.todayTokens) : "-"))
  readonly property string bigSub: !hasData ? "" : isPrepaid ? (moneyKnown ? "left of " + money(primaryWallet.total) + "  -  " + pct + "%" : "no wallet data")
    : (pct >= 0 ? "of your allowance left" : (primaryAgent && primaryAgent.todayTokens ? "tokens today" : "no limit data"))
  function headline() {
    var lab = String(st.label || ""), a = primaryAgent, nm = a ? a.name : String(st.provider || "")
    if (isPrepaid && moneyKnown) return nm + "  -  " + money(primaryWallet.remaining) + " of " + money(primaryWallet.total) + " left"
    if (isPrepaid) return nm + "  -  no wallet data"
    if (a && a.id === provider && a.todayTokens > 0 && /No limit data/i.test(lab)) return a.name + "  -  " + fmt(a.todayTokens) + " tokens today"
    return lab
  }
  function costLine(a) {
    if (!a) return ""
    var parts = [], c = a.cost || {}, r = a.requests || {}
    if (Number(c.total) > 0) parts.push("spent " + money(c.total) + " so far" + (c.estimated ? " est." : ""))
    if (Number(c.today) > 0) parts.push(money(c.today) + " today")
    if (Number(r.today) > 0) parts.push(fmt(r.today) + " requests today"); else if (Number(r.total) > 0) parts.push(fmt(r.total) + " requests")
    return parts.join("  -  ")
  }
  function barColor(p) { return p > 0.9 ? "#ff5c5c" : p > 0.75 ? "#ffb020" : "#4CC2FF" }
  function agentRight(a) {
    if (a.kind === "prepaid") return a.wallet ? money(a.wallet.remaining) + " of " + money(a.wallet.total) + " left" : "no wallet data"
    if (a.level === null || a.level === undefined) return a.todayTokens > 0 ? fmt(a.todayTokens) + " today" : "no usage data"
    return Math.round(a.level * 100) + "% left"
  }

  // ---------------------------------------------------------------- layout
  Flickable {
    anchors.fill: parent
    contentHeight: col.implicitHeight + 8; clip: true; boundsBehavior: Flickable.StopAtBounds
    Column {
      id: col
      width: parent.width; spacing: 10
      Row {
        width: parent.width; spacing: 16
        FuelDial { size: 140; level: fc.level; big: true; animate: fc.root.fx }
        Column {
          spacing: 3; width: parent.width - 156; anchors.verticalCenter: parent.verticalCenter
          Text { text: fc.bigText; color: fc.hasData && fc.isPrepaid && !fc.moneyKnown ? "#88ffffff" : "#ffffff"; font.pixelSize: fc.isPrepaid && fc.moneyKnown ? 30 : (fc.pct < 0 ? 24 : 38); font.weight: Font.Bold }
          Text { text: fc.bigSub; color: "#b3ffffff"; font.pixelSize: 13; width: parent.width; wrapMode: Text.WordWrap }
          Text { text: fc.hasData ? fc.headline() : Tr.t("Reading the gauges..."); width: parent.width; wrapMode: Text.WordWrap; color: "#ffffff"; font.pixelSize: 12 }
          Text { visible: text !== ""; text: fc.hasData ? fc.costLine(fc.primaryAgent) : ""; color: "#a6ffffff"; font.pixelSize: 11; width: parent.width; wrapMode: Text.WordWrap }
          Text { visible: text !== ""; text: fc.hasData && fc.primaryAgent ? fc.fmt(fc.primaryAgent.todayTokens) + " tokens today" + (fc.primaryAgent.todayEstimated ? "  -  estimated" : "") : ""; color: "#99ffffff"; font.pixelSize: 11 }
          Text { visible: text !== ""; text: fc.hasData ? fc.resetsIn(fc.st.resetsAt) : ""; color: "#99ffffff"; font.pixelSize: 11 }
          Text { visible: text !== ""; text: fc.hasData ? String(fc.st.note || "") : ""; color: "#73ffffff"; font.pixelSize: 10; width: parent.width; wrapMode: Text.WordWrap }
        }
      }
      Row {
        spacing: 8
        Pill { label: Tr.t("Refresh"); onClicked: fc.w.fuelRefresh(true) }
        Pill { label: Tr.t("Open Omarchy agents panel"); accent: true; onClicked: { Quickshell.execDetached([fc.root.binDir + "/sd-fuel", "open"]); fc.open = false } }
      }
      Text { text: Tr.t("Main gauge (shown on the dock)"); color: "#99ffffff"; font.pixelSize: 11; font.weight: Font.DemiBold }
      Flow {
        width: parent.width; spacing: 6
        Repeater {
          model: fc.shown
          delegate: Rectangle {
            required property var modelData
            readonly property bool on: modelData.id === fc.provider
            width: pt.implicitWidth + 18; height: 26; radius: 13
            color: on ? "#772F6BFF" : (pm.containsMouse ? "#2a3346" : "#1c1f2b"); border.color: on ? "#4CC2FF" : "#33ffffff"; border.width: 1
            Text { textFormat: Text.PlainText; id: pt; anchors.centerIn: parent; text: modelData.name; color: "#ffffff"; font.pixelSize: 11 }
            MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: fc.setPrimary(modelData.id) }
          }
        }
      }
      Rectangle { width: parent.width; height: 1; color: "#1affffff" }
      Repeater {
        model: fc.shown
        delegate: Column {
          required property var modelData
          width: col.width; spacing: 4
          Row {
            width: parent.width; spacing: 8
            Text { textFormat: Text.PlainText; id: an; text: modelData.name; color: "#ffffff"; font.pixelSize: 13; font.weight: Font.DemiBold; width: 104; elide: Text.ElideRight }
            Text { text: modelData.kind === "prepaid" ? (modelData.wallet ? (modelData.wallet.state === "live" ? Tr.t("prepaid  -  live balance") : Tr.t("prepaid  -  from your budget")) : Tr.t("prepaid")) : (modelData.kind === "quota" ? Tr.t("quota") : (modelData.tier || ""))
              color: "#80ffffff"; font.pixelSize: 11; anchors.verticalCenter: parent.verticalCenter; width: Math.max(0, parent.width - an.width - rt.implicitWidth - 40 - 24); elide: Text.ElideRight }
            Text { id: rt; text: fc.agentRight(modelData); anchors.verticalCenter: parent.verticalCenter
              color: modelData.level !== null && modelData.level !== undefined ? (modelData.level < 0.1 ? "#ff5c5c" : modelData.level < 0.25 ? "#ffb020" : "#ffffff") : "#80ffffff"; font.pixelSize: 12 }
            Text { text: "x"; color: hm.containsMouse ? "#ff5c5c" : "#66ffffff"; font.pixelSize: 13; anchors.verticalCenter: parent.verticalCenter
              MouseArea { id: hm; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: fc.hideGauge(modelData.id) } }
          }
          Text { text: fc.fmt(modelData.todayTokens) + " tokens today  -  " + fc.fmt(modelData.totalTokens) + " all time" + (modelData.todayEstimated || modelData.ledger ? "  -  estimated" : "")
            color: "#b3ffffff"; font.pixelSize: 11 }
          Repeater {
            model: modelData.limits || []
            delegate: Item {
              required property var modelData
              width: col.width; height: 24
              Text { textFormat: Text.PlainText; x: 0; y: 0; text: modelData.label; color: "#ccffffff"; font.pixelSize: 10 }
              Text { anchors.right: parent.right; y: 0; text: Math.round(modelData.percent * 100) + "% used" + (modelData.resetsAt ? "  -  " + fc.resetsIn(modelData.resetsAt) : ""); color: "#99ffffff"; font.pixelSize: 10 }
              Rectangle { x: 0; y: 16; width: parent.width; height: 5; radius: 2.5; color: "#1fffffff"
                Rectangle { width: parent.width * Math.max(0, Math.min(1, modelData.percent)); height: parent.height; radius: 2.5; color: fc.barColor(modelData.percent) } }
            }
          }
          Column {
            spacing: 1; visible: (modelData.models || []).length > 0
            Repeater {
              model: (modelData.models || []).slice(0, 4)
              delegate: Text {
                required property var modelData
                text: modelData.name + "   " + fc.fmt(modelData.today) + " today" + (modelData.total > modelData.today ? "  -  " + fc.fmt(modelData.total) + " all time" : "")
                      + (Number(modelData.cost) > 0 ? "  -  " + fc.money(modelData.cost) + (modelData.priced === false ? "?" : "") : "")
                color: "#bfffffff"; font.pixelSize: 10; font.family: "monospace"
              }
            }
          }
          Item {
            width: parent.width; height: visible ? 30 : 0; visible: (modelData.days || []).length >= 2
            Canvas {
              anchors.fill: parent
              property var pts: modelData.days || []
              onPtsChanged: requestPaint()
              Component.onCompleted: requestPaint()
              onPaint: {
                var c = getContext("2d"); c.reset(); c.clearRect(0, 0, width, height)
                var d = pts || []; if (d.length < 2) return
                var max = 1; for (var i = 0; i < d.length; i++) max = Math.max(max, d[i].tokens)
                var bw = width / d.length, gap = Math.max(1, bw * 0.22)
                c.fillStyle = "rgba(76,194,255,0.85)"
                for (var j = 0; j < d.length; j++) { var h = Math.max(2, (d[j].tokens / max) * (height - 2)); c.fillRect(j * bw + gap / 2, height - h, Math.max(1, bw - gap), h) }
              }
            }
          }
          Text {
            visible: text !== ""; width: parent.width; wrapMode: Text.WordWrap; color: "#80ffffff"; font.pixelSize: 10
            text: {
              var wl = modelData.wallet
              if (modelData.kind === "prepaid") {
                if (!wl) return "no wallet data - no live balance and no budget set"
                return "spent " + fc.money(wl.spent) + " so far  -  tank = " + fc.money(wl.total) + (wl.derived ? " (derived)" : "") + (wl.stale ? "  -  last known" : "")
              }
              if (modelData.balance) return "Balance: " + modelData.balance.currency + " " + Number(modelData.balance.remaining).toFixed(2) + " left"
              return modelData.note || ""
            }
          }
          Rectangle { width: parent.width; height: 1; color: "#12ffffff" }
        }
      }
      Column {
        visible: fc.addable.length > 0
        width: parent.width; spacing: 6
        Text { text: Tr.t("Add a gauge back"); color: "#99ffffff"; font.pixelSize: 11; font.weight: Font.DemiBold }
        Flow {
          width: parent.width; spacing: 6
          Repeater {
            model: fc.addable
            delegate: Rectangle {
              required property var modelData
              width: at.implicitWidth + 18; height: 26; radius: 13
              color: ag.containsMouse ? "#29ffffff" : "#12ffffff"
              Text { textFormat: Text.PlainText; id: at; anchors.centerIn: parent; text: "+ " + modelData.name; color: "#ffffff"; font.pixelSize: 11 }
              MouseArea { id: ag; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: fc.showGauge(modelData.id) }
            }
          }
        }
      }
    }
  }
}
