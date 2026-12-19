import SwiftUI
import UIKit

public enum IOSControlCenterTab: String, CaseIterable, Identifiable {
    case cellular
    case linkPower

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .cellular:  return L10n.t("蜂窝与锁频", "Cellular & Bands")
        case .linkPower: return L10n.t("连接与电源", "Link & Power")
        }
    }
}

public struct IOSControlCenterView: View {
    @ObservedObject var vm: IOSDashboardViewModel
    @Binding public var selectedTab: IOSControlCenterTab
    public var isWideLayout: Bool = false
    public var bandGridColumns: Int = 5
    public var bottomInset: CGFloat = 24

    @Environment(\.colorScheme) private var colorScheme
    @State private var selectedNRBands: Set<String> = []
    @State private var selectedLTEBands: Set<String> = []
    @State private var passthroughEnabled: Bool = false
    @State private var passthroughLanType: String = "USB/Cradle"
    @State private var showFirmwareDetails: Bool = false

    @State private var confirmPassthrough: Bool = false
    @State private var confirmReboot: Bool = false
    @State private var confirmShutdown: Bool = false
    @State private var confirmDHCPToggle: Bool = false
    @State private var pendingDHCPTarget: Bool = false

    private var isDark: Bool { colorScheme == .dark }

    public init(
        vm: IOSDashboardViewModel,
        selectedTab: Binding<IOSControlCenterTab> = .constant(.cellular),
        isWideLayout: Bool = false,
        bandGridColumns: Int = 5,
        bottomInset: CGFloat = 24
    ) {
        self.vm = vm
        self._selectedTab = selectedTab
        self.isWideLayout = isWideLayout
        self.bandGridColumns = bandGridColumns
        self.bottomInset = bottomInset
        self._selectedNRBands = State(initialValue: Set(vm.snapshot.lockedNR5GBands))
        self._selectedLTEBands = State(initialValue: Set(vm.snapshot.lockedLTEBands))
        self._passthroughEnabled = State(initialValue: vm.snapshot.isBridgeMode)
        self._passthroughLanType = State(initialValue: vm.snapshot.ipPassthroughLanType)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(vm.t("频段与硬件控制", "Cellular & Hardware Controls"))
                            .font(.system(size: isWideLayout ? 17 : 18, weight: .bold, design: .rounded))
                        Text(vm.t("直连 192.168.0.1 · 锁频或桥接变更可能引发短时重连", "Direct 192.168.0.1 · Band lock or bridge edits may briefly reconnect"))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }

                GlisseIOSSegmentedControl(
                    items: IOSControlCenterTab.allCases,
                    selection: $selectedTab
                ) { $0.title }

                statusBannerSection
            }
            .padding(.horizontal, isWideLayout ? 4 : 18)
            .padding(.top, isWideLayout ? 7 : 12)

            ScrollView {
                GlisseIOSContainer(spacing: 12) {
                    VStack(alignment: .leading, spacing: 12) {
                        switch selectedTab {
                        case .cellular:
                            cellularTab
                        case .linkPower:
                            linkPowerTab
                        }
                    }
                    .padding(.horizontal, isWideLayout ? 4 : 18)
                    .padding(.top, 6)
                    .padding(.bottom, bottomInset)
                    .disabled(vm.isControlBusy || vm.isScanningBands)
                    .opacity((vm.isControlBusy || vm.isScanningBands) ? 0.68 : 1.0)
                }
            }
        }
        .onAppear {
            selectedNRBands = Set(vm.snapshot.lockedNR5GBands)
            selectedLTEBands = Set(vm.snapshot.lockedLTEBands)
            passthroughEnabled = vm.snapshot.isBridgeMode
            passthroughLanType = vm.snapshot.ipPassthroughLanType
        }
        .onChange(of: vm.snapshot.lockedNR5GBands) { _, newVal in
            if !vm.isScanningBands && !vm.isControlBusy {
                selectedNRBands = Set(newVal)
            }
        }
        .onChange(of: vm.snapshot.lockedLTEBands) { _, newVal in
            if !vm.isScanningBands && !vm.isControlBusy {
                selectedLTEBands = Set(newVal)
            }
        }
        .alert(vm.t("确认应用 IP 透传（桥接模式）？", "Apply IP Passthrough (Bridge Mode)?"), isPresented: $confirmPassthrough) {
            Button(vm.t("取消", "Cancel"), role: .cancel) {}
            Button(vm.t("确认并重启", "Apply & Reboot"), role: .destructive) {
                Task { await vm.applyIPPassthrough(enabled: passthroughEnabled, lanType: passthroughLanType) }
            }
        } message: {
            Text(vm.t(
                "切换 IP 透传模式将使 NC03 自动重启，并将运营商 IP 透传给 \(passthroughLanType)。",
                "NC03 will reboot and pass the carrier WAN IP directly to \(passthroughLanType)."
            ))
        }
        .alert(vm.t("确认重启 NC03 随身 Wi-Fi？", "Reboot NC03 Pocket Router?"), isPresented: $confirmReboot) {
            Button(vm.t("取消", "Cancel"), role: .cancel) {}
            Button(vm.t("立即重启", "Reboot Now"), role: .destructive) {
                Task { await vm.rebootRouter() }
            }
        } message: {
            Text(vm.t("设备将在约 30 秒内完成软重启，期间网络短暂中断。", "The router will reboot within ~30s."))
        }
        .alert(vm.t("确认关闭 NC03 随身 Wi-Fi 电源？", "Power Off NC03 Pocket Router?"), isPresented: $confirmShutdown) {
            Button(vm.t("取消", "Cancel"), role: .cancel) {}
            Button(vm.t("立即关机", "Power Off"), role: .destructive) {
                Task { await vm.shutdownRouter() }
            }
        } message: {
            Text(vm.t(
                "设备将立即关闭电源并断开网络，需按机身电源键或插电唤醒。",
                "Router will power off immediately; use the physical button or USB-C to wake."
            ))
        }
        .alert(
            pendingDHCPTarget
                ? vm.t("确认开启 NC03 DHCP 服务器？", "Enable NC03 DHCP Server?")
                : vm.t("确认关闭 NC03 DHCP 服务器？", "Disable NC03 DHCP Server?"),
            isPresented: $confirmDHCPToggle
        ) {
            Button(vm.t("取消", "Cancel"), role: .cancel) {}
            Button(vm.t("确认并重启", "Confirm & Reboot"), role: .destructive) {
                let target = pendingDHCPTarget
                Task { await vm.setDHCPServerEnabled(target) }
            }
        } message: {
            Text(
                pendingDHCPTarget
                    ? vm.t("开启后 NC03 将自动重启约 30 秒，并恢复分配 192.168.0.x 地址。", "NC03 will reboot for ~30s and resume assigning 192.168.0.x leases.")
                    : vm.t("关闭后 NC03 将自动重启约 30 秒，由 Surge 或旁路由接管 DHCP；请确保已开启 Surge DHCP 或已设置静态网关 192.168.0.1。", "NC03 will reboot for ~30s so Surge or a side router can take over DHCP.")
            )
        }
    }

    @ViewBuilder
    private var statusBannerSection: some View {
        let warning = GlissePalette.warning(isDark: isDark)
        let cyan = GlissePalette.cyan(isDark: isDark)
        let fill = GlissePalette.fill(isDark: isDark)

        if !vm.snapshot.isConnectedToNC03 || !vm.snapshot.isLoggedIn {
            HStack(spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(warning)
                Text(!vm.snapshot.isConnectedToNC03
                     ? vm.t("未连接到 NC03 (192.168.0.1) · 请连接 NC03 热点", "Not connected to NC03 (192.168.0.1)")
                     : vm.t("尚未登录 NC03 · 请在「设置」确认管理密码", "Confirm admin password in Settings"))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(warning)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer()
                GlisseIOSPillButton(vm.t("重试", "Retry"), variant: .glass) {
                    Task { await vm.forceRefreshNow() }
                }
            }
            .padding(10)
            .glisseInteractiveSurface(in: RoundedRectangle(cornerRadius: 12, style: .continuous), tint: warning)
        }

        if vm.isScanningBands {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small).tint(cyan)
                Text(vm.bandScanProgressText ?? vm.t("正在扫描周边频段...", "Scanning nearby bands..."))
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(cyan)
                    .lineLimit(1)
                Spacer()
                GlisseIOSPillButton(vm.t("停止", "Stop"), variant: .destructive) {
                    vm.stopBandScan()
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .glisseInteractiveSurface(in: Capsule(), tint: fill)
        } else if let busy = vm.activeControlTaskTitle {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small).tint(cyan)
                Text(busy)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(cyan)
                    .lineLimit(1)
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .glisseInteractiveSurface(in: Capsule(), tint: fill)
        } else if let banner = vm.toastMessage {
            Text(banner)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(cyan)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .glisseInteractiveSurface(in: Capsule(), tint: cyan)
        }
    }

    // MARK: - Tab 1: Cellular & Bands
    private var cellularTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            controlCard(title: vm.t("网络制式与 5G 组网", "RAT & 5G Architecture"), icon: "antenna.radiowaves.left.and.right") {
                HStack {
                    Text(vm.t("网络制式偏好", "RAT Preference"))
                        .font(.system(size: 13, weight: .medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                    Spacer(minLength: 6)
                    GlisseIOSOptionStrip(
                        options: [
                            ("5g only", vm.t("仅 5G", "5G Only")),
                            ("auto", vm.t("自动", "Auto")),
                            ("4g only", vm.t("仅 4G", "4G Only"))
                        ],
                        selection: Binding(
                            get: {
                                let cur = vm.snapshot.acqOrder.lowercased()
                                if cur == "5g only" || cur == "sa" { return "5g only" }
                                if cur == "4g only" { return "4g only" }
                                return "auto"
                            },
                            set: { val in Task { await vm.updatePreferredNetworkMode(val) } }
                        )
                    )
                }

                Divider().opacity(isDark ? 0.28 : 0.45)

                HStack {
                    Text(vm.t("5G 组网模式", "5G Mode"))
                        .font(.system(size: 13, weight: .medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                    Spacer(minLength: 6)
                    GlisseIOSOptionStrip(
                        options: [
                            ("auto", "Auto"),
                            ("nsa", vm.t("仅 NSA", "NSA")),
                            ("sa", vm.t("仅 SA", "SA"))
                        ],
                        selection: Binding(
                            get: { vm.snapshot.nr5gConfigMode.isEmpty ? "auto" : vm.snapshot.nr5gConfigMode.lowercased() },
                            set: { val in Task { await vm.updateNR5GConfigMode(val) } }
                        )
                    )
                }

                if vm.snapshot.shouldShowSTPA {
                    Divider().opacity(isDark ? 0.28 : 0.45)
                    GlisseIOSToggleRow(
                        vm.t("ST / PA 广域信号模式", "ST / PA Signal Mode"),
                        subtitle: vm.snapshot.localizedComModeBadge,
                        isOn: Binding(
                            get: { vm.snapshot.rawComMode == "1" },
                            set: { _ in Task { await vm.switchSTPAMode() } }
                        )
                    )
                }
            }

            controlCard(title: vm.t("5G / 4G 频段锁定与测速优选", "5G / 4G Band Lock & Scan"), icon: "lock.shield") {
                HStack(spacing: 8) {
                    GlisseIOSPillButton(
                        vm.t("扫描周边最优 5G", "Scan Best 5G"),
                        icon: "dot.radiowaves.left.and.right",
                        variant: .filled,
                        isLoading: vm.isScanningBands
                    ) {
                        vm.startBandScan(scan5G: true)
                    }
                    GlisseIOSPillButton(
                        vm.t("测 4G", "Scan 4G"),
                        icon: "waveform.path.ecg",
                        variant: .glass,
                        disabled: vm.isScanningBands
                    ) {
                        vm.startBandScan(scan5G: false)
                    }
                    Spacer()
                }

                bandGridSection(
                    title: vm.t("5G NR 频段", "5G NR Bands"),
                    available: vm.snapshot.availableNR5GBands.isEmpty
                        ? ["N1", "N3", "N28", "N41", "N77", "N78", "N79"]
                        : vm.snapshot.availableNR5GBands,
                    selection: $selectedNRBands,
                    tint: GlissePalette.cyan(isDark: isDark)
                )

                Divider().opacity(isDark ? 0.28 : 0.45)

                bandGridSection(
                    title: vm.t("4G LTE 频段", "4G LTE Bands"),
                    available: vm.snapshot.availableLTEBands.isEmpty
                        ? ["B1", "B3", "B5", "B8", "B38", "B41"]
                        : vm.snapshot.availableLTEBands,
                    selection: $selectedLTEBands,
                    tint: GlissePalette.indigo(isDark: isDark)
                )

                if !vm.bandScanResults.isEmpty {
                    Divider().opacity(isDark ? 0.28 : 0.45)
                    bandScanRankingSection
                }

                let isLocked = !vm.snapshot.lockedNR5GBands.isEmpty || !vm.snapshot.lockedLTEBands.isEmpty
                let statusTxt = isLocked
                    ? vm.t("已锁 ", "Locked ") + (vm.snapshot.lockedNR5GBands + vm.snapshot.lockedLTEBands).joined(separator: ",")
                    : vm.t("未锁频 (自动)", "Unlocked (Auto)")

                VStack(alignment: .leading, spacing: 8) {
                    Text(statusTxt)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(isLocked ? GlissePalette.cyan(isDark: isDark) : .secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)

                    HStack(spacing: 8) {
                        GlisseIOSPillButton(vm.t("一键全解锁", "Unlock All"), variant: .glass) {
                            selectedNRBands.removeAll()
                            selectedLTEBands.removeAll()
                            Task { await vm.unlockAllBands() }
                        }
                        Spacer()
                        GlisseIOSPillButton(vm.t("应用频段锁定", "Apply Lock"), icon: "lock.fill", variant: .filled) {
                            let nr = orderedSelection(selectedNRBands, against: vm.snapshot.availableNR5GBands)
                            let lte = orderedSelection(selectedLTEBands, against: vm.snapshot.availableLTEBands)
                            Task { await vm.applyBandLock(lteBands: lte, nr5gBands: nr) }
                        }
                    }
                }
            }

            controlCard(title: vm.t("蜂窝数据开关", "Cellular Data"), icon: "cellularbars") {
                GlisseIOSToggleRow(
                    vm.t("移动蜂窝数据", "Mobile Data"),
                    isOn: Binding(
                        get: { vm.snapshot.mobileDataEnabled },
                        set: { val in Task { await vm.toggleMobileData(val) } }
                    )
                )

                Divider().opacity(isDark ? 0.28 : 0.45)

                GlisseIOSToggleRow(
                    vm.t("国际 / 跨区数据漫游", "Data Roaming"),
                    isOn: Binding(
                        get: { vm.snapshot.dataRoamingEnabled },
                        set: { val in Task { await vm.toggleDataRoaming(val) } }
                    )
                )
            }
        }
    }

    private var bandScanRankingSection: some View {
        let bestBand = vm.bandScanResults.first(where: { $0.isCovered })?.band
        let green = GlissePalette.onGreen(isDark: isDark)
        let cyan = GlissePalette.cyan(isDark: isDark)

        return VStack(alignment: .leading, spacing: 8) {
            Text(vm.t("实测频段信号排行", "Measured Band Ranking"))
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(cyan)

            ForEach(vm.bandScanResults) { item in
                let isBest = (item.band == bestBand)
                HStack(spacing: 8) {
                    Text(item.band)
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundStyle(isBest ? green : (item.isCovered ? .primary : .secondary))
                        .frame(width: 38, alignment: .leading)

                    if isBest {
                        HStack(spacing: 3) {
                            Image(systemName: "star.fill")
                                .font(.system(size: 10))
                            Text(vm.t("最优", "Best"))
                                .font(.system(size: 10, weight: .semibold))
                        }
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(.horizontal, 6.5)
                        .padding(.vertical, 2.5)
                        .background(green.opacity(isDark ? 0.18 : 0.12), in: Capsule())
                        .foregroundStyle(green)
                    }

                    Spacer()

                    if item.isCovered {
                        let rsrpStr = item.rsrp.map { "\($0)dBm" } ?? "--"
                        let sinrStr = item.sinr.map { String(format: "%.1fdB", $0) } ?? "--"
                        Text("\(rsrpStr) · SINR \(sinrStr)")
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .foregroundStyle(isBest ? .primary : .secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)

                        GlisseIOSPillButton(vm.t("锁此频段", "Lock"), variant: isBest ? .filled : .glass) {
                            if item.is5G {
                                selectedNRBands = [item.band]
                                selectedLTEBands.removeAll()
                            } else {
                                selectedLTEBands = [item.band]
                                selectedNRBands.removeAll()
                            }
                            Task {
                                await vm.applyBandLock(
                                    lteBands: item.is5G ? [] : [item.band],
                                    nr5gBands: item.is5G ? [item.band] : []
                                )
                            }
                        }
                    } else {
                        Text(vm.t("无覆盖", "No Signal"))
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private func bandGridSection(
        title: String,
        available: [String],
        selection: Binding<Set<String>>,
        tint: Color
    ) -> some View {
        let bestBand = vm.bandScanResults.first(where: { $0.isCovered })?.band
        let scannedMap = Dictionary(uniqueKeysWithValues: vm.bandScanResults.map { ($0.band, $0) })
        let green = GlissePalette.onGreen(isDark: isDark)
        let cols = max(4, bandGridColumns)

        return VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                Spacer()
                Text(
                    selection.wrappedValue.isEmpty
                        ? vm.t("自动 (未锁)", "Auto")
                        : vm.t("已选 \(selection.wrappedValue.count) 个", "\(selection.wrappedValue.count) Sel")
                )
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(selection.wrappedValue.isEmpty ? Color.secondary : tint)
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: cols), spacing: 6) {
                ForEach(available, id: \.self) { band in
                    let isSelected = selection.wrappedValue.contains(band)
                    let scanned = scannedMap[band]
                    let isBest = (band == bestBand)
                    let chipTint: Color = isBest && !isSelected ? green : tint

                    GlisseIOSChoiceChip(label: band, isSelected: isSelected, tint: chipTint) {
                        if isSelected {
                            selection.wrappedValue.remove(band)
                        } else {
                            selection.wrappedValue.insert(band)
                        }
                    }
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(isBest ? green.opacity(0.9) : Color.clear, lineWidth: 1.2)
                            .allowsHitTesting(false)
                    )
                    .overlay(alignment: .topTrailing) {
                        if isBest {
                            Image(systemName: "star.fill")
                                .font(.system(size: 8))
                                .foregroundStyle(green)
                                .padding(3)
                                .allowsHitTesting(false)
                        }
                    }
                    .opacity(scanned?.isCovered == false ? 0.45 : 1.0)
                }
            }
        }
    }

    private func orderedSelection(_ set: Set<String>, against reference: [String]) -> [String] {
        guard !reference.isEmpty else { return set.sorted() }
        return reference.filter { set.contains($0) }
    }

    // MARK: - Tab 2: Link & Power
    private var linkPowerTab: some View {
        let cyan = GlissePalette.cyan(isDark: isDark)

        return VStack(alignment: .leading, spacing: 12) {
            controlCard(title: vm.t("电池与电源策略", "Battery & Power Policy"), icon: "bolt.batteryblock.fill") {
                GlisseIOSToggleRow(
                    vm.t("电池寿命保护模式", "Battery Safe-Charge Mode"),
                    subtitle: vm.t("长期插电限充，防止电池高温鼓包", "Limits charge threshold when plugged in continuously"),
                    isOn: Binding(
                        get: { vm.snapshot.batterySafeChargeEnabled },
                        set: { newVal in
                            if newVal != vm.snapshot.batterySafeChargeEnabled {
                                Task { await vm.toggleBatterySafeCharge() }
                            }
                        }
                    )
                )

                Divider().opacity(isDark ? 0.28 : 0.45)

                GlisseIOSToggleRow(
                    vm.t("插电自动开机", "Auto Power-On with AC"),
                    subtitle: vm.t("接入 USB-C 供电即自动启动路由器", "Boots router automatically when external power connects"),
                    isOn: Binding(
                        get: { vm.snapshot.acAutoStartEnabled },
                        set: { val in Task { await vm.toggleACAutoStart(val) } }
                    )
                )

                Divider().opacity(isDark ? 0.28 : 0.45)

                HStack {
                    Text(vm.t("电源运行策略", "Power Profile"))
                        .font(.system(size: 13, weight: .medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                    Spacer(minLength: 6)
                    GlisseIOSOptionStrip(
                        options: [("normal", vm.t("标准性能", "Normal")), ("eco", vm.t("ECO 省电", "ECO"))],
                        selection: Binding(
                            get: { vm.snapshot.powerSavingMode },
                            set: { val in Task { await vm.updatePowerSavingMode(val) } }
                        )
                    )
                }

                Divider().opacity(isDark ? 0.28 : 0.45)

                HStack {
                    Text(vm.t("无设备休眠", "Idle Auto-Sleep"))
                        .font(.system(size: 13, weight: .medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                    Spacer(minLength: 6)
                    GlisseIOSOptionStrip(
                        options: [("0", vm.t("永不", "Never")), ("5m", "5m"), ("10m", "10m"), ("30m", "30m")],
                        selection: Binding(
                            get: { vm.snapshot.autoSleepTimer },
                            set: { val in Task { await vm.updateAutoSleep(val) } }
                        )
                    )
                }
            }

            controlCard(title: vm.t("无线、USB-C 与网络透传", "Wi-Fi, USB-C & Routing"), icon: "wifi") {
                HStack {
                    Text(vm.t("Wi-Fi 发射功率", "Wi-Fi TX Power"))
                        .font(.system(size: 13, weight: .medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                    Spacer(minLength: 6)
                    GlisseIOSOptionStrip(
                        options: [("20", "100%"), ("10", "50%"), ("7", "25%")],
                        selection: Binding(
                            get: { vm.snapshot.wifiTxPowerLevel },
                            set: { val in Task { await vm.updateWifiTxPower(val) } }
                        )
                    )
                }

                Divider().opacity(isDark ? 0.28 : 0.45)

                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(vm.t("Wi-Fi 无线广播恢复", "Wi-Fi Broadcast Rescue"))
                            .font(.system(size: 13, weight: .medium))
                        Text(vm.t("退出 ECO 省电并强制开启 5GHz AP", "Exits ECO mode & forces 5GHz AP back on"))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    GlisseIOSPillButton(vm.t("强制开启", "Enable AP"), icon: "wifi", variant: .filled) {
                        Task { await vm.recoverWifiNow() }
                    }
                }

                Divider().opacity(isDark ? 0.28 : 0.45)

                GlisseIOSToggleRow(
                    vm.t("USB-C 网络共享", "USB-C Tethering"),
                    subtitle: vm.t("数据线直连电脑或手机当有线网卡", "Use USB-C cable directly as a wired NIC"),
                    isOn: Binding(
                        get: { vm.snapshot.usbTetheringEnabled },
                        set: { val in Task { await vm.toggleUSBTethering(val) } }
                    )
                )

                Divider().opacity(isDark ? 0.28 : 0.45)

                GlisseIOSToggleRow(
                    vm.t("NC03 DHCP 服务器", "NC03 DHCP Server"),
                    subtitle: vm.t("关闭后可由 Surge / 旁路由接管 DHCP（需重启）", "Disable to let Surge / side router serve DHCP (reboots)"),
                    isOn: Binding(
                        get: { vm.snapshot.dhcpServerEnabled },
                        set: { val in
                            if val != vm.snapshot.dhcpServerEnabled {
                                pendingDHCPTarget = val
                                confirmDHCPToggle = true
                            }
                        }
                    )
                )

                Divider().opacity(isDark ? 0.28 : 0.45)

                GlisseIOSToggleRow(
                    vm.t("蜂窝 IPv6 双栈", "Cellular IPv6 Dual-Stack"),
                    subtitle: vm.t("关闭后切换为仅 IPv4（短时重拨）", "Disable to use IPv4-only APN (brief redial)"),
                    isOn: Binding(
                        get: { vm.snapshot.ipv6Enabled },
                        set: { val in
                            if val != vm.snapshot.ipv6Enabled {
                                Task { await vm.setIPv6Enabled(val) }
                            }
                        }
                    )
                )

                Divider().opacity(isDark ? 0.28 : 0.45)

                GlisseIOSToggleRow(
                    vm.t("IP 透传（桥接模式）", "IP Passthrough (Bridge)"),
                    subtitle: vm.t("关闭本地 NAT，将运营商 IP 透传至下游设备", "Disables local NAT and passes carrier IP downstream"),
                    isOn: $passthroughEnabled
                )

                HStack {
                    Text(vm.t("透传出口", "Target"))
                        .font(.system(size: 13, weight: .medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                    Spacer(minLength: 6)
                    GlisseIOSOptionStrip(
                        options: [("USB/Cradle", vm.t("USB / 底座", "USB / Cradle")), ("WIFI", "Wi-Fi")],
                        selection: $passthroughLanType
                    )
                }

                HStack {
                    Text(vm.snapshot.isBridgeMode ? vm.t("状态: 桥接已开", "Status: Bridge") : vm.t("状态: NAT 路由", "Status: NAT"))
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)
                    Spacer()
                    GlisseIOSPillButton(vm.t("应用并重启", "Apply & Reboot"), icon: "checkmark.circle", variant: .filled) {
                        confirmPassthrough = true
                    }
                }
            }

            controlCard(title: vm.t("设备电源控制", "Device Power Actions"), icon: "power") {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(vm.t("重启或安全关机", "Reboot or Power Off"))
                            .font(.system(size: 13, weight: .medium))
                        Text(vm.t("软重启约需 30 秒；关机后需按键或插电唤醒", "Soft reboot takes ~30s; wake via button or USB-C"))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    GlisseIOSPillButton(vm.t("重启设备", "Reboot"), icon: "arrow.counterclockwise", variant: .glass) {
                        confirmReboot = true
                    }
                    GlisseIOSPillButton(vm.t("立即关机", "Power Off"), icon: "power", variant: .destructive) {
                        confirmShutdown = true
                    }
                }
            }

            DisclosureGroup(
                isExpanded: $showFirmwareDetails,
                content: {
                    VStack(alignment: .leading, spacing: 8) {
                        Divider().opacity(isDark ? 0.28 : 0.45).padding(.top, 4)
                        copyableDetailRow(vm.t("固件版本", "Firmware"), value: vm.snapshot.softwareVersion)
                        copyableDetailRow(vm.t("基带版本", "Modem FW"), value: vm.snapshot.modemVersion)
                        copyableDetailRow("WAN IPv4", value: vm.snapshot.wanIP)
                        copyableDetailRow(vm.t("网关", "Gateway"), value: vm.snapshot.wanGateway)
                        let dnsCombined = [vm.snapshot.wanDNS, vm.snapshot.wanDNS2]
                            .filter { !$0.isEmpty && $0 != "-" }
                            .joined(separator: " / ")
                        copyableDetailRow("DNS", value: dnsCombined.isEmpty ? "-" : dnsCombined)
                        copyableDetailRow("WAN IPv6", value: vm.snapshot.wanIPv6)
                        copyableDetailRow(
                            "SIM ICCID",
                            value: vm.snapshot.simICCID,
                            maskedValue: ByteFormatter.maskedICCID(vm.snapshot.simICCID)
                        )
                        copyableDetailRow(
                            "IMEI",
                            value: vm.snapshot.deviceIMEI,
                            maskedValue: maskMiddle(vm.snapshot.deviceIMEI, prefix: 6, suffix: 4)
                        )
                    }
                    .padding(.top, 4)
                },
                label: {
                    Label(vm.t("设备固件与链路详情", "Device Firmware & Link Details"), systemImage: "info.circle")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(cyan)
                        .symbolRenderingMode(.hierarchical)
                }
            )
            .glisseIOSCard(cornerRadius: 18, padding: 14)
        }
    }

    private func maskMiddle(_ value: String, prefix: Int, suffix: Int) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != "-" else { return "-" }
        guard trimmed.count > prefix + suffix + 2 else { return trimmed }
        return "\(trimmed.prefix(prefix))••••\(trimmed.suffix(suffix))"
    }

    private func copyableDetailRow(_ title: String, value: String, maskedValue: String? = nil) -> some View {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        let displayVal: String = {
            if trimmed.isEmpty || trimmed == "-" { return "-" }
            return maskedValue ?? trimmed
        }()

        return Button {
            guard !trimmed.isEmpty, trimmed != "-" else { return }
            Haptics.tap()
            UIPasteboard.general.string = trimmed
            vm.showToast(vm.t("已复制 \(title): \(trimmed)", "Copied \(title): \(trimmed)"))
        } label: {
            HStack {
                Text(title)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer()
                Text(displayVal)
                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .buttonStyle(.plain)
    }

    private func controlCard<Content: View>(title: String, icon: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            Label(title, systemImage: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(GlissePalette.cyan(isDark: isDark))
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glisseIOSCard(cornerRadius: 18, padding: 14)
    }
}
