const test = require("node:test")
const assert = require("node:assert/strict")
const Model = require("../Model.js")

const modes = [
  { width: 2560, height: 1600, refresh: 240, id: "2560x1600@240.00" },
  { width: 2560, height: 1600, refresh: 60, id: "2560x1600@60.00" }
]

test("parses hyprctl availableModes strings", () => {
  const parsed = Model.parseMode("2560x1600@240.00Hz")
  assert.equal(parsed.width, 2560)
  assert.equal(parsed.refresh, 240)
})

test("uniqueRates keeps the current resolution only, sorted", () => {
  const rates = Model.uniqueRates(modes.concat([{ width: 1920, height: 1200, refresh: 120 }]), 2560, 1600)
  assert.deepEqual(rates, [60, 240])
})

test("targetHz uses max on AC and min on battery when unset", () => {
  const rates = [60, 240]
  assert.equal(Model.targetHz({ autoRefresh: true }, false, rates), 240)
  assert.equal(Model.targetHz({ autoRefresh: true }, true, rates), 60)
})

test("targetHz snaps a custom value to the nearest available rate", () => {
  const rates = [60, 240]
  assert.equal(Model.targetHz({ acHz: 200, batteryHz: 75 }, false, rates), 240)
  assert.equal(Model.targetHz({ acHz: 200, batteryHz: 75 }, true, rates), 60)
})

test("luaMonitor preserves scale, position and vrr", () => {
  const lua = Model.luaMonitor({
    name: "eDP-2",
    width: 2560,
    height: 1600,
    x: 0,
    y: 0,
    scale: 1.25,
    vrr: false
  }, 240)
  assert.equal(
    lua,
    'hl.monitor({ output = "eDP-2", mode = "2560x1600@240.00", position = "0x0", scale = 1.25, vrr = 0 })'
  )
})

test("pickMonitor prefers the laptop panel", () => {
  const chosen = Model.pickMonitor([
    { name: "HDMI-A-1", disabled: false },
    { name: "eDP-2", disabled: false }
  ], "")
  assert.equal(chosen.name, "eDP-2")
})

test("normalizeSettings treats missing autoRefresh as on", () => {
  const settings = Model.normalizeSettings({})
  assert.equal(settings.autoRefresh, true)
  assert.equal(settings.keyboardEffect, "static")
  assert.equal(settings.keyboardBrightness, 2)
})

test("mergeEntry keeps sibling keys when writing one field", () => {
  const entry = Model.mergeEntry({ id: "sanbid.legion", autoRefresh: true, acHz: 240 }, { batteryHz: 60 })
  assert.equal(entry.acHz, 240)
  assert.equal(entry.batteryHz, 60)
})

test("profile and charge labels match Vantage names", () => {
  assert.equal(Model.profileLabel("low-power"), "Quiet")
  assert.equal(Model.profileLabel("max-power"), "Max")
  assert.equal(Model.chargeLabel("Long_Life"), "Conservation")
  assert.equal(Model.chargeLabel("Fast"), "Rapid")
})

test("clampTdp stays inside firmware min/max", () => {
  assert.equal(Model.clampTdp(40, 50, 115, 70), 50)
  assert.equal(Model.clampTdp(200, 60, 167, 119), 167)
  assert.equal(Model.clampTdp(80, 50, 115, 70), 80)
})

test("healthLabel grades battery wear", () => {
  assert.equal(Model.healthLabel(92), "Excellent")
  assert.equal(Model.healthLabel(81), "Good")
  assert.equal(Model.healthLabel(72), "Fair")
  assert.equal(Model.healthLabel(60), "Worn")
})

test("gfxOptions drops VFIO", () => {
  const options = Model.gfxOptions(["Integrated", "Hybrid", "Vfio"])
  assert.deepEqual(options.map((row) => row.value), ["Integrated", "Hybrid"])
})

test("formatters stay quiet on missing sensors", () => {
  assert.equal(Model.formatTemp(null), "—")
  assert.equal(Model.formatWatts(-1), "—")
  assert.equal(Model.formatTemp(57.2), "57°")
})
