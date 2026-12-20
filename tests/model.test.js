// Run with: node --test tests/
const test = require("node:test")
const assert = require("node:assert")
const fs = require("node:fs")
const path = require("node:path")
const m = require("../SpotifyModel.js")

const spotify = { dbusName: "org.mpris.MediaPlayer2.spotify", trackTitle: "High Hopes" }
const chromium = { dbusName: "org.mpris.MediaPlayer2.chromium.instance1", trackTitle: "Spotify tips", isPlaying: true }

test("finds the Spotify app and nothing else", () => {
  assert.equal(m.findPlayer([chromium, null, spotify]), spotify)
  assert.equal(m.findPlayer([chromium, { dbusName: "org.mpris.MediaPlayer2.spotifyd" }]), null)
  assert.equal(m.findPlayer([]), null)
})

test("knows the Spotify window", () => {
  for (const id of ["spotify", "Spotify", "com.spotify.Client"]) assert.equal(m.isSpotifyWindow(id), true)
  for (const id of ["chromium", "chrome-open.spotify.com__-Default", "", null]) assert.equal(m.isSpotifyWindow(id), false)
})

test("knows where a hidden window waits", () => {
  assert.equal(m.isHiddenWorkspace("special:minimized"), true)
  for (const name of ["1", "special:scratchpad", "special", "", null]) assert.equal(m.isHiddenWorkspace(name), false)
})

test("only puts a window address in a dispatch", () => {
  assert.equal(m.windowAddress("0x55d1c2a0b3f0"), "0x55d1c2a0b3f0")
  assert.equal(m.windowAddress("55d1c2a0b3f0"), "0x55d1c2a0b3f0")
  assert.equal(m.windowAddress(" 0xABC "), "0xABC")
  for (const value of ["", null, "0x", "0x12 }) ", "class:spotify", "0x12\"", "0x" + "f".repeat(17)])
    assert.equal(m.windowAddress(value), "")
})

test("formats times", () => {
  assert.equal(m.formatTime(32.9), "0:32")
  assert.equal(m.formatTime(571), "9:31")
  assert.equal(m.formatTime(3725), "1:02:05")
  assert.equal(m.formatTime(-4), "0:00")
  assert.equal(m.formatTime(NaN), "0:00")
})

test("only loads covers from safe places", () => {
  assert.equal(m.safeArtUrl("https://i.scdn.co/image/ab67"), "https://i.scdn.co/image/ab67")
  for (const bad of ["http://i.scdn.co/a", "https://example.invalid/a", "https://i.scdn.co.example.invalid/a",
    "https://example.invalid/i.scdn.co/a", "file:///etc/hostname", "data:image/svg+xml,<svg/>", "", null])
    assert.equal(m.safeArtUrl(bad), "")
})

// The first bytes of a JPEG: an APP0 segment, then a frame of width by height.
function jpeg(width, height, extra = []) {
  return Uint8Array.from([0xff, 0xd8, 0xff, 0xe0, 0x00, 0x10, ...Array(14).fill(0), ...extra,
    0xff, 0xc0, 0x00, 0x11, 0x08, height >> 8, height & 255, width >> 8, width & 255, 0x03, ...Array(9).fill(0),
    0xff, 0xda, 0x00, 0x0c])
}
function png(width, height) {
  const be = (n) => [n >>> 24, (n >>> 16) & 255, (n >>> 8) & 255, n & 255]
  return Uint8Array.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0, 0, 0, 13, 0x49, 0x48, 0x44, 0x52,
    ...be(width), ...be(height), 8, 6, 0, 0, 0])
}

test("only takes a cover whose length is known and small", () => {
  for (const ok of ["141721", " 1 ", String(m.MAX_COVER_BYTES)]) assert.equal(m.coverLengthOk(ok), true)
  for (const bad of [String(m.MAX_COVER_BYTES + 1), "0", "", null, undefined, "-5", "1e3", "12, 13", "99999999999"])
    assert.equal(m.coverLengthOk(bad), false)
})

test("reads a cover's size without decoding it", () => {
  assert.deepEqual(m.imageInfo(jpeg(640, 480)), { type: "image/jpeg", width: 640, height: 480 })
  // An APP1 segment, such as Exif with its own thumbnail, is skipped over.
  assert.deepEqual(m.imageInfo(jpeg(300, 300, [0xff, 0xe1, 0x00, 0x08, 0xff, 0xc0, 0, 0, 0, 0])),
    { type: "image/jpeg", width: 300, height: 300 })
  assert.deepEqual(m.imageInfo(png(64, 32)), { type: "image/png", width: 64, height: 32 })
  const gif = Uint8Array.from([...Buffer.from("GIF89a"), 1, 0, 1, 0, ...Array(20).fill(0)])
  const svg = Uint8Array.from(Buffer.from("<svg xmlns='http://www.w3.org/2000/svg' width='9999'/>"))
  const noFrame = Uint8Array.from([0xff, 0xd8, 0xff, 0xda, 0x00, 0x0c, ...Array(30).fill(0)])
  for (const bad of [gif, svg, noFrame, jpeg(640, 640).slice(0, 23), new Uint8Array(0), null])
    assert.equal(m.imageInfo(bad), null)
})

test("encodes base64 as node does", () => {
  for (const length of [0, 1, 2, 3, 4, 5, 255, 256]) {
    const bytes = Uint8Array.from({ length }, (_, i) => (i * 37 + 11) & 255)
    assert.equal(m.toBase64(bytes), Buffer.from(bytes).toString("base64"))
  }
})

test("turns only small JPEGs and PNGs into data URLs", () => {
  const cover = jpeg(640, 640)
  assert.equal(m.coverDataUrl(cover), "data:image/jpeg;base64," + Buffer.from(cover).toString("base64"))
  assert.match(m.coverDataUrl(png(2048, 2048)), /^data:image\/png;base64,/)
  for (const bad of [jpeg(2049, 640), jpeg(640, 30000), png(100000, 100000), jpeg(0, 640), png(1, 0), null])
    assert.equal(m.coverDataUrl(bad), "")
  const tooLong = new Uint8Array(m.MAX_COVER_BYTES + 1)
  tooLong.set(jpeg(64, 64))
  assert.equal(m.coverDataUrl(tooLong), "")
})

test("covers reach images only after CoverLoader checked them", () => {
  const bar = fs.readFileSync(path.join(__dirname, "..", "BarWidget.qml"), "utf8")
  const direct = bar.split("\n").filter(line => /root\.artUrl\b/.test(line) && !/^\s*readonly property/.test(line))
  assert.deepEqual(direct.map(line => line.trim()), ['url: root.showsTrack || root.popupOpen ? root.artUrl : ""'])
  assert.match(bar, /url: root\.showsTrack \? cover\.source : ""/)
  assert.match(bar, /artUrl: popup\.visible \? cover\.source : ""/)
  const loader = fs.readFileSync(path.join(__dirname, "..", "CoverLoader.qml"), "utf8")
  assert.match(loader, /SpotifyModel\.safeArtUrl\(url\)/)
  assert.match(loader, /SpotifyModel\.coverLengthOk\(/)
  assert.match(loader, /SpotifyModel\.coverDataUrl\(/)
  // Aborting inside the request's own callback crashes Qt, so it waits there.
  assert.match(loader, /coverLengthOk\([^\n]*\)\) root\.stop\(true\)/)
})

test("takes the bar's color from the cover", () => {
  const cover = (...parts) => parts.flatMap(([n, ...rgb]) => Array(n).fill([...rgb, 255]).flat())
  const rgb = hex => [1, 3, 5].map(i => parseInt(hex.slice(i, i + 2), 16))
  const light = hex => rgb(hex).map(v => v / 255).map(v => v <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4)
    .reduce((sum, v, i) => sum + v * [0.2126, 0.7152, 0.0722][i], 0)
  const contrast = (a, b) => (Math.max(light(a), light(b)) + 0.05) / (Math.min(light(a), light(b)) + 0.05)

  let [r, g, b] = rgb(m.coverColor(cover([500, 20, 20, 20], [76, 230, 110, 30])))
  assert.ok(r > g && g > b, "orange on black is orange")
  ;[r, g, b] = rgb(m.coverColor(cover([576, 10, 20, 90])))
  assert.ok(b > r && b > g, "dark blue stays blue")
  assert.equal(m.coverColor(cover([300, 30, 30, 30], [276, 200, 200, 200])), "#e6e6e6")
  assert.equal(m.coverColor([]), "#e6e6e6")
  ;[r, g, b] = rgb(m.coverColor(cover([560, 60, 60, 60], [16, 60, 90, 150])))
  assert.ok(b > r && b > g, "a small blue spot on a gray cover counts")
  // Whatever the cover, the bar shows on the card and against its own track.
  for (let h = 0; h < 360; h += 10) for (const level of [40, 120, 255]) {
    const ch = n => Math.round(level * (1 - Math.max(0, Math.min(1, Math.min((n + h / 60) % 6, 4 - (n + h / 60) % 6)))))
    const color = m.coverColor(cover([576, ch(5), ch(3), ch(1)]))
    assert.ok(contrast(color, "#121212") >= 4 && contrast(color, "#3d3d3d") >= 2, h + "/" + level + " " + color)
  }
})

test("bounds and flattens track text", () => {
  assert.equal(m.cleanText("a\n\u202eb\u0007 c"), "a b c")
  assert.equal(m.cleanText("x".repeat(5000)).length, 200)
  assert.equal(m.cleanText(undefined), "")
})

// Markup in a track title stays as it is, so every Text must show it as text.
test("every Text is plain text", () => {
  const dir = path.join(__dirname, "..")
  for (const file of fs.readdirSync(dir).filter(name => name.endsWith(".qml"))) {
    const source = fs.readFileSync(path.join(dir, file), "utf8")
    for (const block of source.split(/\bText \{/).slice(1))
      assert.match(block.split("}")[0], /textFormat: Text\.PlainText/, file + ": " + block.slice(0, 80))
  }
  assert.equal(m.cleanText('<img src="https://example.invalid/t">'), '<img src="https://example.invalid/t">')
})
