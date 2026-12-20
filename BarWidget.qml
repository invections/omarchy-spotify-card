import QtQuick
import Quickshell.Services.Mpris
import Quickshell.Wayland
import Quickshell.Widgets
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "SpotifyModel.js" as SpotifyModel

// Spotify in the bar: its logo while nothing plays, otherwise the cover and
// the track. Left click opens the player card, right click plays or pauses,
// middle click skips to the next track.
BarWidget {
  id: root
  moduleName: "invections.spotify-card"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  property bool popupOpen: false
  function close() { popupOpen = false }

  // ------------------------------------------------------------ the player

  readonly property var player: SpotifyModel.findPlayer(Mpris.players ? Mpris.players.values : [])
  readonly property bool playing: !!player && player.isPlaying

  // Between two tracks the player can have none for a moment, so the last one
  // stays up until it has really been gone for a while.
  property var track: null
  readonly property var liveTrack: player && player.trackTitle ? {
    title: SpotifyModel.cleanText(player.trackTitle),
    artist: SpotifyModel.cleanText(player.trackArtist),
    album: SpotifyModel.cleanText(player.trackAlbum),
    artUrl: SpotifyModel.safeArtUrl(player.trackArtUrl)
  } : null
  onLiveTrackChanged: {
    if (liveTrack) {
      trackGone.stop()
      track = liveTrack
    } else if (track) {
      trackGone.restart()
    }
  }
  Component.onCompleted: if (liveTrack) track = liveTrack
  Timer { id: trackGone; interval: 1500; onTriggered: root.track = null }

  readonly property bool hasTrack: track !== null
  readonly property string title: track ? track.title : ""
  readonly property string artist: track ? track.artist : ""
  readonly property string artUrl: track ? track.artUrl : ""

  function togglePlaying() {
    if (!player) return
    if (player.canTogglePlaying) player.togglePlaying()
    else if (player.isPlaying && player.canPause) player.pause()
    else if (!player.isPlaying && player.canPlay) player.play()
  }

  // Only looked for while the card shows, or when it is asked for.
  function findWindow() {
    return ToplevelManager.toplevels.values.find(function(w) { return SpotifyModel.isSpotifyWindow(w.appId) }) || null
  }
  readonly property bool canLike: popupOpen && hasTrack && findWindow() !== null

  // A player can't be told to like a song, but Spotify has a shortcut for it.
  // Hyprland hands that to Spotify's window, wherever it is, and the focus
  // stays where it was. Like the heart in Spotify, it also takes a like back.
  function like() {
    if (canLike && bar) bar.run("hyprctl dispatch 'hl.dsp.send_shortcut({ mods = \"ALT SHIFT\", key = \"B\", window = \"class:^[Ss]potify$\" })'")
  }

  function openSpotify() {
    close()
    var open = findWindow()
    if (open) open.activate()
    // Not omarchy-launch-spotify: that focuses any window with "spotify" in its
    // title, such as a browser tab.
    else if (bar) bar.run("uwsm-app -- spotify")
  }

  // Players don't announce their position, so it is read while the card shows.
  property real position: 0
  function readPosition() { position = player && player.positionSupported ? player.position : 0 }
  onPopupOpenChanged: if (popupOpen) readPosition()
  // A seek or a new track moves it at once, also while paused.
  Connections {
    target: root.popupOpen ? root.player : null
    function onPositionChanged() { root.readPosition() }
    function onPostTrackChanged() { root.readPosition() }
  }
  Timer {
    interval: 500
    repeat: true
    running: root.popupOpen && root.playing
    onTriggered: root.readPosition()
  }

  // ------------------------------------------------------------ the volume

  property real volumeBeforeMute: 0.5
  function setVolume(value) { if (player) player.volume = Math.max(0, Math.min(1, value)) }
  function toggleMute() {
    if (!player) return
    if (player.volume > 0) {
      volumeBeforeMute = player.volume
      player.volume = 0
    } else {
      player.volume = volumeBeforeMute
    }
  }

  // --------------------------------------------------------------- the bar

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  readonly property bool showsTrack: hasTrack && !vertical

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "󰓇"
    labelVisible: !root.showsTrack
    fixedWidth: root.showsTrack ? label.implicitWidth + Style.space(14) : -1
    tooltipText: root.popupOpen ? ""
      : !root.hasTrack ? strings.t("tooltip.idle")
      : root.artist === "" ? root.title
      : strings.t("tooltip.track").replace(/%[12]/g, function(slot) { return slot === "%1" ? root.title : root.artist })
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.LeftButton) root.popupOpen = !root.popupOpen
      else if (!root.player) root.openSpotify()
      else if (mouseButton === Qt.RightButton) root.togglePlaying()
      else if (mouseButton === Qt.MiddleButton && root.player.canGoNext) root.player.next()
    }
  }

  Row {
    id: label
    visible: root.showsTrack
    anchors.centerIn: parent
    spacing: Style.space(7)
    scale: button.pressScale
    opacity: root.playing ? 1 : 0.6
    Behavior on opacity { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }

    ClippingRectangle {
      anchors.verticalCenter: parent.verticalCenter
      width: Style.space(18)
      height: width
      radius: Style.space(5)
      color: smallArt.status === Image.Ready ? "transparent" : "#1ed760"

      Text {
        textFormat: Text.PlainText
        anchors.centerIn: parent
        visible: smallArt.status !== Image.Ready
        text: "󰝚"
        color: "#000000"
        font.family: Style.font.family
        font.pixelSize: Style.font.body
      }

      SizedImage {
        id: smallArt
        anchors.fill: parent
        crop: true
        cache: false
        url: root.showsTrack ? root.artUrl : ""
      }
    }

    Text {
      textFormat: Text.PlainText
      anchors.verticalCenter: parent.verticalCenter
      width: Math.min(implicitWidth, Style.space(root.setting("maxWidth", 190)))
      text: root.artist === "" ? root.title : root.title + " · " + root.artist
      elide: Text.ElideRight
      color: root.bar ? root.bar.barForeground : Commons.Color.foreground
      font.family: root.bar ? root.bar.fontFamily : Style.font.family
      font.pixelSize: Style.font.body
    }
  }

  // -------------------------------------------------------------- the card

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    padding: Style.space(18)
    borderSpec: Border.flat("#24ffffff", 1)
    contentWidth: popup.fittedContentWidth(Style.space(610))
    contentHeight: popup.fittedContentHeight(card.implicitHeight)

    PlayerCard {
      id: card
      anchors.fill: parent

      // PopupCard takes its background and corners from the theme. This card
      // is black and round in every theme, like the Mac's, so its surface is
      // set here. Should the shell ever build it differently, it keeps the
      // theme's look.
      Component.onCompleted: {
        var surface = parent ? parent.parent : null
        if (!surface || !("radius" in surface) || !("borderSpec" in surface)) return
        surface.color = "#121212"
        surface.radius = Style.space(28)
      }

      texts: strings
      hasTrack: root.hasTrack
      title: root.title
      artist: root.artist
      album: root.track ? root.track.album : ""
      // The card exists on every monitor, so it only loads the cover when open.
      artUrl: popup.visible ? root.artUrl : ""
      playing: root.playing
      position: root.position
      length: root.player && root.player.lengthSupported ? root.player.length : 0
      canSeek: !!root.player && root.player.canSeek && root.player.positionSupported
      canPrevious: !!root.player && root.player.canGoPrevious
      canNext: !!root.player && root.player.canGoNext
      canToggle: !!root.player && (root.player.canTogglePlaying || root.player.canPlay || root.player.canPause)
      canLike: root.canLike
      shuffleSupported: !!root.player && root.player.shuffleSupported
      shuffle: shuffleSupported && root.player.shuffle
      repeatSupported: !!root.player && root.player.loopSupported
      repeat: repeatSupported && root.player.loopState !== MprisLoopState.None
      repeatOne: repeatSupported && root.player.loopState === MprisLoopState.Track
      volumeSupported: !!root.player && root.player.volumeSupported
      volume: volumeSupported ? root.player.volume : 0

      onTogglePlaying: root.togglePlaying()
      onPrevious: if (root.player) root.player.previous()
      onNext: if (root.player) root.player.next()
      onSeek: function(seconds) {
        if (!root.player) return
        root.player.position = seconds
        root.position = seconds
      }
      onLike: root.like()
      onToggleShuffle: if (root.player) root.player.shuffle = !root.player.shuffle
      onCycleRepeat: {
        if (!root.player) return
        root.player.loopState = root.player.loopState === MprisLoopState.None ? MprisLoopState.Playlist
          : root.player.loopState === MprisLoopState.Playlist ? MprisLoopState.Track : MprisLoopState.None
      }
      onSetVolume: function(value) { root.setVolume(value) }
      onToggleMute: root.toggleMute()
      onOpenSpotify: root.openSpotify()
    }
  }
}
