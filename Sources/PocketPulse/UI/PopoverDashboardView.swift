import SwiftUI
import Charts
import AppKit

public struct PopoverDashboardView: View {
    @ObservedObject var vm: DashboardViewModel

    @Environment(\.colorScheme) private var colorScheme
    @State private var maskIPs: Bool = true
    @State private var showSettings: Bool = false
    @State private var showControlCenter: Bool = false
    @State private var controlCenterTab: ControlCenterTab = .cellular
    @State private var showClientsSheet: Bool = false

    private var isDark: Bool { colorScheme == .dark }

    public init(vm: DashboardViewModel) {
        self.vm = vm
    }

    public var body: some View {
        ZStack {
            GlisseBackdrop()
                .ignoresSafeArea()

            GlisseContainer(spacing: 10) {
                VStack(spacing: 10) {
                    headerZone
                    if vm.snapshot.isConnectedToNC03 {
                        speedAndHealthZone
                        dataUsageZone
                    } else {
                        offlineStandbyZone
                    }
                    quickActionDockZone
                }
                .padding(12)
            }
        }
        .frame(width: 376)
        .sheet(isPresented: $showControlCenter) {
            ControlCenterSheet(vm: vm, initialTab: controlCenterTab)
                .clampSheetToScreen()
        }
        .sheet(isPresented: $showSettings) {
            SettingsSheetView(vm: vm)
                .clampSheetToScreen()
        }
        .sheet(isPresented: $showClientsSheet) {
            clientsSheet
                .clampSheetToScreen()
        }
    }

    // MARK: - Zone 1: Header Bar
    private var headerZone: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center, spacing: 6) {
                Circle()
                    .fill(
                        vm.snapshot.isConnectedToNC03
                            ? (vm.snapshot.isLoggedIn ? GlissePalette.onGreen(isDark: isDark) : GlissePalette.warning(isDark: isDark))
                            : Color.secondary
                    )
                    .frame(width: 7.5, height: 7.5)

                let headerTitle = (vm.snapshot.isConnectedToNC03 && vm.snapshot.operatorName != "-")
                    ? vm.snapshot.localizedOperatorName
                    : vm.snapshot.productName
                Text(headerTitle)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)

                if vm.snapshot.isConnectedToNC03 {
                    let cellularTag = vm.snapshot.band.map { "\(vm.snapshot.cellularModeTag) · \($0)" } ?? vm.snapshot.cellularModeTag
                    Button {
                        controlCenterTab = .cellular
                        showControlCenter = true
                    } label: {
                        Text(cellularTag)
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .foregroundStyle(GlissePalette.cyan(isDark: isDark))
                            .glisseInteractiveSurface(in: Capsule(), tint: GlissePalette.cyan(isDark: isDark))
                    }
                    .buttonStyle(GlissePressButtonStyle())
                    .help(vm.t("点击配置蜂窝制式与频段锁定", "Click to configure cellular mode & band lock"))
                }

                Spacer(minLength: 4)

                if vm.snapshot.isConnectedToNC03, let temp = vm.snapshot.temperatureC, temp >= 45.0 {
                    let orange = GlissePalette.warning(isDark: isDark)
                    HStack(spacing: 3) {
                        Image(systemName: "thermometer.high")
                            .font(.system(size: 10, weight: .semibold))
                        Text(String(format: "%.0f°C", temp))
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    }
                    .foregroundStyle(orange)
                    .fixedSize(horizontal: true, vertical: false)
                    .padding(.horizontal, 6.5)
                    .padding(.vertical, 3)
                    .glisseInteractiveSurface(in: Capsule(), tint: orange)
                }

                if vm.snapshot.isConnectedToNC03 || vm.snapshot.batteryPercent != nil {
                    batteryPill
                }

                Button {
                    vm.isPopoverPinned.toggle()
                } label: {
                    Image(systemName: vm.isPopoverPinned ? "pin.fill" : "pin")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(vm.isPopoverPinned ? GlissePalette.cyan(isDark: isDark) : .primary.opacity(0.75))
                        .frame(width: 22, height: 22)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .help(vm.t("固定悬浮窗", "Pin Popover"))

                Button {
                    if let url = URL(string: "http://192.168.0.1/html/settings.html#status") {
                        NSWorkspace.shared.open(url)
                    }
                } label: {
                    Image(systemName: "arrow.up.forward.app")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.primary.opacity(0.75))
                        .frame(width: 22, height: 22)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .help(vm.t("在浏览器打开 192.168.0.1 管理后台", "Open 192.168.0.1 WebUI"))
            }

            if vm.snapshot.isConnectedToNC03 {
                HStack(alignment: .center, spacing: 6) {
                    Text(vm.linkMedium.displayTitle)
                        .font(.system(size: 10, weight: .semibold))
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(.horizontal, 6.5)
                        .padding(.vertical, 2.5)
                        .background(GlissePalette.indigo(isDark: isDark).opacity(isDark ? 0.20 : 0.12), in: Capsule())
                        .foregroundStyle(GlissePalette.indigo(isDark: isDark))

                    signalBarsView(level: vm.snapshot.signalLevel)

                    let rfSummaryParts: [String] = [
                        vm.snapshot.rsrp.map { "\($0) dBm" },
                        vm.snapshot.sinr.map { String(format: "SINR %.1f dB", $0) }
                    ].compactMap { $0 }
                    if !rfSummaryParts.isEmpty {
                        Text(rfSummaryParts.joined(separator: " · "))
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }

                    Spacer(minLength: 4)

                    Text(vm.t("在线 \(vm.snapshot.localizedUptimeText)", "Up \(vm.snapshot.localizedUptimeText)"))
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                }
            }
        }
    }

    private var batteryPill: some View {
        let pct = vm.snapshot.batteryPercent
        let isLow = (pct ?? 100) <= 15
        let icon: String = {
            if vm.snapshot.isCharging { return "battery.100.bolt" }
            if vm.snapshot.isOTGCharging { return "bolt.horizontal.fill" }
            if isLow { return "battery.25" }
            return "battery.75"
        }()
        let tint: Color = {
            if vm.snapshot.isCharging { return GlissePalette.onGreen(isDark: isDark) }
            if vm.snapshot.isOTGCharging { return GlissePalette.warning(isDark: isDark) }
            if isLow { return GlissePalette.destructive(isDark: isDark) }
            return GlissePalette.cyan(isDark: isDark)
        }()

        return HStack(spacing: 3.5) {
            Image(systemName: icon)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(tint)
            Text(pct.map { "\($0)%" } ?? "--%")
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .lineLimit(1)
            if vm.snapshot.batterySafeChargeEnabled {
                Image(systemName: "checkmark.shield.fill")
                    .font(.system(size: 10))
                    .foregroundStyle(GlissePalette.onGreen(isDark: isDark))
            }
        }
        .fixedSize(horizontal: true, vertical: false)
        .padding(.horizontal, 6.5)
        .padding(.vertical, 3)
        .glisseInteractiveSurface(in: Capsule())
        .help(
            vm.snapshot.isOTGCharging
                ? vm.t("正在反向供电 (OTG)", "Reverse charging active (OTG)")
                : (vm.snapshot.batterySafeChargeEnabled
                    ? vm.t("电池寿命保护模式已开启", "Battery safe-charge active")
                    : vm.t("电池电量", "Battery Level"))
        )
    }

    private func signalBarsView(level: Int) -> some View {
        let activeCount = max(0, min(4, level))
        let activeColor = GlissePalette.fill(isDark: isDark)
        return HStack(alignment: .bottom, spacing: 2.5) {
            ForEach(0..<4, id: \.self) { idx in
                RoundedRectangle(cornerRadius: 1.2, style: .continuous)
                    .fill(idx < activeCount ? activeColor : activeColor.opacity(0.22))
                    .frame(width: 3.2, height: CGFloat(4.0 + Double(idx) * 2.2))
            }
        }
        .frame(height: 11, alignment: .bottom)
    }

    // MARK: - Zone 2: Combined Speed Waveform & Link Health Card
    private var speedAndHealthZone: some View {
        let cyan = GlissePalette.cyan(isDark: isDark)
        let indigo = GlissePalette.indigo(isDark: isDark)

        return VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.down")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(cyan)
                        Text(vm.t("下行", "Download"))
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                        Text("Peak \(ByteFormatter.mbpsString(vm.peakDownloadBps))")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1.5)
                            .background(cyan.opacity(isDark ? 0.16 : 0.12), in: Capsule())
                            .foregroundStyle(cyan)
                    }
                    Text(ByteFormatter.speedString(vm.currentDownloadBps))
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .lineLimit(1)
                        .contentTransition(.numericText())
                }

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 2) {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.up")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(indigo)
                        Text(vm.t("上行", "Upload"))
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    Text(ByteFormatter.speedString(vm.currentUploadBps))
                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .lineLimit(1)
                        .foregroundStyle(.primary.opacity(0.90))
                        .contentTransition(.numericText())
                }
            }

            Chart {
                ForEach(Array(vm.speedHistory.enumerated()), id: \.offset) { idx, item in
                    AreaMark(
                        x: .value("Sec", idx),
                        y: .value("Down", item.downloadBps / (1024.0 * 1024.0))
                    )
                    .interpolationMethod(.catmullRom)
                    .foregroundStyle(
                        LinearGradient(
                            colors: [cyan.opacity(isDark ? 0.40 : 0.28), cyan.opacity(0.02)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                    LineMark(
                        x: .value("Sec", idx),
                        y: .value("Down", item.downloadBps / (1024.0 * 1024.0)),
                        series: .value("Type", "Download")
                    )
                    .interpolationMethod(.catmullRom)
                    .lineStyle(StrokeStyle(lineWidth: 1.8))
                    .foregroundStyle(cyan)

                    LineMark(
                        x: .value("Sec", idx),
                        y: .value("Up", item.uploadBps / (1024.0 * 1024.0)),
                        series: .value("Type", "Upload")
                    )
                    .interpolationMethod(.catmullRom)
                    .lineStyle(StrokeStyle(lineWidth: 1.3, dash: [3, 2]))
                    .foregroundStyle(indigo)
                }
            }
            .chartXAxis(.hidden)
            .chartYAxis {
                AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { val in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.4, dash: [2, 3]))
                        .foregroundStyle(Color.primary.opacity(0.12))
                    AxisValueLabel {
                        if let mb = val.as(Double.self) {
                            Text(String(format: "%.1fM", mb))
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .frame(height: 82)

            Divider().opacity(isDark ? 0.35 : 0.55)

            // Compact 2-Row Telemetry Footer
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    pingPill(
                        label: vm.t("内网网关", "LAN"),
                        valueMs: vm.lanLatencyMs,
                        thresholdGood: 8,
                        thresholdWarn: 25
                    )
                    Text("·")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                    pingPill(
                        label: vm.t("5G 基站", "5G WAN"),
                        valueMs: vm.wanLatencyMs,
                        thresholdGood: 45,
                        thresholdWarn: 95
                    )

                    Spacer(minLength: 4)

                    Button {
                        showClientsSheet = true
                    } label: {
                        HStack(spacing: 3.5) {
                            Text(vm.t("\(vm.effectiveClientCount) 台终端", "\(vm.effectiveClientCount) Devices"))
                                .font(.system(size: 10, weight: .semibold))
                                .monospacedDigit()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 10, weight: .semibold))
                        }
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2.5)
                        .foregroundStyle(.primary)
                        .glisseInteractiveSurface(in: Capsule())
                    }
                    .buttonStyle(GlissePressButtonStyle())
                    .help(vm.t("查看在线终端列表", "View connected clients"))
                }

                HStack(spacing: 6) {
                    let wanRaw = vm.snapshot.wanIP
                    let wanDisplay = (maskIPs && wanRaw != "-") ? ByteFormatter.maskedIP(wanRaw) : wanRaw
                    Button {
                        copyAddress(wanRaw, label: "WAN")
                    } label: {
                        HStack(spacing: 3.5) {
                            Text("WAN")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(.secondary)
                            Text(wanDisplay)
                                .font(.system(size: 10, weight: .medium, design: .monospaced))
                                .foregroundStyle(.primary)
                        }
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                    }
                    .buttonStyle(.plain)
                    .help(vm.t("点击复制 WAN IP", "Click to copy WAN IP"))

                    Spacer(minLength: 4)

                    let exitRaw = vm.publicIP.displayIP
                    let isProbing = (exitRaw == "探测中..." || exitRaw == "Probing...")
                    let exitDisplay = (maskIPs && exitRaw != "-" && !isProbing) ? ByteFormatter.maskedIP(exitRaw) : exitRaw
                    Button {
                        guard !isProbing else { return }
                        copyAddress(exitRaw, label: vm.t("公网出口", "Exit IP"))
                    } label: {
                        HStack(spacing: 3.5) {
                            Image(systemName: "globe")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(cyan)
                            if !vm.publicIP.regionBadge.isEmpty {
                                Text(vm.publicIP.regionBadge)
                                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(.secondary)
                            }
                            Text(exitDisplay)
                                .font(.system(size: 10, weight: .medium, design: .monospaced))
                                .foregroundStyle(.primary)
                        }
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                    }
                    .buttonStyle(.plain)
                    .help(vm.t("点击复制公网出口 IP", "Click to copy public exit IP"))

                    Button {
                        maskIPs.toggle()
                    } label: {
                        Image(systemName: maskIPs ? "eye.slash" : "eye")
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                            .frame(width: 18, height: 18)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(vm.t("切换 IP 隐私打码", "Toggle IP masking"))
                }
            }
        }
        .glisseCard(cornerRadius: 16, padding: 12)
    }

    private func pingPill(label: String, valueMs: Double?, thresholdGood: Double, thresholdWarn: Double) -> some View {
        let dotColor: Color = {
            guard let v = valueMs else { return .secondary }
            if v <= thresholdGood { return GlissePalette.onGreen(isDark: isDark) }
            if v <= thresholdWarn { return GlissePalette.warning(isDark: isDark) }
            return GlissePalette.destructive(isDark: isDark)
        }()
        let msText: String = {
            guard let v = valueMs else { return "-- ms" }
            return v < 10 ? String(format: "%.1fms", v) : String(format: "%.0fms", v)
        }()

        return HStack(spacing: 4) {
            Text(label)
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
            Circle()
                .fill(dotColor)
                .frame(width: 5.5, height: 5.5)
            Text(msText)
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
        }
        .lineLimit(1)
        .fixedSize(horizontal: true, vertical: false)
    }

    private func copyAddress(_ raw: String, label: String) {
        guard !raw.isEmpty, raw != "-" else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(raw, forType: .string)
        vm.showToast(vm.t("已复制 \(label): \(raw)", "Copied \(label): \(raw)"))
    }

    // MARK: - Zone 3: Clean Data Usage Card
    private var dataUsageZone: some View {
        let cyan = GlissePalette.cyan(isDark: isDark)

        return VStack(alignment: .leading, spacing: 9) {
            HStack {
                Label(vm.t("流量统计", "Data Usage"), systemImage: "chart.bar.fill")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(cyan)
                    .lineLimit(1)
                Spacer()
                if vm.monthlyQuotaGB > 0 {
                    let pct = Int(((vm.monthlyQuotaUsageRatio ?? 0) * 100.0).rounded())
                    Text(vm.t("已用 \(pct)% · 总额 \(vm.monthlyQuotaGB) GB", "Used \(pct)% · \(vm.monthlyQuotaGB) GB"))
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                } else {
                    Text(vm.t("NC03 整机统计", "Router Total"))
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            HStack(spacing: 8) {
                usageMetricBox(
                    title: vm.t("今日已用", "Today"),
                    value: ByteFormatter.volumeString(vm.effectiveDayBytes)
                )
                usageMetricBox(
                    title: vm.t("本月累计", "This Month"),
                    value: ByteFormatter.volumeString(vm.effectiveMonthBytes)
                )
            }

            if vm.monthlyQuotaGB > 0 {
                let ratio = vm.monthlyQuotaUsageRatio ?? 0
                let (sColor, eColor): (Color, Color) = {
                    if ratio >= 0.95 {
                        let red = GlissePalette.destructive(isDark: isDark)
                        return (red, red)
                    } else if ratio >= 0.85 {
                        let orange = GlissePalette.warning(isDark: isDark)
                        return (orange, Color(red: 1.0, green: 0.74, blue: 0.16))
                    } else {
                        return (cyan, GlissePalette.fill(isDark: isDark))
                    }
                }()

                VStack(alignment: .leading, spacing: 5) {
                    GlisseProgressBar(value: ratio, startColor: sColor, endColor: eColor)

                    HStack {
                        Text(vm.t("月度套餐进度", "Monthly Allowance"))
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                        Spacer()
                        if ratio >= 1.0 {
                            Text(vm.t("已超额", "Exceeded"))
                                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                .foregroundStyle(GlissePalette.destructive(isDark: isDark))
                        } else {
                            let remGB = max(0, (1.0 - ratio) * Double(vm.monthlyQuotaGB))
                            Text(vm.t(String(format: "剩余 %.1f GB", remGB), String(format: "%.1f GB left", remGB)))
                                .font(.system(size: 10, weight: .medium, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .glisseCard(cornerRadius: 16, padding: 12)
    }

    private func usageMetricBox(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text(value)
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(GlissePalette.subtleSurface(isDark: isDark), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(GlissePalette.subtleBorder(isDark: isDark), lineWidth: 0.6)
        )
    }

    // MARK: - Offline Standby Card
    private var offlineStandbyZone: some View {
        VStack(spacing: 10) {
            Image(systemName: "wifi.slash")
                .font(.system(size: 28, weight: .light))
                .foregroundStyle(.secondary)
                .padding(.top, 4)

            Text(vm.t("未检测到 NC03 随身 Wi-Fi", "NC03 Not Detected"))
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .multilineTextAlignment(.center)

            Text(vm.t(
                "已进入 0% CPU 零功耗休眠\n接入 USB-C 或连接热点后自动唤醒",
                "Sleeping at 0% CPU.\nPlug in USB-C or join hotspot to wake automatically."
            ))
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 8)

            GlissePillButton(vm.t("立即重连", "Reconnect Now"), icon: "arrow.clockwise", variant: .filled) {
                Task { await vm.forceRefreshNow() }
            }
            .padding(.top, 2)
        }
        .frame(maxWidth: .infinity)
        .glisseCard(cornerRadius: 16, padding: 16)
    }

    // MARK: - Zone 4: 3-Button Quick Action Dock
    private var quickActionDockZone: some View {
        VStack(spacing: 6) {
            if let banner = vm.toastMessage, !showControlCenter && !showSettings && !showClientsSheet {
                Text(banner)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(GlissePalette.cyan(isDark: isDark))
                    .lineLimit(1)
                    .transition(.opacity)
            }

            HStack(spacing: 8) {
                dockButton(
                    icon: "slider.horizontal.3",
                    title: vm.t("频段与控制", "Controls"),
                    tint: GlissePalette.cyan(isDark: isDark)
                ) {
                    controlCenterTab = .cellular
                    showControlCenter = true
                }

                dockButton(
                    icon: "arrow.triangle.2.circlepath",
                    title: vm.t("一键换 IP", "New IP"),
                    isLoading: vm.isRedialing,
                    disabled: vm.isRedialing
                ) {
                    Task { await vm.redialForNewIP() }
                }

                dockButton(
                    icon: "gearshape.fill",
                    title: vm.t("设置", "Settings")
                ) {
                    showSettings = true
                }
            }
        }
    }

    private func dockButton(
        icon: String,
        title: String,
        tint: Color = .primary,
        isLoading: Bool = false,
        disabled: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                if isLoading {
                    ProgressView()
                        .controlSize(.small)
                        .frame(height: 14)
                } else {
                    Image(systemName: icon)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(tint)
                        .frame(height: 14)
                }
                Text(title)
                    .font(.system(size: 10.5, weight: .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .glisseInteractiveSurface(
                in: RoundedRectangle(cornerRadius: 12, style: .continuous),
                tint: tint == .primary ? nil : tint
            )
        }
        .buttonStyle(GlissePressButtonStyle())
        .disabled(disabled)
        .opacity(disabled ? 0.55 : 1.0)
    }

    // MARK: - Clients Sheet
    private var clientsSheet: some View {
        let displayClients: [ConnectedClient] = {
            if !vm.snapshot.connectedClients.isEmpty {
                return vm.snapshot.connectedClients
            }
            if vm.localIP != "-" && vm.localIP.hasPrefix("192.168.0.") {
                return [
                    ConnectedClient(
                        hostname: Host.current().localizedName ?? vm.t("当前 Mac", "This Mac"),
                        ip: vm.localIP,
                        mac: vm.t("本机直连", "Direct Link"),
                        band: vm.linkMedium.displayTitle
                    )
                ]
            }
            return []
        }()

        return ZStack {
            GlisseBackdrop()
                .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 10) {
                GlisseContainer(spacing: 8) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(vm.t("在线终端设备 (\(vm.effectiveClientCount) 台)", "Connected Devices (\(vm.effectiveClientCount))"))
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                            Text("\(vm.t("当前启用频段：", "Active Band: "))\(vm.snapshot.activeWifiBandSummary)")
                                .font(.system(size: 10.5))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        GlissePillButton(vm.t("关闭", "Close"), variant: .filled) {
                            showClientsSheet = false
                        }
                    }
                }
                .zIndex(2)

                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(displayClients) { client in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(client.hostname)
                                        .font(.system(size: 12, weight: .semibold))
                                    let ssidSuffix = client.ssid.map { " (\($0))" } ?? ""
                                    Text("\(client.mac) · \(client.band)\(ssidSuffix)")
                                        .font(.system(size: 10, design: .monospaced))
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                VStack(alignment: .trailing, spacing: 2) {
                                    Text(client.ip)
                                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                                    if client.uptimeSeconds != nil {
                                        Text("\(vm.t("在线", "Online")) \(client.uptimeDisplay)")
                                            .font(.system(size: 10, design: .monospaced))
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                            .glisseCard(cornerRadius: 12, padding: 10)
                        }
                    }
                    .padding(.vertical, 2)
                }
                .clipped()
            }
            .padding(16)
        }
        .frame(width: 396, height: 320)
    }
}

// MARK: - Settings Sheet
public struct SettingsSheetView: View {
    @ObservedObject var vm: DashboardViewModel

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var passwordInput: String = ""

    private var isDark: Bool { colorScheme == .dark }

    public init(vm: DashboardViewModel) {
        self.vm = vm
        self._passwordInput = State(initialValue: vm.savedPassword)
    }

    public var body: some View {
        ZStack {
            GlisseBackdrop()
                .ignoresSafeArea()

            GlisseContainer(spacing: 12) {
                VStack(alignment: .leading, spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(vm.t("PocketPulse 偏好设置", "PocketPulse Settings"))
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                        Text("v2.0 · HYBRID Wi-Fi 5G NC03")
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                    }

                    // Card 1: Admin Password
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(vm.t("NC03 管理密码", "NC03 Admin Password"))
                                .font(.system(size: 11.5, weight: .semibold))
                            Spacer()
                            let hasPassword = !passwordInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            let badgeColor = hasPassword ? GlissePalette.onGreen(isDark: isDark) : GlissePalette.warning(isDark: isDark)
                            Text(hasPassword ? vm.t("已保存", "Saved") : vm.t("未设置", "Not Set"))
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(badgeColor)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(badgeColor.opacity(isDark ? 0.18 : 0.12), in: Capsule())
                        }

                        SecureField(
                            vm.t("输入 192.168.0.1 登录密码", "Enter 192.168.0.1 login password"),
                            text: $passwordInput
                        )
                        .textFieldStyle(.roundedBorder)
                    }
                    .glisseCard(cornerRadius: 14, padding: 12)

                    // Card 2: Automation & Alerts
                    VStack(alignment: .leading, spacing: 10) {
                        Text(vm.t("无感自动化与提醒", "Automation & Alerts"))
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(GlissePalette.cyan(isDark: isDark))

                        GlisseToggleRow(
                            vm.t("开机自动启动", "Launch at Login"),
                            isOn: $vm.launchAtLogin
                        )

                        Divider().opacity(0.28)

                        GlisseToggleRow(
                            vm.t("未连接时自动隐藏状态栏图标", "Auto-Hide Menu Bar Icon Offline"),
                            isOn: $vm.autoHideWhenOffline
                        )

                        Divider().opacity(0.28)

                        GlisseToggleRow(
                            vm.t("USB-C 充电时自动开启限充保护", "Auto Safe-Charge on USB-C"),
                            isOn: $vm.autoSafeChargeOnUSB
                        )

                        Divider().opacity(0.28)

                        GlisseToggleRow(
                            vm.t("高温 (≥48°C) 与低电量 (≤15%) 通知", "Thermal (≥48°C) & Low Battery (≤15%) Alerts"),
                            isOn: $vm.enableHealthNotifications
                        )

                        Divider().opacity(0.28)

                        VStack(alignment: .leading, spacing: 6) {
                            Text(vm.t("月度流量套餐额度", "Monthly Quota"))
                                .font(.system(size: 11.5, weight: .medium))
                            GlisseOptionStrip(
                                options: [
                                    (0, vm.t("不限", "Off")),
                                    (50, "50G"),
                                    (100, "100G"),
                                    (200, "200G"),
                                    (300, "300G"),
                                    (500, "500G")
                                ],
                                selection: $vm.monthlyQuotaGB
                            )
                        }
                    }
                    .glisseCard(cornerRadius: 14, padding: 12)

                    // Card 3: Menu Bar & Language
                    VStack(alignment: .leading, spacing: 10) {
                        Text(vm.t("状态栏与语言", "Menu Bar & Language"))
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(GlissePalette.cyan(isDark: isDark))

                        HStack {
                            Text(vm.t("状态栏密度", "Menu Bar Width"))
                                .font(.system(size: 11.5, weight: .medium))
                                .lineLimit(1)
                            Spacer()
                            GlisseOptionStrip(
                                options: [
                                    (MenuBarDensityMode.ultraCompact, "48pt"),
                                    (MenuBarDensityMode.compact, "82pt"),
                                    (MenuBarDensityMode.full, "108pt")
                                ],
                                selection: $vm.densityMode
                            )
                        }

                        Divider().opacity(0.28)

                        HStack {
                            Text(vm.t("界面语言", "Language"))
                                .font(.system(size: 11.5, weight: .medium))
                                .lineLimit(1)
                            Spacer()
                            GlisseOptionStrip(
                                options: [
                                    (AppLanguage.system, vm.t("跟随系统", "System")),
                                    (AppLanguage.zhHans, "简体中文"),
                                    (AppLanguage.en, "English")
                                ],
                                selection: $vm.appLanguage
                            )
                        }
                    }
                    .glisseCard(cornerRadius: 14, padding: 12)

                    // Footer
                    HStack(spacing: 8) {
                        GlissePillButton(vm.t("退出", "Quit"), variant: .destructive) {
                            NSApplication.shared.terminate(nil)
                        }
                        Spacer()
                        GlissePillButton(vm.t("取消", "Cancel"), variant: .glass) {
                            dismiss()
                        }
                        GlissePillButton(vm.t("保存并同步", "Save & Sync"), icon: "checkmark", variant: .filled) {
                            vm.updatePassword(passwordInput)
                            dismiss()
                        }
                    }
                }
                .padding(16)
            }
        }
        .frame(width: 420)
        .onAppear {
            passwordInput = vm.savedPassword
        }
    }
}

// MARK: - Sheet Screen Clamping Helper
private extension View {
    func clampSheetToScreen(margin: CGFloat = 12) -> some View {
        background(SheetScreenClamper(margin: margin))
    }
}

private struct SheetScreenClamper: NSViewRepresentable {
    var margin: CGFloat = 12

    func makeNSView(context: Context) -> SheetScreenClamperNSView {
        let view = SheetScreenClamperNSView()
        view.margin = margin
        return view
    }

    func updateNSView(_ nsView: SheetScreenClamperNSView, context: Context) {
        nsView.margin = margin
        nsView.clampWindowToVisibleScreen()
    }
}

private final class SheetScreenClamperNSView: NSView {
    var margin: CGFloat = 12
    private var isClamping = false

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        NotificationCenter.default.removeObserver(self)
        guard let win = window else { return }

        let names: [Notification.Name] = [
            NSWindow.didMoveNotification,
            NSWindow.didResizeNotification,
            NSWindow.didBecomeKeyNotification
        ]
        for name in names {
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(handleWindowChanged(_:)),
                name: name,
                object: win
            )
        }

        clampWindowToVisibleScreen()
        DispatchQueue.main.async { [weak self] in
            self?.clampWindowToVisibleScreen()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
            self?.clampWindowToVisibleScreen()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
            self?.clampWindowToVisibleScreen()
        }
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func handleWindowChanged(_ note: Notification) {
        clampWindowToVisibleScreen()
    }

    func clampWindowToVisibleScreen() {
        guard !isClamping,
              let win = window,
              let screen = win.screen ?? win.sheetParent?.screen ?? NSScreen.main else {
            return
        }
        let visible = screen.visibleFrame
        let frame = win.frame
        guard frame.width > 0 && frame.height > 0 else { return }

        let targetX: CGFloat
        if frame.width + margin * 2 >= visible.width {
            targetX = visible.minX + max(0, (visible.width - frame.width) * 0.5)
        } else {
            targetX = min(max(frame.origin.x, visible.minX + margin), visible.maxX - frame.width - margin)
        }

        let targetY: CGFloat
        if frame.height + margin * 2 >= visible.height {
            targetY = visible.minY + max(0, (visible.height - frame.height) * 0.5)
        } else {
            targetY = min(max(frame.origin.y, visible.minY + margin), visible.maxY - frame.height - margin)
        }

        if abs(targetX - frame.origin.x) > 0.5 || abs(targetY - frame.origin.y) > 0.5 {
            isClamping = true
            win.setFrameOrigin(NSPoint(x: targetX, y: targetY))
            isClamping = false
        }
    }
}
