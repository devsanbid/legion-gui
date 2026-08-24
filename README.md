# Legion

Lenovo Legion Vantage for [Omarchy](https://omarchy.org/) — a real window, not a bar chip.

Live thermals, Quiet through Max, custom CPU TDP, 240 Hz on the brick / 60 Hz on battery, conservation and rapid charge, 4-zone RGB, Hybrid GPU, Fn lock, always-on USB, and the camera killswitch.

Built and tested on a **Legion 5 16IRX9** (i9-14900HX, RTX 4070, 2560×1600 240 Hz, ITE 8295 4-zone keyboard).

## Install

```bash
omarchy plugin add https://github.com/devsanbid/legion-gui.git --enable --yes
```

Open it:

- App launcher → **Legion**
- Omarchy menu → **Setup → Legion**
- `omarchy-shell shell toggle sanbid.legion`

Remove with `omarchy plugin remove sanbid.legion --yes`.

## What it controls

| Page | What |
| --- | --- |
| **Overview** | CPU / GPU / fan / battery meters, current profile and refresh, follow-charger and conservation |
| **Performance** | Quiet, Balanced, Performance, Max, Custom. Custom CPU PL1 (50–115 W) and PL2 (60–167 W) |
| **Display** | 240 Hz while charging, 60 Hz on battery, both rates pickable |
| **Battery** | Conservation / Standard / Rapid, health, cycles, watt-hours |
| **Lighting** | 4-zone TrueStrike RGB: static, breath, wave, hue, brightness, speed, color presets |
| **GPU** | Hybrid vs Integrated (`supergfxctl`). NVIDIA temp, watts, clock when the dGPU is awake |
| **System** | Fn lock, always-on USB, camera EC power. Fans follow **Performance**, not the old IdeaPad EC switch |

Settings that belong in `shell.json` (follow-charger, Hz, lighting) persist. Hardware toggles go straight to the EC / WMI / Hyprland.

## Keys

| | |
| --- | --- |
| `Tab` / `Shift+Tab` | next / previous page |
| `j` `k` / `↑` `↓` | walk the page list |
| `Esc` | close |

## Fans

On this 16IRX9 the IdeaPad `fan_mode` sysfs file **does not work**. Writes of Dust / Full are accepted by the kernel and ignored by the firmware (`fan reporting/tuning is unsupported on this device`). Quiet still idles the fans around **1900 RPM** — they are spinning, just quiet.

Use **Performance → Quiet / Balanced / Performance / Max**. That is the Vantage thermal curve.

A minute or two on **Max** to blow dust is fine. Leaving Max for hours is extra noise, hotter vents, and worse battery.

## How it talks to the machine

`bin/legion-ctl` is a small Python helper. The background service polls it and applies charger-based refresh with `hyprctl eval` (Hyprland's Lua parser rejects `hyprctl keyword`). Privileged sysfs writes use `sudo -n`.

| Path | Role |
| --- | --- |
| `/sys/firmware/acpi/platform_profile` | Quiet / Balanced / Performance / Max / Custom |
| `lenovo-wmi-other` firmware attributes | CPU PL1 / PL2 |
| IdeaPad `VPC2004` | conservation, Fn lock, USB charging, camera |
| `/sys/class/power_supply/BAT1/charge_types` | Conservation / Standard / Rapid |
| `hyprctl eval hl.monitor(...)` | refresh rate, session-only so Screens can keep `monitors.lua` |
| ITE hidraw `048d:c994` | 4-zone RGB |
| `supergfxctl` | Hybrid / Integrated. A mode switch may need logout |

Refresh is not written into `~/.config/hypr/monitors.lua`. The service reapplies it when AC is plugged or unplugged.

## Requirements

- Omarchy with `omarchy-shell` (Quickshell)
- Hyprland with the Lua config parser
- Python 3
- Passwordless `sudo` for EC / WMI writes (Omarchy's usual setup)
- `supergfxctl` if you want GPU mode switching
- `nvidia-smi` for dGPU telemetry (Hybrid only)

## Develop

```bash
omarchy plugin validate .
node --test tests/model.test.js
omarchy-shell shell rescanPlugins
omarchy-shell shell toggle sanbid.legion
```

Plugin id is `sanbid.legion`. After a QML change that the shell cached, `omarchy restart shell`.

## License

MIT
