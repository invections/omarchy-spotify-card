import QtQuick
import qs.Commons

// A thin rounded track, as in the macOS player: the knob of a progress bar
// only shows under the pointer, that of a volume bar always.
Item {
  id: root

  // Drawn at this share of full size, as the card is.
  property real zoom: 1
  function px(n) { return Style.space(n * zoom) }

  property real value: 0
  property real maximum: 1
  property real step: 0.05
  property bool knobAlways: false
  property color fillColor: "#ffffff"
  property color trackColor: "#3d3d3d"

  property bool dragging: false
  property real dragValue: 0
  readonly property real shownValue: dragging ? dragValue : value
  readonly property real progress: maximum > 0 ? Math.max(0, Math.min(1, shownValue / maximum)) : 0
  readonly property bool mirrored: LayoutMirroring.enabled

  signal moved(real value)
  signal released(real value)

  implicitHeight: root.px(16)

  function valueAt(x) {
    var fraction = width > 0 ? Math.max(0, Math.min(1, x / width)) : 0
    return (mirrored ? 1 - fraction : fraction) * maximum
  }

  Rectangle {
    id: track
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.verticalCenter: parent.verticalCenter
    height: root.px(4)
    radius: height / 2
    color: root.trackColor

    Rectangle {
      anchors.left: parent.left
      height: parent.height
      radius: parent.radius
      width: parent.width * root.progress
      color: root.fillColor
    }
  }

  Rectangle {
    width: root.px(11)
    height: width
    radius: width / 2
    color: "#ffffff"
    anchors.verticalCenter: parent.verticalCenter
    x: (root.width - width) * (root.mirrored ? 1 - root.progress : root.progress)
    opacity: root.enabled && (root.knobAlways || mouse.containsMouse || root.dragging) ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
  }

  MouseArea {
    id: mouse
    anchors.fill: parent
    enabled: root.enabled
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onPressed: function(event) {
      root.dragValue = root.valueAt(event.x)
      root.dragging = true
      root.moved(root.dragValue)
    }
    onPositionChanged: function(event) {
      if (!root.dragging) return
      root.dragValue = root.valueAt(event.x)
      root.moved(root.dragValue)
    }
    onReleased: {
      if (!root.dragging) return
      root.released(root.dragValue)
      root.dragging = false
    }
    onCanceled: root.dragging = false
    onWheel: function(event) {
      if (event.angleDelta.y === 0) return
      var next = root.value + (event.angleDelta.y > 0 ? root.step : -root.step)
      next = Math.max(0, Math.min(root.maximum, next))
      root.moved(next)
      root.released(next)
    }
  }
}
