// Pure helpers for the Spotify widget, kept apart from the QML so that
// tests/model.test.js can run them with node.

var MAX_TEXT = 200

// Track text comes from whatever is playing, so it is untrusted: one line, no
// control or direction-override characters, and a bounded length.
function cleanText(value) {
  var text = String(value === undefined || value === null ? "" : value)
    .slice(0, MAX_TEXT * 4)
    .replace(/[\u0000-\u001f\u007f-\u009f\u2028\u2029\u202a-\u202e\u2066-\u2069]+/g, " ")
    .replace(/\s+/g, " ")
    .trim()
  return text.length > MAX_TEXT ? text.slice(0, MAX_TEXT - 1) + "…" : text
}

// Cover art is only loaded from Spotify's own image hosts.
function safeArtUrl(value) {
  var url = String(value || "")
  return url.length <= 2048 && /^https:\/\/([a-z0-9-]+\.)*(scdn\.co|spotifycdn\.com)\/[^\s]*$/i.test(url) ? url : ""
}

// The widget fetches covers itself, so their size is capped while they arrive
// and checked before anything decodes them. Spotify's are JPEGs of 640
// pixels, about 150 kB.
var MAX_COVER_BYTES = 2 * 1024 * 1024
var MAX_COVER_SIDE = 2048

// The command that fetches a cover, as argv for a Process. The bytes are
// counted as they arrive, whatever the server says or sends: curl refuses a
// Content-Length over MAX_COVER_BYTES and stops a body once it runs past
// that, and head passes on at most MAX_COVER_BYTES + 1 bytes and then closes
// the pipe, which ends curl at its next write. Nothing past the limit is
// kept, only curl's and the pipe's own small, fixed buffers fill. The URL is
// an argument, never part of the script. -q skips any ~/.curlrc, --globoff
// keeps [ ] and { } in the URL literal, and without --compressed nothing is
// unpacked. It prints the bytes as base64, for coverDataUrl().
function coverFetchCommand(url) {
  return ["bash", "-c",
    "set -o pipefail; curl -q --fail --silent --globoff --proto =https --proto-redir =https --max-redirs 3"
      + " --connect-timeout 5 --max-time 15 --max-filesize \"$2\" --url \"$1\""
      + " | head -c \"$3\" | base64 -w 0",
    "spotify-card-cover", String(url), String(MAX_COVER_BYTES), String(MAX_COVER_BYTES + 1)]
}

function readUint32(bytes, at) {
  return bytes[at] * 16777216 + bytes[at + 1] * 65536 + bytes[at + 2] * 256 + bytes[at + 3]
}

// The type and size a JPEG or PNG gives in its header, read without decoding
// it; null for anything else.
function imageInfo(bytes) {
  if (!bytes || bytes.length < 24) return null
  var png = [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]
  if (png.every(function(byte, i) { return bytes[i] === byte })) {
    if (String.fromCharCode(bytes[12], bytes[13], bytes[14], bytes[15]) !== "IHDR") return null
    return { type: "image/png", width: readUint32(bytes, 16), height: readUint32(bytes, 20) }
  }
  if (bytes[0] !== 0xff || bytes[1] !== 0xd8) return null
  // A JPEG's segments, up to the frame header that holds its height and width.
  var i = 2
  while (i + 3 < bytes.length) {
    if (bytes[i] !== 0xff) return null
    var marker = bytes[i + 1]
    if (marker === 0xff) { i += 1; continue }
    if (marker === 0x01 || (marker >= 0xd0 && marker <= 0xd7)) { i += 2; continue }
    // The end, or image data, before any frame header.
    if (marker === 0xd9 || marker === 0xda) return null
    var length = bytes[i + 2] * 256 + bytes[i + 3]
    if (length < 2) return null
    if (marker >= 0xc0 && marker <= 0xcf && marker !== 0xc4 && marker !== 0xc8 && marker !== 0xcc) {
      if (i + 8 >= bytes.length) return null
      return { type: "image/jpeg", height: bytes[i + 5] * 256 + bytes[i + 6], width: bytes[i + 7] * 256 + bytes[i + 8] }
    }
    i += 2 + length
  }
  return null
}

var BASE64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
// The longest base64 a cover of MAX_COVER_BYTES + 1 bytes prints.
var MAX_COVER_BASE64 = Math.ceil((MAX_COVER_BYTES + 1) / 3) * 4

// Base64 as bytes; null for anything that isn't strict base64.
function fromBase64(text) {
  if (text.length % 4 !== 0 || !/^[A-Za-z0-9+/]*={0,2}$/.test(text)) return null
  var pad = text.charAt(text.length - 1) !== "=" ? 0 : text.charAt(text.length - 2) === "=" ? 2 : 1
  var bytes = new Uint8Array(text.length / 4 * 3 - pad)
  var at = 0
  for (var i = 0; i < text.length; i += 4) {
    var n = BASE64.indexOf(text.charAt(i)) * 262144 + BASE64.indexOf(text.charAt(i + 1)) * 4096
      + Math.max(0, BASE64.indexOf(text.charAt(i + 2))) * 64 + Math.max(0, BASE64.indexOf(text.charAt(i + 3)))
    bytes[at++] = n >> 16 & 255
    if (at < bytes.length) bytes[at++] = n >> 8 & 255
    if (at < bytes.length) bytes[at++] = n & 255
  }
  return bytes
}

// What coverFetchCommand() printed, as a data: URL to decode from memory, or
// "" when it is too long, not a JPEG or PNG, or more than MAX_COVER_SIDE
// pixels a side. The bytes are checked before anything decodes them.
function coverDataUrl(printed) {
  var text = String(printed === undefined || printed === null ? "" : printed).trim()
  if (text.length === 0 || text.length > MAX_COVER_BASE64) return ""
  var bytes = fromBase64(text)
  if (!bytes || bytes.length === 0 || bytes.length > MAX_COVER_BYTES) return ""
  var info = imageInfo(bytes)
  if (!info || info.width < 1 || info.height < 1 || info.width > MAX_COVER_SIDE || info.height > MAX_COVER_SIDE) return ""
  return "data:" + info.type + ";base64," + text
}

function formatTime(seconds) {
  var total = Number(seconds)
  if (!isFinite(total) || total < 0) total = 0
  total = Math.min(Math.floor(total), 359999)
  var hours = Math.floor(total / 3600)
  var minutes = Math.floor(total / 60) % 60
  var rest = total % 60
  return (hours > 0 ? hours + ":" + (minutes < 10 ? "0" : "") : "") + minutes + ":" + (rest < 10 ? "0" : "") + rest
}

// The Spotify app among all players; a browser or a video player is not it.
function findPlayer(players) {
  return players.find(function(player) {
    return !!player && /^org\.mpris\.MediaPlayer2\.spotify(\.|$)/i.test(String(player.dbusName || ""))
  }) || null
}

function isSpotifyWindow(appId) {
  return /^(com\.)?spotify(\.client)?$/i.test(String(appId || ""))
}

// Where Omarchy's own minimize (Super+M) keeps windows. The dock shows them
// there and brings them back.
var HIDDEN_WORKSPACE = "special:minimized"

function isHiddenWorkspace(name) {
  return String(name || "") === HIDDEN_WORKSPACE
}

// A Hyprland window address as dispatchers take it, or "" if it isn't one, so
// nothing else ends up in a dispatch.
function windowAddress(value) {
  var address = String(value || "").trim()
  if (address !== "" && !/^0x/i.test(address)) address = "0x" + address
  return /^0x[0-9a-f]{1,16}$/i.test(address) ? address : ""
}

function toHsl(r, g, b) {
  r /= 255; g /= 255; b /= 255
  var max = Math.max(r, g, b), min = Math.min(r, g, b), range = max - min
  var l = (max + min) / 2
  if (range === 0) return { h: 0, s: 0, l: l }
  var h = max === r ? (g - b) / range : max === g ? (b - r) / range + 2 : (r - g) / range + 4
  return { h: (h * 60 + 360) % 360, s: range / (1 - Math.abs(2 * l - 1)), l: l }
}

function toHex(h, s, l) {
  function channel(n) {
    var k = (n + h / 30) % 12
    var value = l - s * Math.min(l, 1 - l) * Math.max(-1, Math.min(k - 3, 9 - k, 1))
    return ("0" + Math.round(value * 255).toString(16)).slice(-2)
  }
  return "#" + channel(0) + channel(8) + channel(4)
}

// The color that stands out most on a cover, from its RGBA pixels: the hue with
// the most vivid area, made light and strong enough to show on the dark card.
// A cover without color, such as a black and white photo, gives a light gray.
function coverColor(pixels) {
  var hues = []
  for (var n = 0; n < 12; n++) hues.push({ weight: 0, r: 0, g: 0, b: 0 })
  var count = 0
  for (var i = 0; i + 3 < pixels.length; i += 4) {
    if (pixels[i + 3] < 128) continue
    count++
    var r = pixels[i], g = pixels[i + 1], b = pixels[i + 2]
    var chroma = (Math.max(r, g, b) - Math.min(r, g, b)) / 255
    if (chroma < 0.12) continue
    var hue = hues[Math.round(toHsl(r, g, b).h / 30) % 12]
    var weight = chroma * chroma
    hue.weight += weight
    hue.r += r * weight
    hue.g += g * weight
    hue.b += b * weight
  }
  var best = hues.reduce(function(a, b) { return b.weight > a.weight ? b : a })
  if (count === 0 || best.weight / count < 0.0015) return "#e6e6e6"
  var hsl = toHsl(best.r / best.weight, best.g / best.weight, best.b / best.weight)
  // Blue and violet look darker than other hues, so they are made lighter.
  var floor = hsl.h > 215 && hsl.h < 300 ? 0.68 : 0.55
  return toHex(hsl.h, Math.max(0.5, Math.min(0.95, hsl.s)), Math.max(floor, Math.min(0.75, hsl.l)))
}

if (typeof module !== "undefined") {
  module.exports = {
    cleanText: cleanText,
    safeArtUrl: safeArtUrl,
    MAX_COVER_BYTES: MAX_COVER_BYTES,
    MAX_COVER_SIDE: MAX_COVER_SIDE,
    coverFetchCommand: coverFetchCommand,
    imageInfo: imageInfo,
    fromBase64: fromBase64,
    coverDataUrl: coverDataUrl,
    formatTime: formatTime,
    coverColor: coverColor,
    findPlayer: findPlayer,
    isSpotifyWindow: isSpotifyWindow,
    HIDDEN_WORKSPACE: HIDDEN_WORKSPACE,
    isHiddenWorkspace: isHiddenWorkspace,
    windowAddress: windowAddress
  }
}
