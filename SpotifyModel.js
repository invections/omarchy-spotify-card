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
    formatTime: formatTime,
    coverColor: coverColor,
    findPlayer: findPlayer,
    isSpotifyWindow: isSpotifyWindow,
    HIDDEN_WORKSPACE: HIDDEN_WORKSPACE,
    isHiddenWorkspace: isHiddenWorkspace,
    windowAddress: windowAddress
  }
}
