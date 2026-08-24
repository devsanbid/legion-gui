import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import "Model.js" as Model

// Always-on Legion Vantage backend. The window reads this singleton.
Item {
  id: root

  property var shell: null
  property var manifest: null
  property string omarchyPath: Quickshell.env("OMARCHY_PATH")
  property bool panelOpen: false

  readonly property string pluginId: (manifest && manifest.id) || Model.PLUGIN_ID
  readonly property string home: Quickshell.env("HOME")
  readonly property string pluginDir: (manifest && manifest.__sourceDir)
    || (home + "/.config/omarchy/plugins/" + pluginId)
  readonly property string helperPath: pluginDir + "/bin/legion-ctl"
  readonly property string destDesktop: home + "/.local/share/applications/sanbid-legion.desktop"
  readonly property string marker: "^X-Sanbid-Legion-Managed=true$"

  readonly property var pluginEntry: {
    var cfg = shell && shell.shellConfig
    var list = cfg && cfg.plugins
    if (!list) return ({})
    for (var i = 0; i < list.length; i++)
      if (list[i] && list[i].id === pluginId) return list[i]
    return ({})
  }
  readonly property var settings: Model.normalizeSettings(pluginEntry)

  property var snapshot: ({})
  property string lastError: ""
  property bool applying: false
  property bool desktopInstalled: false
  property int appliedHz: 0

  readonly property bool onBattery: UPower.onBattery === true
  readonly property var monitor: snapshot && snapshot.monitor ? snapshot.monitor : null
  readonly property var rates: monitor
    ? Model.uniqueRates(monitor.available || [], monitor.width, monitor.height)
    : []
  readonly property int currentHz: monitor ? Math.round(Number(monitor.refresh) || 0) : 0
  readonly property int desiredHz: Model.targetHz(settings, onBattery, rates)
  readonly property string product: String((snapshot && snapshot.product) || "Legion")
  readonly property string bios: String((snapshot && snapshot.bios) || "")
  readonly property bool conservation: snapshot && snapshot.conservation === true
  readonly property bool fnLock: snapshot && snapshot.fnLock === true
  readonly property bool usbCharging: snapshot && snapshot.usbCharging === true
  readonly property bool camera: snapshot && snapshot.camera === true
  readonly property int fanMode: snapshot && snapshot.fanMode !== undefined && snapshot.fanMode !== null
    ? Number(snapshot.fanMode) : 0
  readonly property string profile: String((snapshot && snapshot.profile) || "")
  readonly property var profiles: (snapshot && snapshot.profiles) || []
  readonly property var keyboard: (snapshot && snapshot.keyboard) || ({ present: false })
  readonly property var tdp: (snapshot && snapshot.tdp) || ({})
  readonly property var battery: (snapshot && snapshot.battery) || ({})
  readonly property var gfx: (snapshot && snapshot.gfx) || ({})
  readonly property var telemetry: (snapshot && snapshot.telemetry) || ({})
  readonly property int capacity: {
    var value = battery && battery.capacity !== undefined ? battery.capacity : (snapshot ? snapshot.capacity : null)
    if (value === undefined || value === null) {
      var device = UPower.displayDevice
      return device && device.isPresent ? Math.round(device.percentage) : -1
    }
    return Number(value)
  }

  function persist(values) {
    var entry = Model.mergeEntry(pluginEntry, values, pluginId)
    if (shell && typeof shell.updateEntryInline === "function")
      shell.updateEntryInline(pluginId, entry)
  }

  function queue(args) {
    helper.enqueue(args)
  }

  function refresh() {
    queue(["status", settings.output])
  }

  function applyDesired() {
    if (!settings.autoRefresh) return
    if (desiredHz <= 0) return
    if (Model.ratesClose(currentHz, desiredHz) && appliedHz === desiredHz) return
    applyHz(desiredHz)
  }

  function applyHz(hz) {
    var rate = Math.round(Number(hz))
    if (!isFinite(rate) || rate <= 0) return
    applying = true
    lastError = ""
    queue(["set-rate", String(rate), settings.output])
  }

  function setAutoRefresh(enabled) {
    persist({ autoRefresh: enabled === true })
    if (enabled) applyTimer.restart()
  }

  function setAcHz(hz) {
    persist({ acHz: Math.round(Number(hz)) })
    if (settings.autoRefresh && !onBattery) applyTimer.restart()
  }

  function setBatteryHz(hz) {
    persist({ batteryHz: Math.round(Number(hz)) })
    if (settings.autoRefresh && onBattery) applyTimer.restart()
  }

  function setConservation(enabled) {
    queue(["set-conservation", enabled ? "1" : "0"])
  }

  function setFnLock(enabled) {
    queue(["set-fn-lock", enabled ? "1" : "0"])
  }

  function setUsbCharging(enabled) {
    queue(["set-usb-charging", enabled ? "1" : "0"])
  }

  function setCamera(enabled) {
    queue(["set-camera", enabled ? "1" : "0"])
  }

  function setFanMode(value) {
    queue(["set-fan-mode", String(value)])
  }

  function setProfile(name) {
    queue(["set-profile", String(name)])
  }

  function setTdp(pl1, pl2) {
    var limits = tdp || {}
    var left = Model.clampTdp(pl1, limits.pl1Min, limits.pl1Max, 70)
    var right = Model.clampTdp(pl2, limits.pl2Min, limits.pl2Max, 119)
    queue(["set-tdp", String(left), String(right)])
  }

  function setChargeType(name) {
    queue(["set-charge-type", String(name)])
  }

  function setGfx(mode) {
    queue(["set-gfx", String(mode)])
  }

  function applyLighting(effect, rgb) {
    if (effect === "off") {
      queue(["set-keyboard", "off"])
      return
    }
    if (effect === "hue") {
      queue(["set-keyboard", "hue", String(settings.keyboardBrightness), String(settings.keyboardSpeed)])
      return
    }
    var color = rgb || [255, 255, 255]
    queue(["set-keyboard", String(effect), String(color[0]), String(color[1]), String(color[2]), String(settings.keyboardBrightness), String(settings.keyboardSpeed)])
  }

  function setKeyboardPreset(presetId) {
    var preset = Model.keyboardPreset(presetId)
    persist({ keyboardColor: String(presetId || "") })
    if (!preset) return
    if (preset.id === "off") {
      persist({ keyboardEffect: "off" })
      applyLighting("off")
      return
    }
    var effect = settings.keyboardEffect === "off" ? "static" : settings.keyboardEffect
    persist({ keyboardEffect: effect })
    applyLighting(effect, preset.rgb)
  }

  function setKeyboardEffect(effect) {
    persist({ keyboardEffect: String(effect) })
    var preset = Model.keyboardPreset(settings.keyboardColor || "white")
    if (!preset || preset.id === "off") preset = Model.keyboardPreset("white")
    applyLighting(String(effect), preset.rgb)
  }

  function setKeyboardBrightness(value) {
    persist({ keyboardBrightness: Number(value) })
    setKeyboardPreset(settings.keyboardColor || "white")
  }

  function setKeyboardSpeed(value) {
    persist({ keyboardSpeed: Number(value) })
    setKeyboardPreset(settings.keyboardColor || "white")
  }

  function adopt(raw) {
    var text = String(raw || "").trim()
    if (!text) return
    try {
      var data = JSON.parse(text)
    } catch (e) {
      lastError = "bad helper output"
      return
    }
    if (data.ok === false) {
      lastError = String(data.error || "helper failed")
      applying = false
      return
    }
    snapshot = data
    lastError = ""
    if (data.appliedHz) appliedHz = Math.round(Number(data.appliedHz))
  }

  function installDesktop() {
    if (desktopInstalled) return
    desktopInstalled = true
    Quickshell.execDetached(["sh", "-c",
      '[ -f "$1" ] || exit 0\n'
      + 'if [ -e "$2" ] && ! grep -q "$3" "$2"; then exit 0; fi\n'
      + 'mkdir -p "${2%/*}" || exit 0\n'
      + 'tmp=$2.sanbid-legion.new\n'
      + 'sed "s|@ICON@|$4|" "$1" > "$tmp" || exit 0\n'
      + 'if cmp -s "$tmp" "$2"; then rm -f "$tmp"; else mv -f "$tmp" "$2"; fi\n',
      "sh", pluginDir + "/legion.desktop", destDesktop, marker, pluginDir + "/icon.svg"])
  }

  onManifestChanged: installDesktop()
  Component.onCompleted: {
    installDesktop()
    refresh()
    applyTimer.restart()
  }
  Component.onDestruction: {
    if (!desktopInstalled) return
    Quickshell.execDetached(["sh", "-c",
      'grep -q "$2" "$1" 2>/dev/null && rm -f "$1"\n',
      "sh", destDesktop, marker])
  }

  onOnBatteryChanged: if (settings.autoRefresh) applyTimer.restart()
  onDesiredHzChanged: if (settings.autoRefresh) applyTimer.restart()
  onPanelOpenChanged: if (panelOpen) refresh()

  Connections {
    target: UPower
    function onOnBatteryChanged() {
      if (root.settings.autoRefresh) applyTimer.restart()
    }
  }

  Timer {
    id: applyTimer
    interval: 280
    onTriggered: root.applyDesired()
  }

  Timer {
    interval: root.panelOpen ? 2000 : 5000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: {
      root.refresh()
      if (root.settings.autoRefresh) root.applyDesired()
    }
  }

  QtObject {
    id: helper
    property var pending: []
    property var current: null

    function enqueue(args) {
      pending = pending.concat([args])
      pump()
    }

    function pump() {
      if (proc.running || pending.length === 0) return
      current = pending[0]
      pending = pending.slice(1)
      proc.command = [root.helperPath].concat(current)
      proc.running = true
    }
  }

  Process {
    id: proc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.adopt(text)
    }
    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var err = String(text || "").trim()
        if (err) root.lastError = err
      }
    }
    onExited: {
      root.applying = false
      Qt.callLater(helper.pump)
    }
  }

  IpcHandler {
    target: "sanbid.legion"

    function apply(): void { root.applyDesired() }
    function refresh(): void { root.refresh() }
    function toggleAuto(): void { root.setAutoRefresh(!root.settings.autoRefresh) }
    function status(): string {
      return JSON.stringify({
        onBattery: root.onBattery,
        currentHz: root.currentHz,
        desiredHz: root.desiredHz,
        autoRefresh: root.settings.autoRefresh,
        product: root.product,
        profile: root.profile
      })
    }
  }
}
