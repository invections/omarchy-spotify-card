import QtQuick
import Quickshell.Widgets
import qs.Commons
import qs.Ui
import "SpotifyModel.js" as SpotifyModel

// What the card shows: cover, track and progress, and the controls. It only
// takes plain values and reports clicks, so it knows nothing about players.
Item {
  id: root

  readonly property color green: "#1ed760"
  readonly property color muted: "#a7a7a7"
  readonly property string textFont: "Adwaita Sans"

  // How big the card is drawn: 1 is full size. Every size goes through px().
  property real zoom: 1
  function px(n) { return Style.space(n * zoom) }

  // The progress bar takes its color from the cover.
  property color coverColor: green
  Behavior on coverColor { ColorAnimation { duration: Style.duration(250); easing.type: Easing.OutCubic } }

  property var texts: null
  property bool hasTrack: false
  property string title: ""
  property string artist: ""
  property string album: ""
  property string artUrl: ""
  property bool playing: false
  property real position: 0
  property real length: 0
  property bool canSeek: false
  property bool canPrevious: false
  property bool canNext: false
  property bool canToggle: false
  property bool canLike: false
  property bool canHide: false
  property bool shuffleSupported: false
  property bool shuffle: false
  property bool repeatSupported: false
  property bool repeat: false
  property bool repeatOne: false
  property bool volumeSupported: false
  property real volume: 0

  signal togglePlaying()
  signal previous()
  signal next()
  signal seek(real seconds)
  signal like()
  signal toggleShuffle()
  signal cycleRepeat()
  signal setVolume(real volume)
  signal toggleMute()
  signal openSpotify()
  signal hideSpotify()

  implicitHeight: root.px(120)

  // A tiny copy of the cover, never seen, to read its colors from.
  Canvas {
    id: sampler
    readonly property string source: root.artUrl
    property string loaded: ""
    width: 24
    height: 24
    opacity: 0
    function load() {
      if (!available || source === "") return
      if (loaded !== "" && loaded !== source) unloadImage(loaded)
      loaded = source
      if (isImageLoaded(source)) requestPaint()
      else loadImage(source)
    }
    onSourceChanged: load()
    onAvailableChanged: load()
    onImageLoaded: {
      if (isImageError(source)) root.coverColor = root.green
      else requestPaint()
    }
    onPaint: {
      if (source === "" || !isImageLoaded(source)) return
      var context = getContext("2d")
      context.clearRect(0, 0, width, height)
      context.drawImage(source, 0, 0, width, height)
      root.coverColor = SpotifyModel.coverColor(context.getImageData(0, 0, width, height).data)
    }
  }

  Item {
    id: cover
    anchors.left: parent.left
    anchors.top: parent.top
    width: root.height
    height: width

    ClippingRectangle {
      anchors.fill: parent
      radius: root.px(18)
      color: "#2a2a2a"

      Text {
        textFormat: Text.PlainText
        anchors.centerIn: parent
        visible: art.status !== Image.Ready
        text: root.hasTrack ? "󰝚" : "󰓇"
        color: root.hasTrack ? root.muted : root.green
        font.family: Style.font.family
        font.pixelSize: root.px(52)
      }

      SizedImage {
        id: art
        anchors.fill: parent
        crop: true
        cache: false
        url: root.artUrl
      }
    }

    // The Spotify badge that hangs over the cover's corner.
    Rectangle {
      visible: root.hasTrack
      anchors.right: parent.right
      anchors.bottom: parent.bottom
      anchors.rightMargin: -root.px(7)
      anchors.bottomMargin: -root.px(4)
      width: root.px(28)
      height: width
      radius: width / 2
      color: "#121212"

      Text {
        textFormat: Text.PlainText
        anchors.centerIn: parent
        text: "󰓇"
        color: root.green
        font.family: Style.font.family
        font.pixelSize: root.px(25)
      }
    }
  }

  Item {
    id: info
    anchors.left: cover.right
    anchors.leftMargin: root.px(22)
    anchors.right: controls.left
    anchors.rightMargin: root.px(22)
    anchors.top: parent.top
    anchors.bottom: parent.bottom

    Column {
      width: parent.width
      spacing: root.px(4)

      Row {
        width: parent.width
        spacing: root.px(4)

        Text {
          textFormat: Text.PlainText
          anchors.verticalCenter: parent.verticalCenter
          width: Math.min(implicitWidth, parent.width - (heart.visible ? heart.width + parent.spacing : 0))
          text: root.hasTrack ? root.title : (root.texts ? root.texts.t("nothingPlaying") : "")
          color: "#ffffff"
          elide: Text.ElideRight
          horizontalAlignment: Text.AlignLeft
          font.family: root.textFont
          font.pixelSize: root.px(18)
          font.weight: Font.Bold
        }

        // Spotify doesn't tell whether a song is liked, so the heart only
        // fills for a moment, to show that the click was passed on.
        RoundButton {
          id: heart
          zoom: root.zoom
          visible: root.hasTrack
          anchors.verticalCenter: parent.verticalCenter
          size: root.px(24)
          glyph: likeSent.running ? "󰋑" : "󰋕"
          glyphSize: root.px(17)
          glyphColor: likeSent.running ? root.green : root.muted
          enabled: root.canLike
          onClicked: {
            root.like()
            likeSent.restart()
          }
          Timer { id: likeSent; interval: 1200 }
        }
      }

      Text {
        textFormat: Text.PlainText
        width: parent.width
        visible: text !== ""
        text: root.hasTrack ? root.artist : (root.texts ? root.texts.t("nothingPlayingHint") : "")
        color: root.muted
        elide: Text.ElideRight
        wrapMode: root.hasTrack ? Text.NoWrap : Text.WordWrap
        maximumLineCount: root.hasTrack ? 1 : 3
        horizontalAlignment: Text.AlignLeft
        font.family: root.textFont
        font.pixelSize: root.px(13)
        font.weight: Font.Medium
      }

      Text {
        textFormat: Text.PlainText
        width: parent.width
        visible: root.hasTrack && text !== ""
        text: root.album
        color: root.green
        elide: Text.ElideRight
        horizontalAlignment: Text.AlignLeft
        font.family: root.textFont
        font.pixelSize: root.px(13)
        font.weight: Font.DemiBold
      }
    }

    Item {
      visible: root.hasTrack && root.length > 0
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.bottom: parent.bottom
      height: root.px(20)

      Text {
        id: elapsed
        textFormat: Text.PlainText
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        text: SpotifyModel.formatTime(progress.shownValue)
        color: root.muted
        font.family: root.textFont
        font.pixelSize: root.px(12)
        font.features: { "tnum": 1 }
      }

      ThinSlider {
        id: progress
        zoom: root.zoom
        anchors.left: elapsed.right
        anchors.right: remaining.left
        anchors.leftMargin: root.px(10)
        anchors.rightMargin: root.px(10)
        anchors.verticalCenter: parent.verticalCenter
        enabled: root.canSeek
        fillColor: root.coverColor
        maximum: root.length
        step: 5
        value: root.position
        onReleased: function(value) { root.seek(value) }
      }

      Text {
        id: remaining
        textFormat: Text.PlainText
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        text: "-" + SpotifyModel.formatTime(root.length - progress.shownValue)
        color: root.muted
        font.family: root.textFont
        font.pixelSize: root.px(12)
        font.features: { "tnum": 1 }
      }
    }
  }

  Item {
    id: controls
    anchors.right: parent.right
    anchors.top: parent.top
    anchors.bottom: parent.bottom
    width: root.px(190)

    Rectangle {
      id: pill
      anchors.right: parent.right
      anchors.top: parent.top
      width: pillText.implicitWidth + root.px(22)
      height: root.px(24)
      radius: height / 2
      color: pillMouse.containsMouse ? "#331ed760" : "transparent"
      border.width: 1
      border.color: root.green

      Text {
        id: pillText
        textFormat: Text.PlainText
        anchors.centerIn: parent
        text: root.texts ? root.texts.t("openSpotify") : ""
        color: "#ffffff"
        font.family: root.textFont
        font.pixelSize: root.px(12)
        font.weight: Font.DemiBold
      }

      MouseArea {
        id: pillMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.openSpotify()
      }
    }

    // Like the minus on a window: Spotify's window goes, the music plays on.
    // Only there while its window is open.
    RoundButton {
      zoom: root.zoom
      anchors.right: pill.left
      anchors.rightMargin: root.px(4)
      anchors.verticalCenter: pill.verticalCenter
      size: root.px(24)
      glyph: "\u{F0374}"
      glyphSize: root.px(15)
      glyphColor: root.muted
      visible: opacity > 0
      opacity: root.canHide ? 1 : 0
      Behavior on opacity { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
      onClicked: root.hideSpotify()
    }

    Row {
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.verticalCenter: parent.verticalCenter
      anchors.verticalCenterOffset: root.px(2)
      spacing: root.px(6)
      // Media controls keep their order in every language.
      LayoutMirroring.enabled: false
      LayoutMirroring.childrenInherit: true

      RoundButton {
        zoom: root.zoom
        enabled: root.shuffleSupported
        anchors.verticalCenter: parent.verticalCenter
        glyph: "󰒝"
        glyphSize: root.px(17)
        glyphColor: root.shuffle ? root.green : root.muted
        marked: root.shuffle
        onClicked: root.toggleShuffle()
      }
      RoundButton {
        zoom: root.zoom
        anchors.verticalCenter: parent.verticalCenter
        glyph: "󰒮"
        glyphSize: root.px(23)
        enabled: root.canPrevious
        onClicked: root.previous()
      }
      RoundButton {
        zoom: root.zoom
        anchors.verticalCenter: parent.verticalCenter
        size: root.px(42)
        glyph: root.playing ? "󰏤" : "󰐊"
        glyphSize: root.px(24)
        glyphColor: "#000000"
        fill: root.green
        enabled: root.canToggle
        onClicked: root.togglePlaying()
      }
      RoundButton {
        zoom: root.zoom
        anchors.verticalCenter: parent.verticalCenter
        glyph: "󰒭"
        glyphSize: root.px(23)
        enabled: root.canNext
        onClicked: root.next()
      }
      RoundButton {
        zoom: root.zoom
        enabled: root.repeatSupported
        anchors.verticalCenter: parent.verticalCenter
        glyph: root.repeatOne ? "󰑘" : "󰑖"
        glyphSize: root.px(17)
        glyphColor: root.repeat ? root.green : root.muted
        marked: root.repeat
        onClicked: root.cycleRepeat()
      }
    }

    Item {
      visible: root.volumeSupported
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.bottom: parent.bottom
      height: root.px(20)

      RoundButton {
        id: speaker
        zoom: root.zoom
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        size: root.px(24)
        glyph: root.volume <= 0 ? "󰖁" : root.volume < 0.5 ? "󰖀" : "󰕾"
        glyphSize: root.px(16)
        glyphColor: root.muted
        onClicked: root.toggleMute()
      }

      ThinSlider {
        zoom: root.zoom
        anchors.left: speaker.right
        anchors.right: parent.right
        anchors.leftMargin: root.px(6)
        anchors.verticalCenter: parent.verticalCenter
        knobAlways: true
        value: Math.min(1, root.volume)
        onMoved: function(value) { root.setVolume(value) }
      }
    }
  }
}
