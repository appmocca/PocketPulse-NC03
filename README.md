<div align="center">
  <br>
  <a href="https://github.com/appmocca/PocketPulse-NC03"><img src="./docs/AppIcon.png" alt="PocketPulse App Icon" width="136"></a>
  <br>
  <h1>PocketPulse-NC03</h1>
  <p>面向 <strong>HYBRID Wi-Fi 5G NC03</strong> 随身 Wi-Fi 的极简原生 macOS 菜单栏 &amp; iOS（含 iPhone Duo 折叠适配）监控与硬件控制中心</p>
  <p>遵循 <strong>Less is More</strong> 设计哲学 · 系统自适应 <strong>Liquid Glass</strong> · 底层绑定物理网卡绕过代理 · 离线零功耗休眠</p>
  <p><strong>简体中文</strong> · <a href="./README_EN.md">English Documentation</a> · <a href="https://github.com/appmocca/PocketPulse-NC03/releases/latest">下载 DMG / IPA</a> · <a href="https://github.com/appmocca/PocketPulse-NC03/issues">提交 Issue</a> · <a href="https://github.com/appmocca/PocketPulse-NC03/pulls">发起 PR</a></p>
  <p>
    <a href="https://github.com/appmocca/PocketPulse-NC03"><img alt="Version" src="https://img.shields.io/badge/Version-v2.0.0-0EA5E9?style=flat-square"></a>
    <a href="https://github.com/appmocca/PocketPulse-NC03"><img alt="Platform" src="https://img.shields.io/badge/macOS-14%2B%20%7C%20iOS%2017%2B%20%26%20iPhone%20Duo-111827?style=flat-square&logo=apple"></a>
    <a href="https://github.com/appmocca/PocketPulse-NC03"><img alt="Swift" src="https://img.shields.io/badge/Swift-6%20%2F%20SwiftUI-F05138?style=flat-square&logo=swift&logoColor=white"></a>
    <a href="./LICENSE"><img alt="License" src="https://img.shields.io/badge/License-MIT-blue?style=flat-square"></a>
  </p>
</div>

---

> [!TIP]
> **Shadowrocket / Clash / Surge 共存直连**：底层请求、第二跳 5G 基站延迟探测与公网出口 IP 查询均通过 Darwin BSD Socket + `IP_BOUND_IF` 绑定 `192.168.0.x` 物理/USB 网卡（并设置 `SO_NOSIGPIPE` 与 `Connection: close`），**全程开着 TUN 代理也能直连 `192.168.0.1` 并消除 GoAhead `HTTP 408` 卡死与断连闪退**。

> [!NOTE]
> **USB-C 直连稳定建议（macOS 26 / 27）**：使用 USB-C 线直连 Mac（`AppleUserECM`）时，建议使用支持 **USB 3.0（5 Gbps）** 的全功能数据线，避免部分劣质 USB 2.0 线材出现 RX 停流。

## v2.0.0 核心设计理念：Less is More

v2.0 是一次面向日常安静常驻的彻底重构——**砍掉所有低频炫技与开发调试杂项**，聚焦最关键的蜂窝数据、隐藏锁频与无感守护：

- **极端精简架构与界面**：
  - 主看板收敛为极简 **三段式 Bento**（顶栏态 + 波形/链路合一卡 + 今日/本月流量卡），底栏仅保留 **3 个高频键**（频段与控制 / 一键换 IP / 设置）；
  - 硬件控制中心从 4 页精简为 **2 页**（`蜂窝与锁频` / `连接与电源`），底层版本/WAN/脱敏 ICCID/IMEI 收进默认折叠项；
  - 全局 **零 Unicode Emoji**（统一 SF Symbols），单一自动跟随 macOS / iOS 深浅色外观的原生 **Liquid Glass**；
  - macOS 纯状态栏常驻（`LSUIElement = YES`，不占 Dock、启动不抢焦点），支持图钉固定面板；移除仿真假波形、多皮肤切换、31 格无日期热力图、晒图导出与常驻探针页（底层 MGDB 诊断数据可通过 macOS **按住 `Option (⌥)` 右键菜单** 或 iOS **设置 → 开发者诊断** 一键复制）。
- **离线 `0%` CPU 零功耗休眠**：
  - 通过 `NWPathMonitor` 监听网络变化：无 `192.168.0.x` 网段或连续 3 次探测非 NC03 网关时，立即销毁定时器并停止一切网络轮询与图标重绘；
  - 新增 `StatusBarRenderSignature` 位图脏检查缓存，离线图标缩短为 `38pt / 52pt` `OFF`（并支持 **未连接时自动隐藏状态栏图标**）。
- **无感自动化守护（零界面负担）**：
  - **高温 / 低电 / 流量临界系统通知**（`NotificationGuardian`）：支持 `≥48°C / ≤43°C` 高温回滞、`≤15% / ≥25%` 低电回滞、月度流量 `85% / 95%` 同月去重提醒；
  - **USB-C 桌面自动限充**：检测到直连 USB-C 充电时，单次会话自动开启电池寿命保护，防长期插电鼓包；
  - **macOS 原生开机自启**：基于 `SMAppService.mainApp`，无需额外 Helper。
- **核心可靠性加固**：
  - 修复 `SO_NOSIGPIPE` 静默闪退、第二跳基站延迟与公网出口 IP 走代理失真、RFC 1918 `172.16.0.0/12` CGNAT 误判、32 位网卡计数器 4 GiB 溢出断崖、轮询重入并发，以及 `ConfigStore` 原子 `0600` 凭据存储与清空。
- **解锁 NC03 全部实用隐藏功能**：
  - 开放隐藏的 `mnet_band_lock_list` **5G NR / 4G LTE 锁频段**与 **「仅 5G / 自动 / 仅 4G」** 三档开关；
  - **周边最优频段信号扫描**：自动按运营商探测候选频段（如 `N28 / N41 / N79`），按实测 `RSRP / SINR` 排序推荐最优频段并一键锁定，中止自动回滚原锁频；
  - **ECO 失联免重置救回 5GHz Wi-Fi**、**Surge 旁路由接管**（DHCP 服务器开关 + 蜂窝 IPv6 双栈开关）、IP 透传桥接、一键重拨换 IP、远程重启/安全关机。
- **双端共享内核 + `iPhone Duo` 折叠适配**：
  - macOS 与 iOS 共享同一套 `Sources/PocketPulse/Core` 与 `Models`；iOS 版完整保留 `iPhone Duo` `UIHingeInteraction` 三态适配（合盖 3-Tab 单屏 / 半折悬停桌面 HUD / 展开双栏控制台）。

---

## 界面预览（v2.0.0 · 2x Retina 实拍）

### 主看板：深色 / 浅色自适应 · 预警态 · 零功耗休眠态

<div align="center">
  <table>
    <tr>
      <td align="center" width="50%">
        <img src="./docs/zh_dashboard.png" alt="深色模式主看板" width="340">
        <br><sub><b>深色模式：整机波形 · 双跳延迟 · 流量套餐进度</b></sub>
      </td>
      <td align="center" width="50%">
        <img src="./docs/zh_dashboard_light.png" alt="浅色模式主看板" width="340">
        <br><sub><b>浅色模式：自动跟随 macOS 外观的 Porcelain 液态玻璃</b></sub>
      </td>
    </tr>
    <tr>
      <td align="center" width="50%">
        <img src="./docs/zh_thermal_warning.png" alt="高温低电流量预警态" width="340">
        <br><sub><b>异常按需浮现：48°C 高温胶囊 · 14% 低电 · 92% 琥珀预警</b></sub>
      </td>
      <td align="center" width="50%">
        <img src="./docs/zh_offline_standby.png" alt="离线零功耗休眠态" width="340">
        <br><sub><b>离线待命：NWPathMonitor 驱动 · 0% CPU 零功耗休眠</b></sub>
      </td>
    </tr>
  </table>
</div>

### 硬件控制中心（2 页精简） · 偏好设置 · 英文界面

<div align="center">
  <table>
    <tr>
      <td align="center" width="50%">
        <img src="./docs/zh_control_cellular.png" alt="蜂窝与锁频控制" width="420">
        <br><sub><b>Tab 1 蜂窝与锁频：隐藏 5G/4G 锁频 · 实测信号排行与一键锁定</b></sub>
      </td>
      <td align="center" width="50%">
        <img src="./docs/zh_control_link_power.png" alt="连接与电源控制" width="420">
        <br><sub><b>Tab 2 连接与电源：电池限充 · Wi-Fi 救援 · Surge DHCP/IPv6</b></sub>
      </td>
    </tr>
    <tr>
      <td align="center" width="50%">
        <img src="./docs/zh_settings.png" alt="偏好设置" width="380">
        <br><sub><b>偏好设置：开机自启 · 离线隐身 · 自动限充 · 高温/流量提醒</b></sub>
      </td>
      <td align="center" width="50%">
        <img src="./docs/en_dashboard.png" alt="英文界面主看板" width="340">
        <br><sub><b>中/英双语：实时切换，零文案截断</b></sub>
      </td>
    </tr>
  </table>
</div>

### 顶部菜单栏全密度矩阵（深 / 浅色菜单栏）

<div align="center">
  <img src="./docs/menubar_densities.png" alt="菜单栏全密度矩阵" width="680">
  <br><sub><b>48pt 超窄紧凑 · 82pt 标准双行 · 108pt 实时波形 · 38pt/52pt 精简离线 OFF</b></sub>
</div>

---

## 快速开始

### macOS 版源码编译与启动（v2.0.0 Universal）

- **环境要求**：macOS 14.0+（推荐 macOS 26 / 27 体验完整原生 Liquid Glass）+ Xcode Command Line Tools + HYBRID Wi-Fi 5G NC03（`NC03_8.00.46`）

```bash
git clone https://github.com/appmocca/PocketPulse-NC03.git
cd PocketPulse-NC03
chmod +x scripts/build_and_run.sh scripts/build_dmg.sh

# 编译 Universal (arm64 + x86_64) Release、生成 AppIcon 并启动
./scripts/build_and_run.sh

# 运行单元测试（含核心逻辑校验）
swift test

# （可选）打包 Universal .dmg 安装镜像
./scripts/build_dmg.sh
```

> 首次启动若未配置密码会自动弹出面板供输入 `192.168.0.1` 管理密码（以 `0600` 权限仅保存在本地 `~/Library/Application Support/PocketPulse/.nc03_auth_token`）。此后日常启动静默常驻顶部菜单栏。

### iOS & iPhone Duo 版构建与无线安装

```bash
# 重新生成 Xcode 工程并用 Xcode 打开真机签名安装（支持 Wi-Fi 无线调试）
cd ios && xcodegen generate && open PocketPulseIOS.xcodeproj

# 或打包未签名通用 arm64 .ipa（供 AltStore / SideStore / Feather / Sideloadly 自签）
cd .. && ./scripts/build_ipa.sh
```

> iOS 原生支持 `iPhone Duo`（`UIHingeInteraction`）合盖 3-Tab、半折桌面 HUD 与展开双栏控制台三种形态，并与 macOS 共享同一套绕过 Shadowrocket / Stash TUN 的网络层。

---

## 常见问题（FAQ）

### Q1：Mac 开着 Shadowrocket / Clash / Surge 时如何直连 `192.168.0.1` 并测真实基站延迟？
[NC03Client.swift](./Sources/PocketPulse/Core/NC03Client.swift) 与 [SystemTelemetry.swift](./Sources/PocketPulse/Core/SystemTelemetry.swift) 使用 `Darwin.socket` + `SO_NOSIGPIPE` + `IP_BOUND_IF` 自动绑定本机 `192.168.0.x` 物理/USB 接口并绕过 `utun*`，不仅管理接口不走代理，第二跳 5G 基站延迟（`223.5.5.5:443` / `1.1.1.1:443`）与公网出口 IP 探测同样直连蜂窝链路，杜绝显示机场节点延迟或代理 IP。

### Q2：为什么没有做 SIM 卡短信（SMS）代收功能？
经实机逆向与日版运营商规格核验，日本 WiMAX 渠道版 **NC03（`NC03_8.00.46`）** 定位为纯数据终端：固件 `config.xml` 直接裁掉了 `<sms>` 模块，GoAhead HTTP 层与 MGDB 均无短信接口，USB 也仅枚举 `CDC-ECM` 网卡（无 ADB / AT 串口）。在不刷改版固件的前提下，应用层无法收发短信。

### Q3：底层 MGDB 探针去哪了？
为保持主界面极致清爽，常驻「底层探针」页已移除：
- **macOS**：按住 **`Option (⌥)` 键右键点击菜单栏图标** → 点击「复制底层 MGDB 诊断数据」；
- **iOS**：「设置」→「开发者诊断」→「复制底层 MGDB 诊断数据」。

### Q4：ECO 省电误关 Wi-Fi 导致热点搜不到怎么办？
插上 USB-C 数据线直连 Mac，打开「频段与控制 → 连接与电源 → **强制开启 Wi-Fi**」，无需恢复出厂即可重新拉起 5GHz 热点。

---

## 开源许可

本项目采用 [MIT License](./LICENSE) 开源，欢迎提 Issue 或 PR 共同维护与适配更多机型。
