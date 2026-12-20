import QtQuick
import qs.Commons

// A glyph button without chrome. Filled, it is the round play button.
Item {
  id: root

  // Drawn at this share of full size, as the card is.
  property real zoom: 1
  function px(n) { return Style.space(n * zoom) }

  property string glyph: ""
  property real size: root.px(30)
  property real glyphSize: root.px(20)
  property color glyphColor: "#ffffff"
  property color fill: "transparent"
  // A small dot under the glyph, as Spotify marks shuffle and repeat.
  property bool marked: false

  signal clicked()

  implicitWidth: size
  implicitHeight: size
  opacity: enabled ? 1 : 0.35

  scale: mouse.pressed ? 0.94 : 1
  Behavior on scale {
    NumberAnimation { duration: Style.duration(140); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut }
  }

  Rectangle {
    anchors.fill: parent
    radius: width / 2
    color: root.fill.a > 0 ? (mouse.containsMouse ? Qt.lighter(root.fill, 1.1) : root.fill)
      : (mouse.containsMouse ? "#1fffffff" : "transparent")
  }

  Text {
    textFormat: Text.PlainText
    anchors.centerIn: parent
    text: root.glyph
    color: root.glyphColor
    font.family: Style.font.family
    font.pixelSize: root.glyphSize
  }

  Rectangle {
    visible: root.marked
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.bottom: parent.bottom
    width: root.px(4)
    height: width
    radius: width / 2
    color: root.glyphColor
  }

  MouseArea {
    id: mouse
    anchors.fill: parent
    enabled: root.enabled
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: root.clicked()
  }
}
