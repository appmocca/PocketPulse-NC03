import SwiftUI
import AppKit
import Network

@MainActor
public final class DashboardViewModel: ObservableObject {
    @Published public var snapshot = NC03Snapshot()
    @Published public var linkMedium: PhysicalLinkMedium = .standby
    @Published public var speedHistory: [SpeedSample] = (0..<60).map { i in
        SpeedSample(id: i, timestamp: Date().addingTimeInterval(Double(i - 60)), downloadBps: 0, uploadBps: 0)
    }
    @Published public var currentDownloadBps: Double = 0
    @Published public var currentUploadBps: Double = 0
    @Published public var peakDownloadBps: Double = 0
    @Published public var sessionFallbackBytes: UInt64 = 0
    @Published public var localIP: String = "-"
    @Published public var activeInterfaceName: String = "en0"
    @Published public var lanLatencyMs: Double? = nil
    @Published public var wanLatencyMs: Double? = nil
    @Published public var publicIP = PublicIPInfo()

    @Published public var appLanguage: AppLanguage = .system {
        didSet {
            if isLiveInstance {
                UserDefaults.standard.set(appLanguage.rawValue, forKey: "appLanguage")
            }
            L10n.current = appLanguage
            onStatusBarNeedsRedraw?()
        }
    }

    @Published public var densityMode: MenuBarDensityMode = .compact {
        didSet {
            if isLiveInstance {
                UserDefaults.standard.set(densityMode.rawValue, forKey: "densityMode")
            }
            onStatusBarNeedsRedraw?()
        }
    }

    @Published public var autoHideWhenOffline: Bool = false {
        didSet {
            if isLiveInstance {
                UserDefaults.standard.set(autoHideWhenOffline, forKey: "autoHideWhenOffline")
            }
            onStatusBarNeedsRedraw?()
        }
    }

    @Published public var autoSafeChargeOnUSB: Bool = true {
        didSet {
            if isLiveInstance {
                UserDefaults.standard.set(autoSafeChargeOnUSB, forKey: "autoSafeChargeOnUSB")
            }
        }
    }

    @Published public var enableHealthNotifications: Bool = true {
        didSet {
            if isLiveInstance {
                UserDefaults.standard.set(enableHealthNotifications, forKey: "enableHealthNotifications")
            }
        }
    }

    @Published public var monthlyQuotaGB: Int = 0 {
        didSet {
            if isLiveInstance {
                UserDefaults.standard.set(monthlyQuotaGB, forKey: "monthlyQuotaGB")
            }
        }
    }

    @Published public var launchAtLogin: Bool = false {
        didSet {
            guard isLiveInstance, !isRevertingLaunchAtLogin else { return }
            do {
                try LaunchAtLoginManager.setEnabled(launchAtLogin)
            } catch {
                isRevertingLaunchAtLogin = true
                launchAtLogin = oldValue
                isRevertingLaunchAtLogin = false
                showToast(t("开机自启设置失败: \(error.localizedDescription)", "Launch at login failed: \(error.localizedDescription)"))
            }
        }
    }

    @Published public var isPopoverPinned: Bool = false {
        didSet {
            onPinStateChanged?(isPopoverPinned)
        }
    }

    @Published public var isStandbySleeping: Bool = false
    @Published public var toastMessage: String? = nil
    @Published public var isPanelVisible: Bool = false
    @Published public var isRedialing: Bool = false
    @Published public var activeControlTaskTitle: String? = nil
    @Published public var bandScanResults: [BandScanResult] = []
    @Published public var isScanningBands: Bool = false
    @Published public var bandScanProgressText: String? = nil

    public var isControlBusy: Bool { activeControlTaskTitle != nil }

    public var onStatusBarNeedsRedraw: (() -> Void)?
    public var onPinStateChanged: ((Bool) -> Void)?
    public private(set) var savedPassword: String = ""
    public private(set) var isLiveInstance: Bool = false

    private let nc03Client = NC03Client(gatewayHost: "192.168.0.1")
    private let systemTelemetry = SystemTelemetry()
    private let notificationGuardian = NotificationGuardian()

    private var pathMonitor: NWPathMonitor?
    private var pathDebounceTask: Task<Void, Never>?
    private var bandScanTask: Task<Void, Never>?
    private var speedTimer: Timer?

    private var tickCounter: Int = 0
    private var pollCount: Int = 0
    private var nextSampleID: Int = 59
    private var isPollingRouter: Bool = false
    private var consecutiveGatewayFailures: Int = 0
    private var didAutoTriggerSafeChargeThisSession: Bool = false
    private var isRevertingLaunchAtLogin: Bool = false

    private var lastPublicIPFetchDate: Date?
    private var lastRouterRxBytes: UInt64? = nil
    private var lastRouterTxBytes: UInt64? = nil
    private var lastRouterBytesTime: TimeInterval? = nil
    private var routerDownloadBps: Double = 0
    private var routerUploadBps: Double = 0
    private var routerSpeedValidUntil: TimeInterval = 0
    private var smoothedRouterDownBps: Double = 0
    private var smoothedRouterUpBps: Double = 0
    private var lastRouterDeltaTime: TimeInterval = 0
    private var hasRouterFlushAnchor: Bool = false
    private var lastVerifiedNC03Uptime: TimeInterval = 0

    public var effectiveDayBytes: UInt64 {
        snapshot.routerDayUsedBytes ?? sessionFallbackBytes
    }

    public var effectiveMonthBytes: UInt64 {
        snapshot.routerMonthUsedBytes ?? effectiveDayBytes
    }

    public var monthlyQuotaUsageRatio: Double? {
        monthlyQuotaGB > 0 ? Double(effectiveMonthBytes) / Double(UInt64(monthlyQuotaGB) * 1_073_741_824) : nil
    }

    /// Guarantees at least 1 connected device when this Mac is actively on 192.168.0.x or connected to NC03
    public var effectiveClientCount: Int {
        let count = snapshot.totalClientCount
        if count > 0 { return count }
        if localIP.hasPrefix("192.168.0.") || lanLatencyMs != nil { return 1 }
        return 0
    }

    public func t(_ zh: String, _ en: String) -> String {
        appLanguage.resolvedIsEnglish ? en : zh
    }

    public init(startLoops shouldStartLoops: Bool = true) {
        if shouldStartLoops {
            let defaults = UserDefaults.standard
            if let savedLang = defaults.string(forKey: "appLanguage") ?? defaults.string(forKey: "appLanguage_v16"),
               let lang = AppLanguage(rawValue: savedLang) {
                self.appLanguage = lang
                L10n.current = lang
            } else {
                L10n.current = .system
            }
            if let savedMode = defaults.string(forKey: "densityMode") ?? defaults.string(forKey: "densityMode_v12"),
               let mode = MenuBarDensityMode(rawValue: savedMode) {
                self.densityMode = mode
            }
            if defaults.object(forKey: "autoHideWhenOffline") != nil {
                self.autoHideWhenOffline = defaults.bool(forKey: "autoHideWhenOffline")
            }
            if defaults.object(forKey: "autoSafeChargeOnUSB") != nil {
                self.autoSafeChargeOnUSB = defaults.bool(forKey: "autoSafeChargeOnUSB")
            }
            if defaults.object(forKey: "enableHealthNotifications") != nil {
                self.enableHealthNotifications = defaults.bool(forKey: "enableHealthNotifications")
            }
            if defaults.object(forKey: "monthlyQuotaGB") != nil {
                self.monthlyQuotaGB = max(0, defaults.integer(forKey: "monthlyQuotaGB"))
            }
            self.launchAtLogin = LaunchAtLoginManager.isEnabled
            self.savedPassword = ConfigStore.loadPassword() ?? ""
            self.isLiveInstance = true
            startNetworkMonitoring()
            Task {
                await pollRouterAndLatency(force: true)
                if snapshot.isConnectedToNC03 {
                    await refreshPublicIP(force: true)
                }
            }
        }
    }

    public func updatePassword(_ newPassword: String) {
        let trimmed = newPassword.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            ConfigStore.clearPassword()
            savedPassword = ""
            showToast(t("已清除管理密码", "Admin password cleared"))
            return
        }
        savedPassword = trimmed
        ConfigStore.savePassword(trimmed)
        showToast(t("密码已保存，正在直连同步 NC03...", "Password saved, syncing NC03..."))
        Task { await pollRouterAndLatency(force: true, userInitiated: true) }
    }

    public func forceRefreshNow() async {
        await pollRouterAndLatency(force: true, userInitiated: true)
    }

    public func showToast(_ msg: String) {
        withAnimation { toastMessage = msg }
        Task {
            try? await Task.sleep(nanoseconds: 2_600_000_000)
            if toastMessage == msg {
                withAnimation { toastMessage = nil }
            }
        }
    }

    public func copyMGDBDiagnosticsToClipboard() {
        var lines: [String] = [
            "diagnosticStatus = \(snapshot.diagnosticStatus)",
            "isConnectedToNC03 = \(snapshot.isConnectedToNC03)",
            "isLoggedIn = \(snapshot.isLoggedIn)",
            "linkMedium = \(linkMedium.rawValue)",
            "localIP = \(localIP) (\(activeInterfaceName))"
        ]
        for key in snapshot.rawMGDBPreview.keys.sorted() {
            lines.append("\(key) = \(snapshot.rawMGDBPreview[key] ?? "")")
        }
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(lines.joined(separator: "\n"), forType: .string)
        showToast(t("已复制底层 MGDB 诊断数据", "MGDB diagnostics copied to clipboard"))
    }

    public func switchSTPAMode() async {
        guard snapshot.isLoggedIn else {
            showToast(t("请先在设置中确认 NC03 登录密码", "Please confirm NC03 admin password in Settings"))
            return
        }
        do {
            let ok = try await nc03Client.toggleCommunicationMode(currentRaw: snapshot.rawComMode)
            showToast(ok ? t("已向 NC03 下发 ST/PA 模式切换指令", "ST/PA mode command sent to NC03") : t("切换未生效，请稍后重试", "Switch did not take effect, try again"))
            await pollRouterAndLatency(force: true)
        } catch {
            showToast(t("通信模式切换失败", "Failed to switch ST/PA mode"))
        }
    }

    public func toggleBatterySafeCharge() async {
        let prev = snapshot.batterySafeChargeEnabled
        let targetState = !prev
        if snapshot.isConnectedToNC03 && snapshot.isLoggedIn {
            snapshot.batterySafeChargeEnabled = targetState
        }
        let ok = await runControlAction(
            taskTitle: targetState ? t("正在开启电池寿命保护...", "Enabling battery safe-charge...") : t("正在关闭电池寿命保护...", "Disabling battery safe-charge..."),
            successMsg: targetState ? t("已开启电池寿命保护模式", "Battery safe-charge enabled") : t("已关闭电池寿命保护模式", "Battery safe-charge disabled"),
            failMsg: t("电池保护开关切换失败", "Failed to toggle battery protection")
        ) { try await self.nc03Client.setBatterySafeCharge(enabled: targetState) }
        if !ok { snapshot.batterySafeChargeEnabled = prev }
    }

    @discardableResult
    private func runControlAction(
        taskTitle: String,
        successMsg: String,
        failMsg: String,
        refreshAfter: Bool = true,
        operation: () async throws -> Bool
    ) async -> Bool {
        guard snapshot.isConnectedToNC03 else {
            showToast(t("当前未连接到 NC03 (192.168.0.1)，请重新插拔 USB-C 或连回热点", "Not connected to NC03 (192.168.0.1). Replug USB-C or join Wi-Fi."))
            return false
        }
        guard snapshot.isLoggedIn else {
            showToast(t("尚未登录 NC03，请在「设置」确认管理密码", "Not logged in to NC03. Check admin password in Settings."))
            return false
        }
        guard activeControlTaskTitle == nil && !isScanningBands else {
            showToast(isScanningBands ? t("正在扫描周边频段，请稍候或先停止扫描...", "Band scan in progress, please wait or stop first...") : t("上一条控制指令正在执行，请稍候...", "Previous control command still running..."))
            return false
        }
        activeControlTaskTitle = taskTitle
        defer { activeControlTaskTitle = nil }
        do {
            let ok = try await operation()
            if ok {
                showToast(successMsg)
                if refreshAfter {
                    await pollRouterAndLatency(force: true)
                }
                return true
            } else {
                showToast("\(failMsg)\(t("（指令未生效）", " (not applied)"))")
                return false
            }
        } catch {
            showToast("\(failMsg): \(error.localizedDescription)")
            return false
        }
    }

    public func applyBandLock(lteBands: [String], nr5gBands: [String]) async {
        let count = lteBands.count + nr5gBands.count
        let msg = count == 0
            ? t("已解锁全部 4G/5G 频段", "All 4G/5G bands unlocked")
            : t("已下发频段锁定（共 \(count) 个频段）", "Band lock applied (\(count) band(s))")
        await runControlAction(
            taskTitle: count == 0 ? t("正在解锁全部频段...", "Unlocking all bands...") : t("正在锁定 5G/4G 频段...", "Locking 5G/4G bands..."),
            successMsg: msg,
            failMsg: t("频段锁定下发失败", "Band lock failed")
        ) {
            try await self.nc03Client.setBandLock(lteBands: lteBands, nr5gBands: nr5gBands)
        }
    }

    public func unlockAllBands() async {
        await applyBandLock(lteBands: [], nr5gBands: [])
    }

    public func updateNR5GConfigMode(_ mode: String) async {
        let prev = snapshot.nr5gConfigMode
        if snapshot.isConnectedToNC03 && snapshot.isLoggedIn {
            snapshot.nr5gConfigMode = mode
        }
        let ok = await runControlAction(
            taskTitle: t("正在切换 5G 模式为 \(mode.uppercased())...", "Switching 5G mode to \(mode.uppercased())..."),
            successMsg: t("5G 模式已切换为 \(mode.uppercased())", "5G mode switched to \(mode.uppercased())"),
            failMsg: t("5G 模式切换失败", "5G mode switch failed")
        ) {
            try await self.nc03Client.setNR5GConfigMode(mode)
        }
        if !ok { snapshot.nr5gConfigMode = prev }
    }

    public func updatePreferredNetworkMode(_ acqOrder: String) async {
        let prev = snapshot.acqOrder
        if snapshot.isConnectedToNC03 && snapshot.isLoggedIn {
            snapshot.acqOrder = acqOrder
        }
        let label: String = {
            switch acqOrder.lowercased() {
            case "5g only": return t("仅 5G", "5G Only")
            case "4g only": return t("仅 4G", "4G Only")
            case "auto":    return t("5G/4G 自动", "5G/4G Auto")
            default:        return acqOrder
            }
        }()
        let ok = await runControlAction(
            taskTitle: t("正在切换网络制式为 \(label)...", "Switching network mode to \(label)..."),
            successMsg: t("网络制式已切换为 \(label)", "Network mode set to \(label)"),
            failMsg: t("网络制式切换失败", "Network mode switch failed")
        ) {
            try await self.nc03Client.setPreferredNetworkMode(acqOrder)
        }
        if !ok { snapshot.acqOrder = prev }
    }

    public func redialForNewIP() async {
        guard snapshot.isConnectedToNC03 else {
            showToast(t("当前未连接到 NC03 (192.168.0.1)，请重新插拔 USB-C 或连回热点", "Not connected to NC03 (192.168.0.1). Replug USB-C or join Wi-Fi."))
            return
        }
        guard snapshot.isLoggedIn else {
            showToast(t("尚未登录 NC03，请在「设置」确认管理密码", "Not logged in to NC03. Check admin password in Settings."))
            return
        }
        guard !isRedialing && activeControlTaskTitle == nil else { return }
        isRedialing = true
        activeControlTaskTitle = t("正在断开移动数据重拨换 IP...", "Redialing cellular link for new IP...")
        defer {
            isRedialing = false
            activeControlTaskTitle = nil
        }
        showToast(t("正在断开移动数据重拨换 IP...", "Redialing cellular link for new IP..."))
        do {
            _ = try await nc03Client.setMobileData(enabled: false)
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            let ok = try await nc03Client.setMobileData(enabled: true)
            showToast(ok ? t("重拨成功，正在刷新公网出口 IP...", "Redialed, refreshing public exit IP...") : t("重拨恢复指令未确认，请检查状态", "Redial recovery unconfirmed, check status"))
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            await pollRouterAndLatency(force: true)
            await refreshPublicIP(force: true)
        } catch {
            showToast(t("断网重拨失败: \(error.localizedDescription)", "Redial failed: \(error.localizedDescription)"))
        }
    }

    public func toggleMobileData(_ enabled: Bool) async {
        let prev = snapshot.mobileDataEnabled
        if snapshot.isConnectedToNC03 && snapshot.isLoggedIn {
            snapshot.mobileDataEnabled = enabled
        }
        let ok = await runControlAction(
            taskTitle: enabled ? t("正在开启移动数据...", "Enabling mobile data...") : t("正在关闭移动数据...", "Disabling mobile data..."),
            successMsg: enabled ? t("移动数据已开启", "Mobile data enabled") : t("移动数据已关闭", "Mobile data disabled"),
            failMsg: t("移动数据开关失败", "Mobile data toggle failed")
        ) { try await self.nc03Client.setMobileData(enabled: enabled) }
        if !ok { snapshot.mobileDataEnabled = prev }
    }

    public func toggleDataRoaming(_ enabled: Bool) async {
        let prev = snapshot.dataRoamingEnabled
        if snapshot.isConnectedToNC03 && snapshot.isLoggedIn {
            snapshot.dataRoamingEnabled = enabled
        }
        let ok = await runControlAction(
            taskTitle: enabled ? t("正在开启数据漫游...", "Enabling data roaming...") : t("正在关闭数据漫游...", "Disabling data roaming..."),
            successMsg: enabled ? t("数据漫游已开启", "Data roaming enabled") : t("数据漫游已关闭", "Data roaming disabled"),
            failMsg: t("数据漫游开关失败", "Data roaming toggle failed")
        ) { try await self.nc03Client.setDataRoaming(enabled: enabled) }
        if !ok { snapshot.dataRoamingEnabled = prev }
    }

    public func rebootRouter() async {
        await runControlAction(
            taskTitle: t("正在发送远程软重启指令...", "Sending reboot command..."),
            successMsg: t("重启指令已发送，NC03 将在约 30 秒后恢复连接", "Reboot command sent; NC03 will reconnect in ~30s"),
            failMsg: t("远程重启失败", "Reboot failed"),
            refreshAfter: false
        ) { try await self.nc03Client.rebootDevice() }
    }

    public func shutdownRouter() async {
        await runControlAction(
            taskTitle: t("正在发送远程关机指令...", "Sending power-off command..."),
            successMsg: t("关机指令已发送，NC03 即将关闭电源", "Power-off command sent; NC03 is shutting down"),
            failMsg: t("远程关机失败", "Shutdown failed"),
            refreshAfter: false
        ) { try await self.nc03Client.shutdownDevice() }
    }

    public func updatePowerSavingMode(_ mode: String) async {
        let prev = snapshot.powerSavingMode
        if snapshot.isConnectedToNC03 && snapshot.isLoggedIn {
            snapshot.powerSavingMode = mode
        }
        let ok = await runControlAction(
            taskTitle: mode == "eco" ? t("正在切换 ECO 省电模式...", "Switching to ECO mode...") : t("正在恢复标准性能模式...", "Restoring Normal power mode..."),
            successMsg: mode == "eco" ? t("已切换为 ECO 省电模式", "Switched to ECO mode") : t("已切换为标准性能模式", "Switched to Normal mode"),
            failMsg: t("电源策略切换失败", "Power mode change failed")
        ) { try await self.nc03Client.setPowerSavingMode(mode) }
        if !ok { snapshot.powerSavingMode = prev }
    }

    public func updateAutoSleep(_ timer: String) async {
        let prev = snapshot.autoSleepTimer
        if snapshot.isConnectedToNC03 && snapshot.isLoggedIn {
            snapshot.autoSleepTimer = timer
        }
        let ok = await runControlAction(
            taskTitle: timer == "0" ? t("正在关闭自动休眠...", "Disabling auto sleep...") : t("正在设置自动休眠为 \(timer)...", "Setting auto sleep to \(timer)..."),
            successMsg: timer == "0" ? t("已关闭无连接自动休眠", "Auto sleep disabled") : t("自动休眠已设为 \(timer)", "Auto sleep set to \(timer)"),
            failMsg: t("自动休眠设置失败", "Auto sleep update failed")
        ) { try await self.nc03Client.setAutoSleep(timer: timer) }
        if !ok { snapshot.autoSleepTimer = prev }
    }

    public func toggleACAutoStart(_ enabled: Bool) async {
        let prev = snapshot.acAutoStartEnabled
        if snapshot.isConnectedToNC03 && snapshot.isLoggedIn {
            snapshot.acAutoStartEnabled = enabled
        }
        let ok = await runControlAction(
            taskTitle: enabled ? t("正在开启插电自动开机...", "Enabling auto power-on...") : t("正在关闭插电自动开机...", "Disabling auto power-on..."),
            successMsg: enabled ? t("已开启插电自动开机", "Auto power-on enabled") : t("已关闭插电自动开机", "Auto power-on disabled"),
            failMsg: t("插电自动开机设置失败", "Auto power-on update failed")
        ) { try await self.nc03Client.setACAutoStart(enabled: enabled) }
        if !ok { snapshot.acAutoStartEnabled = prev }
    }

    public func updateWifiTxPower(_ level: String) async {
        let prev = snapshot.wifiTxPowerLevel
        if snapshot.isConnectedToNC03 && snapshot.isLoggedIn {
            snapshot.wifiTxPowerLevel = level
        }
        let ok = await runControlAction(
            taskTitle: t("正在调整 Wi-Fi 发射功率...", "Updating Wi-Fi TX power..."),
            successMsg: t("Wi-Fi 发射功率已更新", "Wi-Fi TX power updated"),
            failMsg: t("Wi-Fi 发射功率设置失败", "Wi-Fi TX power update failed")
        ) { try await self.nc03Client.setWifiTxPower(level: level) }
        if !ok { snapshot.wifiTxPowerLevel = prev }
    }

    public func toggleWifiTotalSwitch(_ enabled: Bool) async {
        await runControlAction(
            taskTitle: enabled ? t("正在开启 Wi-Fi 无线广播...", "Enabling Wi-Fi radio...") : t("正在关闭 Wi-Fi 无线广播...", "Disabling Wi-Fi radio..."),
            successMsg: enabled ? t("Wi-Fi 无线广播已开启", "Wi-Fi radio enabled") : t("Wi-Fi 无线广播已关闭（USB-C 有线仍可用）", "Wi-Fi radio disabled (USB-C still active)"),
            failMsg: t("Wi-Fi 总开关设置失败", "Wi-Fi switch failed")
        ) { try await self.nc03Client.setWifiTotalSwitch(enabled: enabled) }
    }

    public func recoverWifiNow() async {
        let ssid = snapshot.rawMGDBPreview["wifi_ssid_0"] ?? "Zero"
        await runControlAction(
            taskTitle: t("正在退出 ECO 并强制重启 5GHz Wi-Fi...", "Exiting ECO & restarting 5GHz Wi-Fi..."),
            successMsg: t("已下发退出 ECO 并重启 5GHz Wi-Fi 指令，请稍候 5 秒搜索热点", "ECO exited & 5GHz AP recovery sent; check Wi-Fi in ~5s"),
            failMsg: t("Wi-Fi 强制恢复失败", "Wi-Fi recovery failed")
        ) { try await self.nc03Client.forceRecoverWifi(ssid: ssid) }
    }

    public func toggleUSBTethering(_ enabled: Bool) async {
        let prev = snapshot.usbTetheringEnabled
        if snapshot.isConnectedToNC03 && snapshot.isLoggedIn {
            snapshot.usbTetheringEnabled = enabled
        }
        let ok = await runControlAction(
            taskTitle: enabled ? t("正在开启 USB-C 共享...", "Enabling USB-C tethering...") : t("正在关闭 USB-C 共享...", "Disabling USB-C tethering..."),
            successMsg: enabled ? t("USB-C 有线网络共享已开启", "USB-C tethering enabled") : t("USB-C 有线网络共享已关闭", "USB-C tethering disabled"),
            failMsg: t("USB 共享设置失败", "USB tethering toggle failed")
        ) { try await self.nc03Client.setUSBTethering(enabled: enabled) }
        if !ok { snapshot.usbTetheringEnabled = prev }
    }

    public func applyIPPassthrough(enabled: Bool, lanType: String) async {
        await runControlAction(
            taskTitle: t("正在配置 IP 透传并准备重启...", "Configuring IP passthrough & reboot..."),
            successMsg: enabled
                ? t("已开启 IP 透传（\(lanType)），NC03 将重启生效", "IP passthrough enabled (\(lanType)); NC03 rebooting")
                : t("已关闭 IP 透传，NC03 将重启恢复路由模式", "IP passthrough disabled; rebooting to NAT mode"),
            failMsg: t("IP 透传设置失败", "IP passthrough update failed"),
            refreshAfter: false
        ) { try await self.nc03Client.setIPPassthrough(enabled: enabled, lanType: lanType) }
    }

    public func setDHCPServerEnabled(_ enabled: Bool) async {
        let prev = snapshot.dhcpServerEnabled
        if snapshot.isConnectedToNC03 && snapshot.isLoggedIn {
            snapshot.dhcpServerEnabled = enabled
        }
        let ok = await runControlAction(
            taskTitle: enabled
                ? t("正在开启 DHCP 服务器并重启 NC03...", "Enabling DHCP server & rebooting NC03...")
                : t("正在关闭 DHCP 服务器并重启 NC03...", "Disabling DHCP server & rebooting NC03..."),
            successMsg: enabled
                ? t("已开启 NC03 DHCP 服务器，设备正在重启", "NC03 DHCP server enabled; rebooting")
                : t("已关闭 NC03 DHCP 服务器，设备正在重启（重启后可由 Surge / 旁路由接管 DHCP）", "NC03 DHCP server disabled; rebooting for Surge / side-router takeover"),
            failMsg: t("DHCP 服务器设置失败", "DHCP server update failed"),
            refreshAfter: false
        ) { try await self.nc03Client.setDHCPServerEnabled(enabled) }
        if !ok {
            snapshot.dhcpServerEnabled = prev
        }
    }

    public func setIPv6Enabled(_ enabled: Bool) async {
        let prevEnabled = snapshot.ipv6Enabled
        let prevType = snapshot.activeProfileIPType
        if snapshot.isConnectedToNC03 && snapshot.isLoggedIn {
            snapshot.ipv6Enabled = enabled
            snapshot.activeProfileIPType = enabled ? "ipv4v6" : "ipv4"
        }
        let ok = await runControlAction(
            taskTitle: enabled
                ? t("正在开启 IPv4/IPv6 双栈...", "Enabling IPv4/IPv6 dual-stack...")
                : t("正在关闭 IPv6（切换为仅 IPv4）...", "Disabling IPv6 (switching to IPv4-only)..."),
            successMsg: enabled
                ? t("已开启 IPv4/IPv6 双栈（基带将短时重连）", "IPv4/IPv6 dual-stack enabled (brief redial)")
                : t("已关闭 IPv6（切换为仅 IPv4，防止绕过 Surge）", "IPv6 disabled (IPv4-only to prevent Surge bypass)"),
            failMsg: t("IPv6 设置失败", "IPv6 update failed")
        ) { try await self.nc03Client.setIPv6Enabled(enabled) }
        if !ok {
            snapshot.ipv6Enabled = prevEnabled
            snapshot.activeProfileIPType = prevType
        }
    }

    public func suggestedCandidateBands(is5G: Bool) -> [String] {
        let imsi = snapshot.simIMSI.trimmingCharacters(in: .whitespacesAndNewlines)
        let opUpper = (snapshot.operatorName + " " + snapshot.simSPN).uppercased()

        let preferred: [String]
        if imsi.hasPrefix("46000") || imsi.hasPrefix("46002") || imsi.hasPrefix("46004") || imsi.hasPrefix("46007") || imsi.hasPrefix("46008")
            || opUpper.contains("移动") || opUpper.contains("CMCC") {
            preferred = is5G ? ["N28", "N41", "N79"] : ["B3", "B8", "B38", "B41"]
        } else if imsi.hasPrefix("46001") || imsi.hasPrefix("46003") || imsi.hasPrefix("46005") || imsi.hasPrefix("46006") || imsi.hasPrefix("46009") || imsi.hasPrefix("46011")
            || opUpper.contains("联通") || opUpper.contains("电信") || opUpper.contains("CUCC") || opUpper.contains("CTCC") {
            preferred = is5G ? ["N1", "N28", "N78"] : ["B1", "B3", "B5", "B8"]
        } else if imsi.hasPrefix("46015") || opUpper.contains("广电") {
            preferred = is5G ? ["N28", "N41", "N79"] : ["B3", "B8", "B38", "B41"]
        } else {
            preferred = is5G ? ["N1", "N3", "N28", "N41", "N77", "N78", "N79"] : ["B1", "B3", "B5", "B8", "B28", "B38", "B41"]
        }

        let available = is5G ? snapshot.availableNR5GBands : snapshot.availableLTEBands
        guard !available.isEmpty else { return preferred }
        let availSet = Set(available)
        let filtered = preferred.filter { availSet.contains($0) }
        return filtered.isEmpty ? Array(available.prefix(5)) : filtered
    }

    public func startBandScan(scan5G: Bool) {
        guard snapshot.isConnectedToNC03 else {
            showToast(t("当前未连接到 NC03 (192.168.0.1)", "Not connected to NC03 (192.168.0.1)"))
            return
        }
        guard snapshot.isLoggedIn else {
            showToast(t("尚未登录 NC03，请在「设置」确认管理密码", "Not logged in to NC03. Check admin password in Settings."))
            return
        }
        guard !isControlBusy && !isScanningBands else { return }

        let candidates = suggestedCandidateBands(is5G: scan5G)
        guard !candidates.isEmpty else {
            showToast(t("未检测到可探测的\(scan5G ? " 5G" : " 4G") 频段列表", "No scannable \(scan5G ? "5G" : "4G") bands detected"))
            return
        }

        let prevLTE = snapshot.lockedLTEBands
        let prevNR = snapshot.lockedNR5GBands

        var orderedCandidates = candidates
        var alreadyLockedFirst = false
        if scan5G, prevLTE.isEmpty, prevNR.count == 1, let curIdx = orderedCandidates.firstIndex(of: prevNR[0]) {
            let first = orderedCandidates.remove(at: curIdx)
            orderedCandidates.insert(first, at: 0)
            alreadyLockedFirst = true
        } else if !scan5G, prevNR.isEmpty, prevLTE.count == 1, let curIdx = orderedCandidates.firstIndex(of: prevLTE[0]) {
            let first = orderedCandidates.remove(at: curIdx)
            orderedCandidates.insert(first, at: 0)
            alreadyLockedFirst = true
        }

        isScanningBands = true
        bandScanResults = []
        bandScanProgressText = t(
            "准备扫描 \(orderedCandidates.count) 个\(scan5G ? "5G" : "4G")频段...",
            "Preparing to scan \(orderedCandidates.count) \(scan5G ? "5G" : "4G") bands..."
        )

        bandScanTask = Task { [weak self] in
            guard let self else { return }
            var results: [BandScanResult] = []
            var encounteredError: String? = nil

            for (idx, band) in orderedCandidates.enumerated() {
                if Task.isCancelled { break }
                let skipLockSwitch = (idx == 0 && alreadyLockedFirst)

                if !skipLockSwitch {
                    self.bandScanProgressText = self.t(
                        "正在切至 \(band) (\(idx + 1)/\(orderedCandidates.count)) · 等待基带重新驻留...",
                        "Switching to \(band) (\(idx + 1)/\(orderedCandidates.count)) · waiting for modem..."
                    )
                    do {
                        _ = try await self.nc03Client.setBandLock(
                            lteBands: scan5G ? [] : [band],
                            nr5gBands: scan5G ? [band] : []
                        )
                    } catch {
                        encounteredError = error.localizedDescription
                        break
                    }
                    try? await Task.sleep(nanoseconds: 3_500_000_000)
                    if Task.isCancelled { break }
                } else {
                    self.bandScanProgressText = self.t(
                        "正在采样当前已锁频段 \(band) (1/\(orderedCandidates.count))...",
                        "Sampling current band \(band) (1/\(orderedCandidates.count))..."
                    )
                }

                let maxPolls = skipLockSwitch ? 2 : 10
                let pollIntervalNs: UInt64 = skipLockSwitch ? 800_000_000 : 1_000_000_000
                var validSamples: [(rsrp: Int, rsrq: Double?, sinr: Double?, sigLevel: Int, sysmode: String)] = []

                for attempt in 0..<maxPolls {
                    if Task.isCancelled { break }
                    if let m = try? await self.nc03Client.probeRadioMetrics() {
                        let sysLower = m.sysmode.lowercased()
                        let modeMatched = scan5G
                            ? (sysLower.contains("nr") || sysLower.contains("5g"))
                            : (sysLower.contains("lte") || sysLower.contains("4g"))
                        let isOnline = (m.dialStatus.lowercased() == "connected" || m.sigLevel > 0)
                        if modeMatched && isOnline, let rsrp = m.rsrp {
                            validSamples.append((rsrp, m.rsrq, m.sinr, m.sigLevel, m.sysmode))
                            self.bandScanProgressText = self.t(
                                "已驻留 \(band) (\(idx + 1)/\(orderedCandidates.count)) · 采样 RSRP/SINR...",
                                "Locked \(band) (\(idx + 1)/\(orderedCandidates.count)) · sampling RSRP/SINR..."
                            )
                            let sinrCount = validSamples.filter { $0.sinr != nil }.count
                            if (validSamples.count >= 2 && sinrCount >= 1) || validSamples.count >= 3 {
                                break
                            }
                        }
                    }
                    if attempt + 1 < maxPolls {
                        try? await Task.sleep(nanoseconds: pollIntervalNs)
                    }
                }

                let isCovered = !validSamples.isEmpty
                let avgRSRP: Int? = isCovered
                    ? Int((Double(validSamples.reduce(0) { $0 + $1.rsrp }) / Double(validSamples.count)).rounded())
                    : nil
                let rsrqVals = validSamples.compactMap { $0.rsrq }
                let avgRSRQ: Double? = rsrqVals.isEmpty ? nil : (rsrqVals.reduce(0, +) / Double(rsrqVals.count))
                let sinrVals = validSamples.compactMap { $0.sinr }
                let avgSINR: Double? = sinrVals.isEmpty ? nil : (sinrVals.reduce(0, +) / Double(sinrVals.count))
                let bestSig = validSamples.map(\.sigLevel).max() ?? 0
                let sampleSys = validSamples.last?.sysmode ?? ""

                let score: Double = isCovered
                    ? Double(avgRSRP ?? -140) + (avgSINR ?? 0.0) * 1.5
                    : -999.0

                let entry = BandScanResult(
                    band: band,
                    is5G: scan5G,
                    isCovered: isCovered,
                    rsrp: avgRSRP,
                    rsrq: avgRSRQ,
                    sinr: avgSINR,
                    signalLevel: bestSig,
                    sysmode: sampleSys,
                    score: score
                )
                results.append(entry)
                results.sort {
                    if $0.isCovered != $1.isCovered { return $0.isCovered }
                    return $0.score > $1.score
                }
                self.bandScanResults = results
            }

            let wasCancelled = Task.isCancelled
            self.bandScanProgressText = self.t("正在恢复原锁频设置...", "Restoring previous band lock...")
            _ = try? await self.nc03Client.setBandLock(lteBands: prevLTE, nr5gBands: prevNR)
            try? await Task.sleep(nanoseconds: 1_500_000_000)

            self.bandScanProgressText = nil
            self.isScanningBands = false
            self.bandScanTask = nil
            await self.pollRouterAndLatency(force: true)

            if wasCancelled {
                self.showToast(self.t("扫描已停止，已恢复原锁频设置", "Scan stopped; prior band lock restored"))
            } else if let err = encounteredError, results.isEmpty {
                self.showToast(self.t("频段扫描失败: \(err)", "Band scan failed: \(err)"))
            } else if let best = results.first(where: { $0.isCovered }), let rsrp = best.rsrp {
                let sinrText = best.sinr.map { String(format: "%.1fdB", $0) } ?? "--"
                self.showToast(self.t(
                    "扫描完成！推荐最优频段: \(best.band) (RSRP \(rsrp)dBm / SINR \(sinrText))",
                    "Scan complete! Best band: \(best.band) (RSRP \(rsrp)dBm / SINR \(sinrText))"
                ))
            } else {
                self.showToast(self.t("扫描完成，但未在候选频段测到稳定信号", "Scan complete, no stable signal on candidates"))
            }
        }
    }

    public func stopBandScan() {
        bandScanTask?.cancel()
        if isScanningBands {
            bandScanProgressText = t("正在停止并恢复原锁频...", "Stopping & restoring band lock...")
        }
    }

    // MARK: - Zero-Idle-CPU Network Engine

    private func startNetworkMonitoring() {
        let queue = DispatchQueue(label: "com.pocketpulse.pathmonitor", qos: .utility)
        let monitor = NWPathMonitor()
        monitor.pathUpdateHandler = { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.schedulePathChangeHandling()
            }
        }
        monitor.start(queue: queue)
        pathMonitor = monitor
    }

    private func schedulePathChangeHandling() {
        pathDebounceTask?.cancel()
        pathDebounceTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 400_000_000)
            guard !Task.isCancelled, let self else { return }
            self.handleNetworkPathChanged()
        }
    }

    private func handleNetworkPathChanged() {
        if SystemTelemetry.findSubnetInterfaceName(prefix: "192.168.0.") == nil {
            enterZeroCPUStandby()
        } else if isStandbySleeping || speedTimer == nil {
            consecutiveGatewayFailures = 0
            Task { await pollRouterAndLatency(force: true) }
        }
    }

    private func enterZeroCPUStandby() {
        let alreadySilent = isStandbySleeping
            && speedTimer == nil
            && !snapshot.isConnectedToNC03
            && linkMedium == .standby
        speedTimer?.invalidate()
        speedTimer = nil
        isStandbySleeping = true
        snapshot.isConnectedToNC03 = false
        linkMedium = .standby
        currentDownloadBps = 0
        currentUploadBps = 0
        lanLatencyMs = nil
        wanLatencyMs = nil
        localIP = "-"
        didAutoTriggerSafeChargeThisSession = false
        consecutiveGatewayFailures = 0
        lastRouterRxBytes = nil
        lastRouterTxBytes = nil
        lastRouterBytesTime = nil
        hasRouterFlushAnchor = false
        if !alreadySilent {
            onStatusBarNeedsRedraw?()
        }
    }

    private func startSpeedTimerIfNeeded() {
        guard !isStandbySleeping, speedTimer == nil else { return }
        let timer = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                await self?.onSecondTick()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        speedTimer = timer
    }

    private func onSecondTick() async {
        if isStandbySleeping {
            speedTimer?.invalidate()
            speedTimer = nil
            return
        }
        tickCounter += 1

        let sample = systemTelemetry.sampleSpeed(preferredSubnetPrefix: "192.168.0.")
        if !sample.onNC03Subnet {
            enterZeroCPUStandby()
            return
        }

        localIP = sample.localIP
        activeInterfaceName = sample.interfaceName

        let now = ProcessInfo.processInfo.systemUptime
        let isVerifiedNC03 = sample.onNC03Subnet
            && snapshot.isConnectedToNC03
            && lastVerifiedNC03Uptime > 0
            && (now - lastVerifiedNC03Uptime) <= 30.0
        let age = now - lastRouterDeltaTime
        let targetRouterDown: Double
        let targetRouterUp: Double
        if !snapshot.isConnectedToNC03 || now > routerSpeedValidUntil {
            targetRouterDown = 0
            targetRouterUp = 0
        } else if age <= 10.0 {
            targetRouterDown = routerDownloadBps
            targetRouterUp = routerUploadBps
        } else {
            let factor = max(0.0, 1.0 - (age - 10.0) / 4.0)
            targetRouterDown = routerDownloadBps * factor
            targetRouterUp = routerUploadBps * factor
        }
        smoothedRouterDownBps = (targetRouterDown == 0 && smoothedRouterDownBps < 512)
            ? 0
            : (smoothedRouterDownBps * 0.45 + targetRouterDown * 0.55)
        smoothedRouterUpBps = (targetRouterUp == 0 && smoothedRouterUpBps < 512)
            ? 0
            : (smoothedRouterUpBps * 0.45 + targetRouterUp * 0.55)

        let down = max(isVerifiedNC03 ? sample.downloadBps : 0, smoothedRouterDownBps)
        let up = max(isVerifiedNC03 ? sample.uploadBps : 0, smoothedRouterUpBps)

        currentDownloadBps = down
        currentUploadBps = up
        if down > peakDownloadBps { peakDownloadBps = down }

        nextSampleID += 1
        speedHistory.append(SpeedSample(id: nextSampleID, timestamp: Date(), downloadBps: down, uploadBps: up))
        if speedHistory.count > 60 {
            speedHistory.removeFirst(speedHistory.count - 60)
        }

        if isVerifiedNC03 {
            sessionFallbackBytes += sample.deltaRx &+ sample.deltaTx
        }

        onStatusBarNeedsRedraw?()

        let routerInterval = isPanelVisible ? 3 : 12
        if tickCounter % routerInterval == 0 && !isPollingRouter && !isControlBusy && !isScanningBands {
            await pollRouterAndLatency(force: false)
        }

        if snapshot.isConnectedToNC03 && tickCounter % 60 == 0 {
            let shouldRefreshIP = lastPublicIPFetchDate.map { Date().timeIntervalSince($0) >= 600 } ?? true
            if shouldRefreshIP {
                await refreshPublicIP(force: false)
            }
        }
    }

    private func pollRouterAndLatency(force: Bool, userInitiated: Bool = false) async {
        guard !isPollingRouter else { return }
        isPollingRouter = true
        defer { isPollingRouter = false }

        if userInitiated {
            consecutiveGatewayFailures = 0
        }

        guard let subnetIfName = SystemTelemetry.findSubnetInterfaceName(prefix: "192.168.0.") else {
            enterZeroCPUStandby()
            if force && userInitiated {
                showToast(t("未检测到 192.168.0.x 网段连接，已进入零功耗待机", "No 192.168.0.x link detected; standby active"))
            }
            return
        }
        activeInterfaceName = subnetIfName

        let useChineseProbe = snapshot.isChineseCarrierSIM || snapshot.operatorName.isEmpty
        async let hop1 = SystemTelemetry.measureDirectTCPLatencyMs(
            host: "192.168.0.1",
            port: 80,
            bindSubnetPrefix: "192.168.0.",
            timeout: 1.5
        )
        async let hop2 = SystemTelemetry.measureCellularWANLatencyMs(
            isChineseCarrier: useChineseProbe,
            bindSubnetPrefix: "192.168.0.",
            timeout: 1.6
        )

        let (lanMs, wanMs) = await (hop1, hop2)
        self.lanLatencyMs = lanMs
        self.wanLatencyMs = wanMs

        do {
            let needCfg = force || (pollCount % 5 == 0)
            pollCount += 1
            let result = try await nc03Client.pollSnapshot(
                password: savedPassword.isEmpty ? nil : savedPassword,
                includeClients: isPanelVisible || force,
                includeControlConfig: needCfg
            )
            let previousWAN = snapshot.wanIP
            let wasConnected = snapshot.isConnectedToNC03

            snapshot = result.snapshot
            consecutiveGatewayFailures = 0
            isStandbySleeping = false
            startSpeedTimerIfNeeded()

            if snapshot.isConnectedToNC03 {
                lastVerifiedNC03Uptime = ProcessInfo.processInfo.systemUptime
            }

            if let rx = snapshot.lifetimeRxBytes, let tx = snapshot.lifetimeTxBytes {
                let now = ProcessInfo.processInfo.systemUptime
                if let prevRx = lastRouterRxBytes, let prevTx = lastRouterTxBytes, let prevT = lastRouterBytesTime {
                    let dt = now - prevT
                    let dRx = SystemTelemetry.counterDelta32(current: rx, previous: prevRx)
                    let dTx = SystemTelemetry.counterDelta32(current: tx, previous: prevTx)
                    if dRx > 0 || dTx > 0 {
                        let minFlushSec: Double = hasRouterFlushAnchor ? 4.8 : 5.0
                        let effectiveDt = max(dt, minFlushSec)
                        if dt >= 0.5 && dt <= 35.0 {
                            routerDownloadBps = Double(dRx) / effectiveDt
                            routerUploadBps = Double(dTx) / effectiveDt
                            lastRouterDeltaTime = now
                            routerSpeedValidUntil = now + 14.0
                        }
                        hasRouterFlushAnchor = true
                        lastRouterRxBytes = rx
                        lastRouterTxBytes = tx
                        lastRouterBytesTime = now
                    } else if dt > 35.0 {
                        hasRouterFlushAnchor = false
                        lastRouterRxBytes = rx
                        lastRouterTxBytes = tx
                        lastRouterBytesTime = now
                        routerDownloadBps = 0
                        routerUploadBps = 0
                    }
                } else {
                    hasRouterFlushAnchor = false
                    lastRouterRxBytes = rx
                    lastRouterTxBytes = tx
                    lastRouterBytesTime = now
                    lastRouterDeltaTime = now
                }
            }

            if self.lanLatencyMs == nil {
                self.lanLatencyMs = result.httpLatencyMs
            }
            if let detectedIP = result.detectedLocalIP, localIP == "-" {
                localIP = detectedIP
            }

            linkMedium = SystemTelemetry.inferPhysicalMedium(
                interfaceName: activeInterfaceName,
                onNC03Subnet: true,
                snapshot: snapshot
            )

            notificationGuardian.checkAndNotify(
                enabled: enableHealthNotifications,
                temperatureC: snapshot.temperatureC,
                batteryPercent: snapshot.batteryPercent,
                isCharging: snapshot.isCharging,
                monthUsedBytes: effectiveMonthBytes,
                monthlyQuotaGB: monthlyQuotaGB
            )

            if autoSafeChargeOnUSB
                && snapshot.isConnectedToNC03
                && snapshot.isLoggedIn
                && linkMedium == .usbDirect
                && snapshot.isCharging
                && !snapshot.batterySafeChargeEnabled
                && !didAutoTriggerSafeChargeThisSession {
                didAutoTriggerSafeChargeThisSession = true
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    if (try? await self.nc03Client.setBatterySafeCharge(enabled: true)) == true {
                        self.snapshot.batterySafeChargeEnabled = true
                        self.showToast(self.t(
                            "检测到 USB-C 直连供电，已自动开启电池寿命保护",
                            "USB-C link detected; battery protection auto-enabled"
                        ))
                    }
                }
            }

            let wanChanged = previousWAN != snapshot.wanIP && snapshot.wanIP != "-"
            let firstConnect = !wasConnected && snapshot.isConnectedToNC03
            if firstConnect || wanChanged {
                await refreshPublicIP(force: true)
            }
        } catch {
            consecutiveGatewayFailures += 1
            if consecutiveGatewayFailures >= 3 {
                enterZeroCPUStandby()
                return
            }
            let now = ProcessInfo.processInfo.systemUptime
            let recentlyVerified = lastVerifiedNC03Uptime > 0 && (now - lastVerifiedNC03Uptime) <= 30.0
            snapshot.isConnectedToNC03 = recentlyVerified
            snapshot.diagnosticStatus = t(
                "连接 192.168.0.1 异常: \(error.localizedDescription)",
                "192.168.0.1 connection error: \(error.localizedDescription)"
            )
            linkMedium = snapshot.isConnectedToNC03
                ? SystemTelemetry.inferPhysicalMedium(interfaceName: activeInterfaceName, onNC03Subnet: true, snapshot: snapshot)
                : .standby
        }
        onStatusBarNeedsRedraw?()
    }

    private func refreshPublicIP(force: Bool) async {
        if !force, let last = lastPublicIPFetchDate, Date().timeIntervalSince(last) < 600 {
            return
        }
        if let info = await SystemTelemetry.fetchPublicIPInfo(bindSubnetPrefix: "192.168.0.") {
            publicIP = info
            lastPublicIPFetchDate = Date()
        }
    }
}

private struct StatusBarRenderSignature: Equatable {
    let isConnected: Bool
    let isDark: Bool
    let densityMode: MenuBarDensityMode
    let shortGen: String
    let signalLevel: Int
    let upLabel: String
    let downLabel: String
    let quantizedBars: [UInt8]
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    static let shared = AppDelegate()

    private var statusItem: NSStatusItem!
    private let popover = NSPopover()
    private var vm: DashboardViewModel!
    private var outsideClickMonitor: Any? = nil
    private var temporarilyRevealed: Bool = false
    private var lastRenderSignature: StatusBarRenderSignature? = nil

    func applicationDidFinishLaunching(_ notification: Notification) {
        vm = DashboardViewModel()

        NSApp.setActivationPolicy(.accessory)
        if let iconURL = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
           let iconImg = NSImage(contentsOf: iconURL) {
            NSApp.applicationIconImage = iconImg
        }

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.isVisible = true
        statusItem.autosaveName = "PocketPulseNC03StatusItem"

        if let button = statusItem.button {
            button.target = self
            button.action = #selector(handleStatusBarClick(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }

        popover.behavior = vm.isPopoverPinned ? .applicationDefined : .transient
        popover.animates = true
        popover.delegate = self
        popover.contentViewController = NSHostingController(rootView: PopoverDashboardView(vm: vm))

        vm.onPinStateChanged = { [weak self] pinned in
            self?.popover.behavior = pinned ? .applicationDefined : .transient
        }
        vm.onStatusBarNeedsRedraw = { [weak self] in
            self?.redrawStatusBarButton()
        }
        redrawStatusBarButton()

        if vm.savedPassword.isEmpty {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
                guard let self, let button = self.statusItem.button else { return }
                self.temporarilyRevealed = true
                self.redrawStatusBarButton()
                self.showPopover(relativeTo: button)
            }
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        temporarilyRevealed = true
        redrawStatusBarButton()
        if let button = statusItem.button, !popover.isShown {
            showPopover(relativeTo: button)
        }
        return true
    }

    private func showPopover(relativeTo button: NSStatusBarButton) {
        popover.behavior = vm.isPopoverPinned ? .applicationDefined : .transient
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
        NSApp.activate(ignoringOtherApps: true)
        vm.isPanelVisible = true
        if !vm.isStandbySleeping {
            Task { await vm.forceRefreshNow() }
        }

        if let existing = outsideClickMonitor {
            NSEvent.removeMonitor(existing)
            outsideClickMonitor = nil
        }
        outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.popover.isShown, !self.vm.isPopoverPinned else { return }
                if self.popover.contentViewController?.view.window?.attachedSheet == nil {
                    self.popover.performClose(nil)
                }
            }
        }
    }

    private func redrawStatusBarButton() {
        let connected = vm.snapshot.isConnectedToNC03 || vm.localIP.hasPrefix("192.168.0.")
        let shouldBeVisible = !(vm.autoHideWhenOffline && !connected && !popover.isShown && !temporarilyRevealed)
        if statusItem.isVisible != shouldBeVisible {
            statusItem.isVisible = shouldBeVisible
        }
        guard shouldBeVisible, let button = statusItem.button else { return }

        let appearanceName = button.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua])
        let isDark = (appearanceName == .darkAqua)

        let shortGen: String = {
            if !connected { return "--" }
            let badge = vm.snapshot.networkTypeBadge
            if badge.contains("5G") { return "5G" }
            if badge.contains("4G") || badge.contains("LTE") { return "4G" }
            return String(badge.prefix(3))
        }()
        let effectiveSignal = connected ? max(0, min(4, vm.snapshot.signalLevel)) : 0

        let upLabel: String
        let downLabel: String
        if !connected {
            upLabel = ""
            downLabel = ""
        } else if vm.densityMode == .ultraCompact {
            upLabel = ByteFormatter.ultraShortSpeed(vm.currentUploadBps)
            downLabel = ByteFormatter.ultraShortSpeed(vm.currentDownloadBps)
        } else {
            upLabel = ByteFormatter.speedString(vm.currentUploadBps, compact: true)
            downLabel = ByteFormatter.speedString(vm.currentDownloadBps, compact: true)
        }

        var quantizedBars: [UInt8] = []
        if connected && vm.densityMode == .full {
            let recent = Array(vm.speedHistory.suffix(12))
            let hasActivity = vm.currentDownloadBps > 0
                || vm.currentUploadBps > 0
                || recent.contains(where: { $0.downloadBps > 0 || $0.uploadBps > 0 })
            if hasActivity {
                let maxSpeed = max(recent.map { max($0.downloadBps, $0.uploadBps) }.max() ?? 1.0, 64 * 1024.0)
                quantizedBars = recent.flatMap { s -> [UInt8] in
                    let downQ = UInt8(min(32.0, max(0.0, (pow(s.downloadBps / maxSpeed, 0.55) * 32.0).rounded())))
                    let upQ = UInt8(min(32.0, max(0.0, (pow(s.uploadBps / maxSpeed, 0.55) * 32.0).rounded())))
                    return [downQ, upQ]
                }
            }
        }

        let signature = StatusBarRenderSignature(
            isConnected: connected,
            isDark: isDark,
            densityMode: vm.densityMode,
            shortGen: shortGen,
            signalLevel: effectiveSignal,
            upLabel: upLabel,
            downLabel: downLabel,
            quantizedBars: quantizedBars
        )
        guard signature != lastRenderSignature else { return }
        lastRenderSignature = signature

        button.image = StatusBarRenderer.renderMenuBarImage(
            networkBadge: vm.snapshot.networkTypeBadge,
            signalLevel: vm.snapshot.signalLevel,
            isConnected: connected,
            sparklineSamples: vm.speedHistory,
            uploadBps: vm.currentUploadBps,
            downloadBps: vm.currentDownloadBps,
            densityMode: vm.densityMode,
            isDarkMenuBar: isDark
        )
    }

    @objc private func handleStatusBarClick(_ sender: NSStatusBarButton) {
        guard let event = NSApp.currentEvent else { return }
        if event.type == .rightMouseUp {
            let menu = NSMenu()
            menu.addItem(NSMenuItem(
                title: vm.t("立即同步状态", "Sync Now"),
                action: #selector(syncNow),
                keyEquivalent: "r"
            ))
            menu.addItem(NSMenuItem(
                title: vm.t("打开 NC03 网页后台 (192.168.0.1)", "Open NC03 WebUI (192.168.0.1)"),
                action: #selector(openRouterWebUI),
                keyEquivalent: "o"
            ))
            if event.modifierFlags.contains(.option) {
                menu.addItem(NSMenuItem(
                    title: vm.t("复制底层 MGDB 诊断数据", "Copy MGDB Diagnostics"),
                    action: #selector(copyMGDBDiagnostics),
                    keyEquivalent: ""
                ))
            }
            menu.addItem(NSMenuItem.separator())
            menu.addItem(NSMenuItem(
                title: vm.t("退出 PocketPulse", "Quit PocketPulse"),
                action: #selector(quitApp),
                keyEquivalent: "q"
            ))
            statusItem.menu = menu
            statusItem.button?.performClick(nil)
            statusItem.menu = nil
            return
        }

        if popover.isShown {
            popover.performClose(sender)
        } else {
            showPopover(relativeTo: sender)
        }
    }

    @objc private func syncNow() {
        Task { await vm.forceRefreshNow() }
    }

    @objc private func copyMGDBDiagnostics() {
        vm.copyMGDBDiagnosticsToClipboard()
    }

    @objc private func openRouterWebUI() {
        if let url = URL(string: "http://192.168.0.1/html/settings.html#status") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func quitApp() {
        NSApplication.shared.terminate(nil)
    }

    func applicationDidResignActive(_ notification: Notification) {
        guard !vm.isPopoverPinned else { return }
        if popover.isShown, popover.contentViewController?.view.window?.attachedSheet == nil {
            popover.performClose(nil)
        }
    }

    func popoverDidClose(_ notification: Notification) {
        if let monitor = outsideClickMonitor {
            NSEvent.removeMonitor(monitor)
            outsideClickMonitor = nil
        }
        vm.isPanelVisible = false
        temporarilyRevealed = false
        redrawStatusBarButton()
    }
}

public enum PocketPulseAppRunner {
    @MainActor
    public static func run() {
        let app = NSApplication.shared
        app.delegate = AppDelegate.shared
        app.run()
    }
}
