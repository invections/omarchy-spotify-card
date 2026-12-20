import QtQuick
import "SpotifyModel.js" as SpotifyModel

// Fetches a cover itself rather than handing its URL to an Image, so that
// nothing large is downloaded or decoded: the server must say the cover is at
// most MAX_COVER_BYTES, and it must be a JPEG or PNG of at most
// MAX_COVER_SIDE pixels a side. Only then does `source` hold it, as a data:
// URL that images decode from memory. Anything else leaves `source` empty, and
// the card shows its note glyph instead.
QtObject {
  id: root

  // Only Spotify's own image hosts, as SpotifyModel.safeArtUrl allows.
  property string url: ""
  property string source: ""

  property var request: null

  onUrlChanged: load()
  // A URL given at creation may already have started it.
  Component.onCompleted: if (!request && source === "") load()
  Component.onDestruction: stop()

  // Lets go of the request and aborts it. From inside the request's own
  // callback the abort waits a moment: there Qt frees the reply while it is
  // still reading it, and the shell crashes (seen with Qt 6.12).
  function stop(fromCallback) {
    timeout.stop()
    var running = request
    request = null
    if (!running) return
    if (fromCallback) Qt.callLater(function() { running.abort() })
    else running.abort()
  }

  function load() {
    stop()
    source = ""
    var wanted = SpotifyModel.safeArtUrl(url)
    if (wanted === "") return

    var xhr = new XMLHttpRequest()
    request = xhr
    xhr.onreadystatechange = function() {
      if (root.request !== xhr) return
      if (xhr.readyState === XMLHttpRequest.HEADERS_RECEIVED) {
        if (!SpotifyModel.coverLengthOk(xhr.getResponseHeader("Content-Length"))) root.stop(true)
      } else if (xhr.readyState === XMLHttpRequest.DONE) {
        root.request = null
        timeout.stop()
        if (xhr.status !== 200 || !xhr.response) return
        root.source = SpotifyModel.coverDataUrl(new Uint8Array(xhr.response))
      }
    }
    xhr.open("GET", wanted)
    xhr.responseType = "arraybuffer"
    xhr.send()
    timeout.restart()
  }

  property Timer timeout: Timer {
    interval: 15000
    onTriggered: root.stop()
  }
}
