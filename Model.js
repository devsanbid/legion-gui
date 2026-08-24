// Pure helpers for the Legion Vantage panel and background service.
// Qt-free so it can be unit tested under node (tests/model.test.js).

var PLUGIN_ID = "sanbid.legion"

var SECTIONS = [
  { id: "overview", title: "Overview", icon: "󰕮", blurb: "Live thermal, power, and battery read-out for this Legion." },
  { id: "performance", title: "Performance", icon: "󰓅", blurb: "Quiet through Max, matching Legion Vantage. Custom unlocks CPU power limits." },
  { id: "display", title: "Display", icon: "󰍹", blurb: "High refresh on AC, a quieter panel on battery." },
  { id: "battery", title: "Battery", icon: "󰂄", blurb: "Conservation holds around 80%. Rapid charge fills faster when you need the brick." },
  { id: "lighting", title: "Lighting", icon: "󰌌", blurb: "Four-zone TrueStrike RGB. Effects, brightness, and per-zone color." },
  { id: "gpu", title: "GPU", icon: "󰢮", blurb: "Hybrid uses the RTX 4070 when a game needs it. Integrated sleeps the dGPU." },
  { id: "system", title: "System", icon: "󰒓", blurb: "Fn lock, always-on USB, camera killswitch. Fans follow Performance, not the old IdeaPad EC switch." }
]

var PROFILE_LABELS = {
  "low-power": "Quiet",
  "balanced": "Balanced",
  "performance": "Performance",
  "max-power": "Max",
  "custom": "Custom"
}

var PROFILE_HINTS = {
  "low-power": "Cool and slow. Best on battery.",
  "balanced": "Daily mix of heat and speed.",
  "performance": "Fans up. Games and compiles.",
  "max-power": "Full TDP. Loud, fast, plugged in.",
  "custom": "Your CPU PL1 / PL2 watts."
}

var CHARGE_LABELS = {
  "Long_Life": "Conservation",
  "Standard": "Standard",
  "Fast": "Rapid"
}

var KEYBOARD_PRESETS = [
  { id: "off", label: "Off", rgb: [0, 0, 0] },
  { id: "white", label: "White", rgb: [255, 255, 255] },
  { id: "red", label: "Red", rgb: [255, 32, 32] },
  { id: "orange", label: "Orange", rgb: [255, 128, 0] },
  { id: "yellow", label: "Yellow", rgb: [255, 210, 0] },
  { id: "green", label: "Green", rgb: [40, 220, 80] },
  { id: "cyan", label: "Cyan", rgb: [0, 210, 255] },
  { id: "blue", label: "Blue", rgb: [40, 90, 255] },
  { id: "purple", label: "Purple", rgb: [170, 50, 255] },
  { id: "pink", label: "Pink", rgb: [255, 70, 160] }
]

var KEYBOARD_EFFECTS = [
  { value: "static", label: "Static" },
  { value: "breath", label: "Breath" },
  { value: "wave", label: "Wave" },
  { value: "hue", label: "Hue" }
]

var ZONE_LABELS = ["Left", "L-Center", "R-Center", "Right"]

function isLaptopOutput(name) {
  var text = String(name || "")
  return /^eDP(-|$)/i.test(text) || /^LVDS(-|$)/i.test(text) || /^DSI(-|$)/i.test(text)
}

function parseMode(raw) {
  var text = String(raw || "").replace(/\s+/g, "").replace(/Hz$/i, "")
  var match = text.match(/^(\d+)x(\d+)@([\d.]+)$/)
  if (!match) return null
  return {
    width: Number(match[1]),
    height: Number(match[2]),
    refresh: Number(match[3]),
    id: match[1] + "x" + match[2] + "@" + match[3]
  }
}

function formatHz(hz) {
  var n = Number(hz)
  if (!isFinite(n) || n <= 0) return "—"
  var nearest = Math.round(n)
  if (Math.abs(n - nearest) < 0.05) return nearest + " Hz"
  return (Math.round(n * 100) / 100) + " Hz"
}

function formatModeHz(hz) {
  var n = Number(hz)
  if (!isFinite(n) || n <= 0) return "60.00"
  return n.toFixed(2)
}

function formatTemp(value) {
  var n = Number(value)
  if (!isFinite(n) || n <= 0) return "—"
  return Math.round(n) + "°"
}

function formatWatts(value) {
  var n = Number(value)
  if (!isFinite(n) || n < 0) return "—"
  if (n >= 10) return Math.round(n) + " W"
  return n.toFixed(1) + " W"
}

function formatRpm(value) {
  var n = Number(value)
  if (!isFinite(n) || n < 0) return "—"
  return Math.round(n) + " RPM"
}

function formatBytes(value) {
  var n = Number(value)
  if (!isFinite(n) || n < 0) return "—"
  var gib = n / (1024 * 1024 * 1024)
  return (gib >= 10 ? gib.toFixed(0) : gib.toFixed(1)) + " GiB"
}

function formatMhz(value) {
  var n = Number(value)
  if (!isFinite(n) || n <= 0) return "—"
  return Math.round(n) + " MHz"
}

function clamp(n, min, max) {
  var value = Number(n)
  if (!isFinite(value)) return min
  if (value < min) return min
  if (value > max) return max
  return value
}

function tempFraction(value, floor, ceil) {
  var n = Number(value)
  if (!isFinite(n) || n <= 0) return 0
  return Math.max(0, Math.min(1, (n - floor) / (ceil - floor)))
}

function uniqueRates(modes, width, height) {
  var rates = []
  var list = modes || []
  for (var i = 0; i < list.length; i++) {
    var mode = list[i]
    if (!mode) continue
    if (width && height && (Number(mode.width) !== Number(width) || Number(mode.height) !== Number(height)))
      continue
    var hz = Math.round(Number(mode.refresh))
    if (!isFinite(hz) || hz <= 0) continue
    if (rates.indexOf(hz) === -1) rates.push(hz)
  }
  rates.sort(function (a, b) { return a - b })
  return rates
}

function maxRate(rates) {
  return rates && rates.length ? rates[rates.length - 1] : 0
}

function minRate(rates) {
  return rates && rates.length ? rates[0] : 0
}

function nearestRate(rates, wanted) {
  var list = rates || []
  if (list.length === 0) return 0
  var target = Number(wanted)
  if (!isFinite(target) || target <= 0) return 0
  var best = list[0]
  var bestDiff = Math.abs(list[0] - target)
  for (var i = 1; i < list.length; i++) {
    var diff = Math.abs(list[i] - target)
    if (diff < bestDiff) {
      best = list[i]
      bestDiff = diff
    }
  }
  return best
}

function ratesClose(a, b) {
  return Math.abs(Number(a) - Number(b)) < 0.51
}

function pickNumber(obj, key, fallback) {
  if (!obj || typeof obj !== "object") return fallback
  var n = Number(obj[key])
  return isFinite(n) ? n : fallback
}

function pickString(obj, key, fallback) {
  if (!obj || typeof obj !== "object") return fallback
  var value = obj[key]
  if (value === undefined || value === null) return fallback
  return String(value)
}

function normalizeSettings(raw) {
  var source = raw && typeof raw === "object" ? raw : {}
  var ac = Math.round(Number(source.acHz))
  var battery = Math.round(Number(source.batteryHz))
  var brightness = Math.round(Number(source.keyboardBrightness))
  var speed = Math.round(Number(source.keyboardSpeed))
  var effect = String(source.keyboardEffect || "static")
  if (["static", "breath", "wave", "hue", "off"].indexOf(effect) === -1) effect = "static"
  return {
    autoRefresh: source.autoRefresh !== false,
    acHz: isFinite(ac) && ac > 0 ? ac : 0,
    batteryHz: isFinite(battery) && battery > 0 ? battery : 0,
    output: String(source.output || ""),
    keyboardColor: String(source.keyboardColor || ""),
    keyboardEffect: effect,
    keyboardBrightness: isFinite(brightness) && brightness > 0 ? clamp(brightness, 1, 2) : 2,
    keyboardSpeed: isFinite(speed) && speed > 0 ? clamp(speed, 1, 4) : 2
  }
}

function targetHz(settings, onBattery, rates) {
  var list = rates || []
  if (list.length === 0) return 0
  var conf = normalizeSettings(settings)
  var wanted = onBattery ? conf.batteryHz : conf.acHz
  if (wanted > 0) return nearestRate(list, wanted)
  return onBattery ? minRate(list) : maxRate(list)
}

function pickMonitor(monitors, preferred) {
  var list = monitors || []
  var want = String(preferred || "")
  if (want) {
    for (var i = 0; i < list.length; i++)
      if (list[i] && list[i].name === want && !list[i].disabled) return list[i]
  }
  for (var j = 0; j < list.length; j++)
    if (list[j] && isLaptopOutput(list[j].name) && !list[j].disabled) return list[j]
  for (var k = 0; k < list.length; k++)
    if (list[k] && !list[k].disabled) return list[k]
  return null
}

function luaQuote(value) {
  return '"' + String(value).replace(/\\/g, "\\\\").replace(/"/g, '\\"') + '"'
}

function luaMonitor(mon, hz) {
  if (!mon || !mon.name) return ""
  var mode = mon.width + "x" + mon.height + "@" + formatModeHz(hz)
  var scale = Number(mon.scale)
  if (!isFinite(scale) || scale <= 0) scale = 1
  var scaleLua = Math.abs(scale - Math.round(scale)) < 1e-6 ? String(Math.round(scale)) : String(scale)
  var x = Math.round(Number(mon.x) || 0)
  var y = Math.round(Number(mon.y) || 0)
  var vrr = mon.vrr ? 1 : 0
  return "hl.monitor({ output = " + luaQuote(mon.name)
    + ", mode = " + luaQuote(mode)
    + ", position = " + luaQuote(x + "x" + y)
    + ", scale = " + scaleLua
    + ", vrr = " + vrr
    + " })"
}

function profileLabel(name) {
  var key = String(name || "")
  return PROFILE_LABELS[key] || key
}

function profileHint(name) {
  var key = String(name || "")
  return PROFILE_HINTS[key] || ""
}

function profileOptions(profiles) {
  var out = []
  var list = profiles || []
  for (var i = 0; i < list.length; i++)
    out.push({ value: String(list[i]), label: profileLabel(list[i]) })
  return out
}

function rateOptions(rates) {
  var out = []
  var list = rates || []
  for (var i = 0; i < list.length; i++)
    out.push({ value: String(list[i]), label: list[i] + " Hz" })
  return out
}

function chargeLabel(name) {
  var key = String(name || "")
  return CHARGE_LABELS[key] || key
}

function chargeOptions(types) {
  var out = []
  var list = types || ["Long_Life", "Standard", "Fast"]
  for (var i = 0; i < list.length; i++)
    out.push({ value: String(list[i]), label: chargeLabel(list[i]) })
  return out
}

function gfxOptions(modes) {
  var out = []
  var list = modes && modes.length ? modes : ["Hybrid", "Integrated"]
  for (var i = 0; i < list.length; i++) {
    if (String(list[i]) === "Vfio") continue
    out.push({ value: String(list[i]), label: String(list[i]) })
  }
  return out
}

function powerMeta(onBattery, autoRefresh) {
  if (!autoRefresh) return "Manual refresh"
  return onBattery ? "On battery" : "Plugged in"
}

function mergeEntry(existing, values, pluginId) {
  var entry = { id: pluginId || PLUGIN_ID }
  var current = existing && typeof existing === "object" ? existing : {}
  for (var key in current) if (key !== "id") entry[key] = current[key]
  var next = values && typeof values === "object" ? values : {}
  for (var field in next) entry[field] = next[field]
  return entry
}

function keyboardPreset(id) {
  var key = String(id || "")
  for (var i = 0; i < KEYBOARD_PRESETS.length; i++)
    if (KEYBOARD_PRESETS[i].id === key) return KEYBOARD_PRESETS[i]
  return null
}

function clampTdp(value, min, max, fallback) {
  var n = Math.round(Number(value))
  if (!isFinite(n) || n <= 0) n = fallback
  if (isFinite(min) && min > 0 && n < min) n = min
  if (isFinite(max) && max > 0 && n > max) n = max
  return n
}

function healthLabel(pct) {
  var n = Number(pct)
  if (!isFinite(n) || n <= 0) return "—"
  if (n >= 90) return "Excellent"
  if (n >= 80) return "Good"
  if (n >= 70) return "Fair"
  return "Worn"
}

if (typeof module !== "undefined") {
  module.exports = {
    PLUGIN_ID: PLUGIN_ID,
    SECTIONS: SECTIONS,
    KEYBOARD_PRESETS: KEYBOARD_PRESETS,
    KEYBOARD_EFFECTS: KEYBOARD_EFFECTS,
    ZONE_LABELS: ZONE_LABELS,
    isLaptopOutput: isLaptopOutput,
    parseMode: parseMode,
    formatHz: formatHz,
    formatModeHz: formatModeHz,
    formatTemp: formatTemp,
    formatWatts: formatWatts,
    formatRpm: formatRpm,
    formatBytes: formatBytes,
    formatMhz: formatMhz,
    clamp: clamp,
    tempFraction: tempFraction,
    uniqueRates: uniqueRates,
    maxRate: maxRate,
    minRate: minRate,
    nearestRate: nearestRate,
    ratesClose: ratesClose,
    pickNumber: pickNumber,
    pickString: pickString,
    normalizeSettings: normalizeSettings,
    targetHz: targetHz,
    pickMonitor: pickMonitor,
    luaMonitor: luaMonitor,
    profileLabel: profileLabel,
    profileHint: profileHint,
    profileOptions: profileOptions,
    rateOptions: rateOptions,
    chargeLabel: chargeLabel,
    chargeOptions: chargeOptions,
    gfxOptions: gfxOptions,
    powerMeta: powerMeta,
    mergeEntry: mergeEntry,
    keyboardPreset: keyboardPreset,
    clampTdp: clampTdp,
    healthLabel: healthLabel
  }
}
