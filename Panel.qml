import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Commons
import qs.Ui
import "Model.js" as Model

Item {
  id: root

  property string omarchyPath: Quickshell.env("OMARCHY_PATH")
  property var shell: null
  property var manifest: null
  property var service: null

  property bool closingFromHost: false
  readonly property bool opened: window.visible
  property int sectionIndex: 0
  property int cursorIndex: 0

  property color background: Color.menu.background
  property color foreground: Color.menu.text
  property color accent: Color.accent
  property string fontFamily: Style.font.menuFamily
  readonly property color muted: Qt.darker(foreground, 1.55)
  readonly property color track: Qt.rgba(foreground.r, foreground.g, foreground.b, 0.12)

  readonly property string pluginId: (manifest && manifest.id) || Model.PLUGIN_ID
  readonly property var sections: Model.SECTIONS
  readonly property var section: sections[Math.max(0, Math.min(sections.length - 1, sectionIndex))]
  readonly property var settings: service ? service.settings : Model.normalizeSettings({})
  readonly property var rates: service ? service.rates : []
  readonly property var rateChoices: Model.rateOptions(rates)
  readonly property int currentHz: service ? service.currentHz : 0
  readonly property int desiredHz: service ? service.desiredHz : 0
  readonly property bool onBattery: service ? service.onBattery : false
  readonly property bool autoRefresh: settings.autoRefresh === true
  readonly property string acValue: String(settings.acHz > 0 ? settings.acHz : Model.maxRate(rates))
  readonly property string batteryValue: String(settings.batteryHz > 0 ? settings.batteryHz : Model.minRate(rates))
  readonly property string product: service ? service.product : "Legion"
  readonly property string lastError: service ? String(service.lastError || "") : ""
  readonly property var telemetry: service ? service.telemetry : ({})
  readonly property var batteryInfo: service ? service.battery : ({})
  readonly property var tdp: service ? service.tdp : ({})
  readonly property var gfx: service ? service.gfx : ({})
  readonly property var keyboard: service && service.keyboard ? service.keyboard : ({ present: false })

  function open(payloadJson) {
    closingFromHost = false
    window.visible = true
    if (service) {
      service.panelOpen = true
      if (service.refresh) service.refresh()
    }
    Qt.callLater(function () { if (keyCatcher) keyCatcher.forceActiveFocus() })
  }

  function close() {
    if (service) service.panelOpen = false
    closingFromHost = true
    window.visible = false
    closingFromHost = false
  }

  function dismiss() {
    if (shell && typeof shell.hide === "function")
      shell.hide(pluginId)
    else close()
  }

  function toggle() {
    if (root.opened) dismiss()
    else open("{}")
  }

  function moveSection(delta) {
    var count = sections.length
    sectionIndex = (sectionIndex + delta + count) % count
    cursorIndex = 0
  }

  function num(obj, key, fallback) {
    return Model.pickNumber(obj, key, fallback)
  }

  function textOf(obj, key, fallback) {
    return Model.pickString(obj, key, fallback)
  }

  component Meter: Column {
    property string label: ""
    property string valueText: "—"
    property real fraction: 0
    property color fill: root.accent
    width: parent ? (parent.width - parent.spacing * 3) / 4 : 120
    spacing: Style.space(6)

    Row {
      width: parent.width
      Text {
        text: label
        color: root.muted
        font.family: root.fontFamily
        font.pixelSize: Style.font.caption
        font.bold: true
        font.letterSpacing: 1
      }
      Item { width: Math.max(0, parent.width - parent.children[0].implicitWidth - parent.children[2].implicitWidth); height: 1 }
      Text {
        text: valueText
        color: root.foreground
        font.family: root.fontFamily
        font.pixelSize: Style.font.body
        font.bold: true
      }
    }

    Rectangle {
      width: parent.width
      height: Style.space(6)
      radius: height / 2
      color: root.track
      Rectangle {
        width: Math.round(parent.width * Math.max(0, Math.min(1, fraction)))
        height: parent.height
        radius: parent.radius
        color: fill
        Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
      }
    }
  }

  FloatingWindow {
    id: window
    visible: false
    title: "Legion"
    color: root.background
    implicitWidth: Style.space(980)
    implicitHeight: Style.space(720)
    minimumSize: Qt.size(Style.space(760), Style.space(560))
    maximized: false
    fullscreen: false

    onVisibleChanged: {
      if (visible) {
        if (root.service) root.service.panelOpen = true
      } else {
        if (root.service) root.service.panelOpen = false
        if (!root.closingFromHost && root.shell && typeof root.shell.hide === "function")
          root.shell.hide(root.pluginId)
      }
    }

    Item {
      id: keyCatcher
      anchors.fill: parent
      focus: true
      Keys.onPressed: function (event) {
        var vim = !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))
        if (event.key === Qt.Key_Escape) { root.dismiss(); event.accepted = true }
        else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
          var back = event.key === Qt.Key_Backtab || (event.modifiers & Qt.ShiftModifier)
          root.moveSection(back ? -1 : 1)
          event.accepted = true
        } else if (event.key === Qt.Key_Down || (vim && event.key === Qt.Key_J)) {
          root.sectionIndex = Math.min(root.sections.length - 1, root.sectionIndex + 1)
          event.accepted = true
        } else if (event.key === Qt.Key_Up || (vim && event.key === Qt.Key_K)) {
          root.sectionIndex = Math.max(0, root.sectionIndex - 1)
          event.accepted = true
        }
      }

      ColumnLayout {
        anchors.fill: parent
        anchors.margins: Style.spacing.panelPadding
        spacing: Style.spacing.panelGap

        Item {
          Layout.fillWidth: true
          Layout.preferredHeight: Math.max(titleBlock.implicitHeight, closeButton.implicitHeight)

          Column {
            id: titleBlock
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2

            Text {
              text: "Legion Vantage"
              color: root.foreground
              font.family: root.fontFamily
              font.pixelSize: Style.font.heading
              font.bold: true
            }

            Text {
              text: root.product + (root.service && root.service.bios ? "  ·  BIOS " + root.service.bios : "")
              color: root.muted
              font.family: root.fontFamily
              font.pixelSize: Style.font.caption
            }
          }

          PanelActionButton {
            id: closeButton
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            iconText: "󰅖"
            tooltipText: "Close  ·  Esc"
            foreground: root.foreground
            onClicked: root.dismiss()
          }
        }

        Row {
          Layout.fillWidth: true
          spacing: Style.space(14)

          Meter {
            label: "CPU"
            valueText: Model.formatTemp(root.num(root.telemetry, "cpuTemp", -1))
            fraction: Model.tempFraction(root.num(root.telemetry, "cpuTemp", 0), 30, 100)
            fill: root.num(root.telemetry, "cpuTemp", 0) >= 85 ? Color.urgent : root.accent
          }
          Meter {
            label: "GPU"
            valueText: Model.formatTemp(root.num(root.telemetry, "gpuTemp", -1))
            fraction: Model.tempFraction(root.num(root.telemetry, "gpuTemp", 0), 30, 90)
            fill: root.accent
          }
          Meter {
            label: "FAN"
            valueText: Model.formatRpm(root.num(root.telemetry, "fanRpm", -1))
            fraction: Math.min(1, root.num(root.telemetry, "fanRpm", 0) / 5500)
          }
          Meter {
            label: "BAT"
            valueText: (root.service && root.service.capacity >= 0 ? root.service.capacity + "%" : "—")
            fraction: (root.service && root.service.capacity >= 0 ? root.service.capacity / 100 : 0)
          }
        }

        Text {
          visible: root.lastError !== ""
          Layout.fillWidth: true
          text: root.lastError
          color: Color.urgent
          font.family: root.fontFamily
          font.pixelSize: Style.font.caption
          wrapMode: Text.WordWrap
        }

        PanelSeparator { foreground: root.foreground; Layout.fillWidth: true }

        RowLayout {
          Layout.fillWidth: true
          Layout.fillHeight: true
          spacing: Style.spacing.panelGap

          Column {
            id: rail
            Layout.preferredWidth: Style.space(158)
            Layout.alignment: Qt.AlignTop
            spacing: Style.spacing.xs

            Repeater {
              model: root.sections
              Button {
                required property var modelData
                required property int index
                width: rail.width
                text: modelData.title
                iconText: modelData.icon
                leftAlign: true
                selected: root.sectionIndex === index
                foreground: root.foreground
                accent: root.accent
                fontFamily: root.fontFamily
                onClicked: root.sectionIndex = index
              }
            }
          }

          Rectangle {
            Layout.preferredWidth: 1
            Layout.fillHeight: true
            color: root.track
          }

          Flickable {
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: width
            contentHeight: sectionColumn.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height

            Column {
              id: sectionColumn
              width: parent.width
              spacing: Style.spacing.lg

              Text {
                width: parent.width
                text: root.section.blurb
                color: root.muted
                font.family: root.fontFamily
                font.pixelSize: Style.font.caption
                wrapMode: Text.WordWrap
              }

              Column {
                visible: root.section.id === "overview"
                width: parent.width
                spacing: Style.spacing.md

                Text {
                  width: parent.width
                  text: Model.profileLabel(root.service ? root.service.profile : "")
                    + "  ·  " + Model.formatHz(root.currentHz)
                    + "  ·  " + (root.gfx && root.gfx.mode ? root.gfx.mode : "GPU")
                    + "  ·  " + (root.onBattery ? "Battery" : "AC")
                  color: root.foreground
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.title
                  font.bold: true
                  wrapMode: Text.WordWrap
                }

                Text {
                  width: parent.width
                  text: root.textOf(root.telemetry, "cpuName", "")
                    + (root.telemetry && root.telemetry.gpuName ? "  ·  " + root.telemetry.gpuName : "")
                  color: root.muted
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.caption
                  wrapMode: Text.WordWrap
                }

                Row {
                  spacing: Style.space(18)
                  Text {
                    text: "PL1 " + (root.tdp && root.tdp.pl1 ? root.tdp.pl1 + " W" : "—")
                    color: root.foreground
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.body
                  }
                  Text {
                    text: "PL2 " + (root.tdp && root.tdp.pl2 ? root.tdp.pl2 + " W" : "—")
                    color: root.foreground
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.body
                  }
                  Text {
                    text: "dGPU " + Model.formatWatts(root.num(root.telemetry, "gpuPowerW", -1))
                    color: root.foreground
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.body
                  }
                  Text {
                    text: "NVMe " + Model.formatTemp(root.num(root.telemetry, "nvmeTemp", -1))
                    color: root.foreground
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.body
                  }
                }

                Toggle {
                  width: parent.width
                  label: "Follow charger"
                  description: "240 Hz on AC, 60 Hz on battery."
                  checked: root.autoRefresh
                  foreground: root.foreground
                  accent: root.accent
                  fontFamily: root.fontFamily
                  onClicked: if (root.service) root.service.setAutoRefresh(!root.autoRefresh)
                }

                Toggle {
                  width: parent.width
                  label: "Conservation"
                  description: "Hold the pack around 80% when the adapter stays in."
                  checked: root.service ? root.service.conservation : false
                  foreground: root.foreground
                  accent: root.accent
                  fontFamily: root.fontFamily
                  onClicked: if (root.service) root.service.setConservation(!root.service.conservation)
                }
              }

              Column {
                visible: root.section.id === "performance"
                width: parent.width
                spacing: Style.spacing.md

                PanelSectionHeader {
                  text: "Thermal profile"
                  foreground: root.foreground
                  fontFamily: root.fontFamily
                }

                ButtonGroup {
                  width: parent.width
                  options: Model.profileOptions(root.service ? root.service.profiles : [])
                  value: root.service ? String(root.service.profile) : ""
                  foreground: root.foreground
                  accent: root.accent
                  fontFamily: root.fontFamily
                  onChanged: function (next) { if (root.service) root.service.setProfile(next) }
                }

                Text {
                  width: parent.width
                  text: Model.profileHint(root.service ? root.service.profile : "")
                  color: root.muted
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.caption
                  wrapMode: Text.WordWrap
                }

                PanelSectionHeader {
                  text: "CPU power limits  ·  watts"
                  foreground: root.foreground
                  fontFamily: root.fontFamily
                }

                Text {
                  text: "Sustained (PL1)  " + (root.tdp && root.tdp.pl1 ? root.tdp.pl1 + " W" : "—")
                  color: root.foreground
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body
                }

                PanelSlider {
                  width: parent.width
                  minimum: Number(root.tdp && root.tdp.pl1Min ? root.tdp.pl1Min : 50)
                  maximum: Number(root.tdp && root.tdp.pl1Max ? root.tdp.pl1Max : 115)
                  step: 1
                  integer: true
                  value: Number(root.tdp && root.tdp.pl1 ? root.tdp.pl1 : 70)
                  fillColor: root.accent
                  trackColor: root.track
                  knobColor: root.foreground
                  tickColor: root.background
                  onReleased: function (next) {
                    if (root.service) root.service.setTdp(next, root.tdp && root.tdp.pl2 ? root.tdp.pl2 : 119)
                  }
                }

                Text {
                  text: "Boost (PL2)  " + (root.tdp && root.tdp.pl2 ? root.tdp.pl2 + " W" : "—")
                  color: root.foreground
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body
                }

                PanelSlider {
                  width: parent.width
                  minimum: Number(root.tdp && root.tdp.pl2Min ? root.tdp.pl2Min : 60)
                  maximum: Number(root.tdp && root.tdp.pl2Max ? root.tdp.pl2Max : 167)
                  step: 1
                  integer: true
                  value: Number(root.tdp && root.tdp.pl2 ? root.tdp.pl2 : 119)
                  fillColor: root.accent
                  trackColor: root.track
                  knobColor: root.foreground
                  tickColor: root.background
                  onReleased: function (next) {
                    if (root.service) root.service.setTdp(root.tdp && root.tdp.pl1 ? root.tdp.pl1 : 70, next)
                  }
                }
              }

              Column {
                visible: root.section.id === "display"
                width: parent.width
                spacing: Style.spacing.md

                Toggle {
                  width: parent.width
                  label: "Follow charger"
                  description: "Max refresh while charging, the slower panel on battery."
                  checked: root.autoRefresh
                  foreground: root.foreground
                  accent: root.accent
                  fontFamily: root.fontFamily
                  onClicked: if (root.service) root.service.setAutoRefresh(!root.autoRefresh)
                }

                PanelSectionHeader {
                  text: "Charging  ·  now " + Model.formatHz(root.currentHz)
                  foreground: root.foreground
                  fontFamily: root.fontFamily
                }

                ButtonGroup {
                  width: parent.width
                  options: root.rateChoices
                  value: root.acValue
                  foreground: root.foreground
                  accent: root.accent
                  fontFamily: root.fontFamily
                  onChanged: function (next) { if (root.service) root.service.setAcHz(Number(next)) }
                }

                PanelSectionHeader {
                  text: "Battery"
                  foreground: root.foreground
                  fontFamily: root.fontFamily
                }

                ButtonGroup {
                  width: parent.width
                  options: root.rateChoices
                  value: root.batteryValue
                  foreground: root.foreground
                  accent: root.accent
                  fontFamily: root.fontFamily
                  onChanged: function (next) { if (root.service) root.service.setBatteryHz(Number(next)) }
                }
              }

              Column {
                visible: root.section.id === "battery"
                width: parent.width
                spacing: Style.spacing.md

                Text {
                  width: parent.width
                  text: (root.service && root.service.capacity >= 0 ? root.service.capacity + "%" : "—")
                    + "  ·  " + Model.healthLabel(root.num(root.batteryInfo, "health", 0))
                    + (root.batteryInfo && root.batteryInfo.cycles ? "  ·  " + root.batteryInfo.cycles + " cycles" : "")
                  color: root.foreground
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.title
                  font.bold: true
                }

                Text {
                  width: parent.width
                  text: (root.batteryInfo && root.batteryInfo.energyNowWh != null
                    ? root.batteryInfo.energyNowWh + " / " + root.batteryInfo.energyFullWh + " Wh"
                    : "")
                    + (root.batteryInfo && root.batteryInfo.health ? "  ·  " + root.batteryInfo.health + "% of design" : "")
                    + (root.onBattery
                      ? "  ·  drawing " + Model.formatWatts(root.num(root.batteryInfo, "powerW", -1))
                      : "")
                  color: root.muted
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.caption
                  wrapMode: Text.WordWrap
                }

                PanelSectionHeader {
                  text: "Charge mode"
                  foreground: root.foreground
                  fontFamily: root.fontFamily
                }

                ButtonGroup {
                  width: parent.width
                  options: Model.chargeOptions(root.batteryInfo && root.batteryInfo.chargeTypes)
                  value: String(root.batteryInfo && root.batteryInfo.chargeType ? root.batteryInfo.chargeType : "")
                  foreground: root.foreground
                  accent: root.accent
                  fontFamily: root.fontFamily
                  onChanged: function (next) { if (root.service) root.service.setChargeType(next) }
                }

                Toggle {
                  width: parent.width
                  label: "Conservation"
                  description: "Same as Long Life. Stops around 80% so the pack lasts more years."
                  checked: root.service ? root.service.conservation : false
                  foreground: root.foreground
                  accent: root.accent
                  fontFamily: root.fontFamily
                  onClicked: if (root.service) root.service.setConservation(!root.service.conservation)
                }
              }

              Column {
                visible: root.section.id === "lighting"
                width: parent.width
                spacing: Style.spacing.md

                Text {
                  visible: !(root.keyboard && root.keyboard.present)
                  width: parent.width
                  text: "No ITE 8295 keyboard showed up. Lighting stays dark until hidraw is reachable."
                  color: root.muted
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body
                  wrapMode: Text.WordWrap
                }

                PanelSectionHeader {
                  text: "Effect"
                  foreground: root.foreground
                  fontFamily: root.fontFamily
                }

                ButtonGroup {
                  width: parent.width
                  options: Model.KEYBOARD_EFFECTS
                  value: root.settings.keyboardEffect === "off" ? "static" : root.settings.keyboardEffect
                  foreground: root.foreground
                  accent: root.accent
                  fontFamily: root.fontFamily
                  onChanged: function (next) { if (root.service) root.service.setKeyboardEffect(next) }
                }

                PanelSectionHeader {
                  text: "Brightness"
                  foreground: root.foreground
                  fontFamily: root.fontFamily
                }

                ButtonGroup {
                  options: [{ value: "1", label: "Low" }, { value: "2", label: "High" }]
                  value: String(root.settings.keyboardBrightness)
                  foreground: root.foreground
                  accent: root.accent
                  fontFamily: root.fontFamily
                  onChanged: function (next) { if (root.service) root.service.setKeyboardBrightness(Number(next)) }
                }

                PanelSectionHeader {
                  text: "Speed"
                  foreground: root.foreground
                  fontFamily: root.fontFamily
                }

                ButtonGroup {
                  options: [{ value: "1", label: "1" }, { value: "2", label: "2" }, { value: "3", label: "3" }, { value: "4", label: "4" }]
                  value: String(root.settings.keyboardSpeed)
                  foreground: root.foreground
                  accent: root.accent
                  fontFamily: root.fontFamily
                  onChanged: function (next) { if (root.service) root.service.setKeyboardSpeed(Number(next)) }
                }

                Flow {
                  width: parent.width
                  spacing: Style.spacing.sm
                  Repeater {
                    model: Model.KEYBOARD_PRESETS
                    Button {
                      required property var modelData
                      text: modelData.label
                      selected: root.settings.keyboardColor === modelData.id
                      bordered: true
                      foreground: root.foreground
                      accent: root.accent
                      fontFamily: root.fontFamily
                      onClicked: if (root.service) root.service.setKeyboardPreset(modelData.id)
                    }
                  }
                }

                Text {
                  visible: !!(root.keyboard && root.keyboard.present)
                  width: parent.width
                  text: "Controller " + String(root.keyboard.id || "") + "  ·  four zones, left to right"
                  color: root.muted
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.caption
                }
              }

              Column {
                visible: root.section.id === "gpu"
                width: parent.width
                spacing: Style.spacing.md

                Text {
                  width: parent.width
                  text: (root.gfx && root.gfx.mode ? root.gfx.mode : "—")
                    + (root.telemetry && root.telemetry.gpuName ? "  ·  " + root.telemetry.gpuName : "")
                  color: root.foreground
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.title
                  font.bold: true
                  wrapMode: Text.WordWrap
                }

                Text {
                  width: parent.width
                  visible: !!(root.gfx && root.gfx.pending && String(root.gfx.pending) !== "" && String(root.gfx.pending).toLowerCase() !== "unknown")
                  text: "Pending: " + String(root.gfx && root.gfx.pending ? root.gfx.pending : "")
                    + " — log out or reboot to finish the switch."
                  color: Color.urgent
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.caption
                  wrapMode: Text.WordWrap
                }

                ButtonGroup {
                  width: parent.width
                  options: Model.gfxOptions(root.gfx && root.gfx.supported)
                  value: String(root.gfx && root.gfx.mode ? root.gfx.mode : "")
                  foreground: root.foreground
                  accent: root.accent
                  fontFamily: root.fontFamily
                  onChanged: function (next) { if (root.service) root.service.setGfx(next) }
                }

                Text {
                  width: parent.width
                  text: "Temp " + Model.formatTemp(root.num(root.telemetry, "gpuTemp", -1))
                    + "  ·  " + Model.formatWatts(root.num(root.telemetry, "gpuPowerW", -1))
                    + "  ·  " + Model.formatMhz(root.num(root.telemetry, "gpuClockMHz", -1))
                    + (root.telemetry && root.telemetry.gpuUtil != null ? "  ·  " + Math.round(root.telemetry.gpuUtil) + "%" : "")
                    + (root.telemetry && root.telemetry.gpuPstate ? "  ·  " + root.telemetry.gpuPstate : "")
                  color: root.muted
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.caption
                  wrapMode: Text.WordWrap
                }

                Text {
                  width: parent.width
                  text: "Integrated sleeps the RTX 4070 for battery. Hybrid is the Vantage default."
                  color: root.muted
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.caption
                  wrapMode: Text.WordWrap
                }
              }

              Column {
                visible: root.section.id === "system"
                width: parent.width
                spacing: Style.spacing.md

                Toggle {
                  width: parent.width
                  label: "Fn lock"
                  description: "Media keys without holding Fn."
                  checked: root.service ? root.service.fnLock : false
                  foreground: root.foreground
                  accent: root.accent
                  fontFamily: root.fontFamily
                  onClicked: if (root.service) root.service.setFnLock(!root.service.fnLock)
                }

                Toggle {
                  width: parent.width
                  label: "Always-on USB"
                  description: "Keep USB ports powered with the lid shut."
                  checked: root.service ? root.service.usbCharging : false
                  foreground: root.foreground
                  accent: root.accent
                  fontFamily: root.fontFamily
                  onClicked: if (root.service) root.service.setUsbCharging(!root.service.usbCharging)
                }

                Toggle {
                  width: parent.width
                  label: "Camera"
                  description: "EC camera power. Off is a hardware killswitch on this Legion."
                  checked: root.service ? root.service.camera : false
                  foreground: root.foreground
                  accent: root.accent
                  fontFamily: root.fontFamily
                  onClicked: if (root.service) root.service.setCamera(!root.service.camera)
                }

                PanelSectionHeader {
                  text: "Fans  ·  " + Model.formatRpm(root.num(root.telemetry, "fanRpm", -1))
                  foreground: root.foreground
                  fontFamily: root.fontFamily
                }

                Text {
                  width: parent.width
                  text: "They are spinning. Quiet idles around 1900 RPM, which is almost silent. This 16IRX9 does not honor the old IdeaPad Dust/Full EC switch — Linux reports fan tuning as unsupported. Vantage’s Quiet / Balanced / Performance / Max on the Performance page is what actually changes the curve."
                  color: root.muted
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.caption
                  wrapMode: Text.WordWrap
                }

                ButtonGroup {
                  options: [
                    { value: "low-power", label: "Quiet" },
                    { value: "max-power", label: "Max fans" }
                  ]
                  value: root.service && (root.service.profile === "low-power" || root.service.profile === "max-power")
                    ? String(root.service.profile) : ""
                  foreground: root.foreground
                  accent: root.accent
                  fontFamily: root.fontFamily
                  onChanged: function (next) { if (root.service) root.service.setProfile(next) }
                }

                Text {
                  width: parent.width
                  text: "A minute or two on Max to blow dust is fine. Leaving Max for hours is extra noise, heat at the vents, and worse battery — use it for a clean-out, then go back to Quiet or Balanced."
                  color: root.muted
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.caption
                  wrapMode: Text.WordWrap
                }
              }
            }
          }
        }
      }
    }
  }
}
