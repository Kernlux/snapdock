// Sound, network, bluetooth, battery as small icons. Click the speaker to mute, scroll on it to change the volume.
import QtQuick

Row {
  id: st
  required property var bm
  property color tone: "#ffffff"
  property color acc: "#8ba7ff"
  property int px: 20
  property color shade: "transparent"
  spacing: 14

  Glyph { anchors.verticalCenter: parent.verticalCenter; px: st.px; visible: st.bm.hasAudio
    name: st.bm.muted || st.bm.volume < 0.005 ? "volmute" : "vol"; tint: st.bm.muted ? Qt.rgba(st.tone.r, st.tone.g, st.tone.b, 0.5) : st.tone
    MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: st.bm.toggleMute()
      onWheel: function(w) { st.bm.bumpVolume(w.angleDelta.y > 0 ? 0.05 : -0.05) } }
  }
  Glyph { anchors.verticalCenter: parent.verticalCenter; px: st.px
    name: st.bm.netKind === "eth" ? "eth" : st.bm.netKind === "wifi" ? "wifi" : "wifioff"
    tint: st.bm.netKind === "none" ? Qt.rgba(st.tone.r, st.tone.g, st.tone.b, 0.5) : st.tone }
  Glyph { anchors.verticalCenter: parent.verticalCenter; px: st.px; visible: st.bm.btAdapter !== null && st.bm.btAdapter !== undefined
    name: "bt"; tint: st.bm.btOn ? (st.bm.btConnected > 0 ? st.acc : st.tone) : Qt.rgba(st.tone.r, st.tone.g, st.tone.b, 0.4) }
  Row {
    visible: st.bm.hasBattery; spacing: 5; anchors.verticalCenter: parent.verticalCenter
    Item { width: st.px + 2; height: st.px; anchors.verticalCenter: parent.verticalCenter
      Glyph { anchors.centerIn: parent; px: st.px + 2; name: "bat"; tint: st.tone }
      Rectangle { x: 3.5 * (st.px + 2) / 24; y: 9.6 * (st.px + 2) / 24; height: 4.8 * (st.px + 2) / 24; radius: 1
        width: Math.max(1, 9.6 * (st.px + 2) / 24 * st.bm.batPercent / 100)
        color: st.bm.charging ? "#5ee6a0" : (st.bm.batPercent <= 15 ? "#ff6b6b" : st.tone) }
    }
    Text { textFormat: Text.PlainText; anchors.verticalCenter: parent.verticalCenter; text: st.bm.batPercent + "%"; color: st.tone; style: Text.Raised; styleColor: st.shade; font.pixelSize: st.px - 5; font.weight: Font.DemiBold }
  }
}
