<div align="center">
  <br>
  <a href="https://github.com/appmocca/PocketPulse-NC03"><img src="./docs/AppIcon.png" alt="PocketPulse App Icon" width="136"></a>
  <br>
  <h1>PocketPulse-NC03</h1>
  <p>Minimalist native macOS menu bar &amp; iOS (with iPhone Duo foldable support) monitor and hidden hardware control center for the <strong>HYBRID Wi-Fi 5G NC03</strong> pocket router</p>
  <p>Built on a strict <strong>Less is More</strong> philosophy · System-adaptive <strong>Liquid Glass</strong> · Physical-NIC TUN bypass · Zero-idle-CPU standby</p>
  <p><a href="./README.md">简体中文</a> · <strong>English Documentation</strong> · <a href="https://github.com/appmocca/PocketPulse-NC03/releases/latest">Download DMG / IPA</a> · <a href="https://github.com/appmocca/PocketPulse-NC03/issues">Open an Issue</a> · <a href="https://github.com/appmocca/PocketPulse-NC03/pulls">Submit a PR</a></p>
  <p>
    <a href="https://github.com/appmocca/PocketPulse-NC03"><img alt="Version" src="https://img.shields.io/badge/Version-v2.0.0-0EA5E9?style=flat-square"></a>
    <a href="https://github.com/appmocca/PocketPulse-NC03"><img alt="Platform" src="https://img.shields.io/badge/macOS-14%2B%20%7C%20iOS%2017%2B%20%26%20iPhone%20Duo-111827?style=flat-square&logo=apple"></a>
    <a href="https://github.com/appmocca/PocketPulse-NC03"><img alt="Swift" src="https://img.shields.io/badge/Swift-6%20%2F%20SwiftUI-F05138?style=flat-square&logo=swift&logoColor=white"></a>
    <a href="./LICENSE"><img alt="License" src="https://img.shields.io/badge/License-MIT-blue?style=flat-square"></a>
  </p>
</div>

---

> [!TIP]
> **Coexists with Shadowrocket / Clash / Surge**: Admin requests, second-hop 5G WAN latency checks, and public exit IP probes all run over Darwin BSD sockets bound via `IP_BOUND_IF` to your `192.168.0.x` physical/USB interface (with `SO_NOSIGPIPE` and `Connection: close`). **Leave your VPN / TUN proxy on** — `192.168.0.1` connects directly without `HTTP 408` stalls or disconnect crashes.

> [!NOTE]
> **USB-C Stability on macOS 26 / 27**: Use a full-featured **USB 3.0 (5 Gbps)** data cable when connecting over USB-C (`AppleUserECM`) to avoid RX stalls seen on some USB 2.0 cables under macOS 27.

## What's New in v2.0.0: Less is More

Version 2.0 is a ground-up simplification built for quiet, zero-clutter everyday use:

- **Ruthlessly Slimmed UI & Codebase**:
  - 3-zone Bento dashboard (Header + Combined Speed Waveform & Link Card + Clean Today/Month Usage Card) with a **3-button dock** (`Controls` / `New IP` / `Settings`);
  - Hardware Control Center reduced from 4 tabs to **2 high-value tabs** (`Cellular & Bands` / `Link & Power`), with firmware/WAN/masked ICCID/IMEI tucked into a collapsed disclosure group;
  - **Zero Unicode emojis** (crisp SF Symbols everywhere) and a single system-adaptive macOS/iOS Light & Dark **Liquid Glass** design system;
  - Pure macOS menu bar app (`LSUIElement = YES`, quiet launch, optional popover pin). Demo fake waveforms, multi-theme skins, 31-day heatmap, showcase card exporter, and always-on probe tabs are gone — raw MGDB diagnostics live under **Option (⌥) + Right-Click** on macOS and **Settings → Developer Diagnostics** on iOS.
- **Zero-Idle-CPU Standby**:
  - `NWPathMonitor` immediately kills timers, network polling, and redraws when off the `192.168.0.x` subnet or after 3 consecutive non-NC03 responses;
  - Dirty-checked `StatusBarRenderSignature` bitmap cache, narrower `38pt / 52pt` `OFF` offline glyph, and optional **Auto-hide menu bar icon when offline**.
- **Quiet Automations (Zero Visual Noise)**:
  - **Thermal, Low-Battery & Quota Alerts** (`NotificationGuardian`): native notifications with hysteresis (`≥48°C / ≤43°C`, `≤15% / ≥25%`, monthly quota `85% / 95%` deduped per month);
  - **Auto Safe-Charge on USB-C**: automatically enables battery safe-charge once per plugged-in USB-C session;
  - **Native Launch at Login** on macOS via `SMAppService.mainApp`.
- **Reliability & Security Fixes**:
  - `SO_NOSIGPIPE` crash prevention, real proxy-bypassed 2nd-hop cellular latency & exit IP, accurate RFC 1918 `172.16.0.0/12` CGNAT check, 32-bit NIC counter wraparound guard, non-reentrant polling lock, and atomic `0600` credential storage with `clearPassword()`.
- **Full Hidden Hardware Control**:
  - Unlocks hidden **`mnet_band_lock_list` 5G NR / 4G LTE band locking** and **`5G Only` / `Auto` / `4G Only`** RAT preference;
  - **Optimal Band Scanner**: sequentially probes carrier candidate bands (`N28 / N41 / N79`, etc.), ranks them by settled `RSRP / SINR`, offers one-click locking, and restores your prior lock on completion or cancel;
  - **ECO 5GHz Wi-Fi Rescue** (no factory reset), **Surge side-router DHCP & IPv6 toggles**, IP passthrough bridge mode, one-click redial for new IP, and remote reboot/power-off.
- **Shared Core + `iPhone Duo` Foldable Support**:
  - macOS and iOS share the exact same `Sources/PocketPulse/Core` and `Models` layer; iOS retains full `UIHingeInteraction` cover / flex desk HUD / unfolded dual-pane support.

---

## Screenshots (v2.0.0 · 2x Retina)

### Dashboard: Dark / Light Adaptive · Alerts · Zero-CPU Standby

<div align="center">
  <table>
    <tr>
      <td align="center" width="50%">
        <img src="./docs/zh_dashboard.png" alt="Dark Mode Dashboard" width="340">
        <br><sub><b>Dark Mode: Whole-Router Waveform · Dual-Hop Ping · Quota Progress</b></sub>
      </td>
      <td align="center" width="50%">
        <img src="./docs/zh_dashboard_light.png" alt="Light Mode Dashboard" width="340">
        <br><sub><b>Light Mode: System-Adaptive Porcelain Liquid Glass</b></sub>
      </td>
    </tr>
    <tr>
      <td align="center" width="50%">
        <img src="./docs/zh_thermal_warning.png" alt="Thermal & Quota Alert State" width="340">
        <br><sub><b>Progressive Disclosure: 48°C Alert Pill · 14% Battery · 92% Quota</b></sub>
      </td>
      <td align="center" width="50%">
        <img src="./docs/zh_offline_standby.png" alt="Offline Zero-CPU Standby" width="340">
        <br><sub><b>Offline Standby: NWPathMonitor · 0% CPU Sleep</b></sub>
      </td>
    </tr>
  </table>
</div>

### 2-Tab Control Center · Settings · English UI

<div align="center">
  <table>
    <tr>
      <td align="center" width="50%">
        <img src="./docs/zh_control_cellular.png" alt="Cellular & Bands Tab" width="420">
        <br><sub><b>Tab 1 Cellular & Bands: Hidden 5G/4G Lock & Signal Ranking</b></sub>
      </td>
      <td align="center" width="50%">
        <img src="./docs/zh_control_link_power.png" alt="Link & Power Tab" width="420">
        <br><sub><b>Tab 2 Link & Power: Safe-Charge · Wi-Fi Rescue · DHCP/IPv6</b></sub>
      </td>
    </tr>
    <tr>
      <td align="center" width="50%">
        <img src="./docs/zh_settings.png" alt="Settings Sheet" width="380">
        <br><sub><b>Settings: Launch at Login · Auto-Hide · Safe-Charge · Alerts</b></sub>
      </td>
      <td align="center" width="50%">
        <img src="./docs/en_dashboard.png" alt="English Dashboard" width="340">
        <br><sub><b>Full English & Chinese Localization</b></sub>
      </td>
    </tr>
  </table>
</div>

### Menu Bar Density Matrix (Dark & Light)

<div align="center">
  <img src="./docs/menubar_densities.png" alt="Menu Bar Density Matrix" width="680">
  <br><sub><b>48pt Ultra Compact · 82pt Standard Dual · 108pt Full Sparkline · 38pt/52pt Offline OFF</b></sub>
</div>

---

## Quick Start

### macOS (Build & Run Universal v2.0.0)

```bash
git clone https://github.com/appmocca/PocketPulse-NC03.git
cd PocketPulse-NC03
chmod +x scripts/build_and_run.sh scripts/build_dmg.sh

# Build Universal (arm64 + x86_64) Release bundle and launch
./scripts/build_and_run.sh

# Run unit tests & snapshot suite
swift test

# Optional: package Universal .dmg
./scripts/build_dmg.sh
```

> On first launch without a saved password, the popover opens so you can enter your `192.168.0.1` admin password (saved locally with `0600` permissions at `~/Library/Application Support/PocketPulse/.nc03_auth_token`). Subsequent launches stay quietly in the menu bar.

### iOS & iPhone Duo

```bash
# Regenerate Xcode project for direct device / wireless installation
cd ios && xcodegen generate && open PocketPulseIOS.xcodeproj

# Or build an unsigned arm64 .ipa for AltStore / SideStore / Feather / Sideloadly
cd .. && ./scripts/build_ipa.sh
```

---

## FAQ

### Why is there no SMS inbox feature?
Hardware and firmware inspection of the Japanese WiMAX channel **HYBRID Wi-Fi 5G NC03 (`NC03_8.00.46`)** confirms that `<sms>` is omitted from `config.xml`, no GoAhead/MGDB SMS endpoints exist, and USB enumerates strictly as `CDC-ECM` (no ADB or AT serial port). SMS cannot be read or sent from software without custom firmware.

### Where did the raw MGDB Probe Inspector go?
To keep the main interface uncluttered, raw MGDB diagnostics are tucked away behind:
- **macOS**: Hold **`Option (⌥)` and right-click the menu bar icon** → *Copy MGDB Diagnostics*.
- **iOS**: *Settings → Developer Diagnostics → Copy Raw MGDB Diagnostics*.

### Wi-Fi disappeared after enabling ECO mode — how do I recover?
Connect via USB-C and tap **Controls → Link & Power → Force Enable Wi-Fi** to restore the 5GHz AP without a factory reset.

---

## License

MIT License — see [LICENSE](./LICENSE). Issues and PRs are welcome.
