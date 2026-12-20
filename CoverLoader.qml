import QtQuick
import Quickshell.Io
import "SpotifyModel.js" as SpotifyModel

// Fetches a cover itself rather than handing its URL to an Image, so that
// nothing large is downloaded or decoded. The fetch is curl piped through
// `head -c` (SpotifyModel.coverFetchCommand): it counts the bytes as they
// arrive and stops past MAX_COVER_BYTES, whatever the server says or sends,
// so no more than that is ever held. Qt's XMLHttpRequest can't do that: it
// buffers a whole response before it can be checked. What arrives must then
// be a JPEG or PNG of at most MAX_COVER_SIDE pixels a side; only then does
// `source` hold it, as a data: URL that images decode from memory. Anything
// else leaves `source` empty, and the card shows its note glyph instead.
QtObject {
  id: root

  // Only Spotify's own image hosts, as SpotifyModel.safeArtUrl allows.
  property string url: ""
  property string source: ""

  // The fetch whose result counts; an older one still ending is ignored.
  property var current: null

  onUrlChanged: load()
  // A URL given at creation may already have started it.
  Component.onCompleted: if (!current && source === "") load()
  Component.onDestruction: stop()

  function stop() {
    timeout.stop()
    var running = current
    current = null
    if (running) running.cancel()
  }

  function load() {
    stop()
    source = ""
    var wanted = SpotifyModel.safeArtUrl(url)
    if (wanted === "") return
    var fetch = fetcher.createObject(root, { command: SpotifyModel.coverFetchCommand(wanted) })
    if (!fetch) return
    current = fetch
    fetch.running = true
    timeout.restart()
  }

  function finish(fetch, exitCode, printed) {
    if (fetch !== current) return
    current = null
    timeout.stop()
    // curl fails on an HTTP error or a cover over the limit, and the pipe
    // fails with it (pipefail).
    source = exitCode === 0 ? SpotifyModel.coverDataUrl(printed) : ""
  }

  property Component fetcher: Component {
    Process {
      id: fetch
      property bool done: false
      property bool streamed: false
      property int exitCode: -1

      stdout: StdioCollector {
        waitForEnd: true
        onStreamFinished: {
          fetch.streamed = true
          fetch.settle()
        }
      }

      onExited: function(exitCode) {
        fetch.exitCode = exitCode
        fetch.done = true
        fetch.settle()
      }

      // Both the output and the exit are in, in whichever order they came.
      function settle() {
        if (!done || !streamed) return
        root.finish(fetch, exitCode, stdout.text)
        fetch.destroy()
      }

      // Stopped for a newer cover or by the timeout: SIGTERM ends bash, and
      // curl, head and base64 end at their next write into the closed pipe.
      function cancel() {
        if (running) running = false
        else if (!done) destroy()
      }
    }
  }

  property Timer timeout: Timer {
    // curl gives up after 15 s itself; this is for a fetch that never ends.
    interval: 20000
    onTriggered: root.stop()
  }
}
