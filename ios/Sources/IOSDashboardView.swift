import SwiftUI
import Charts
import UIKit

public struct IOSDashboardView: View {
    @ObservedObject var vm: IOSDashboardViewModel
    @ObservedObject var hinge: DuoHingeMonitor
    public var isDualPane: Bool = false
    public var stackLatencyAndRadio: Bool = false
    public var bottomInset: CGFloat = 24
    public var onOpenControls: ((IOSControlCenterTab) -> Void)? = nil

    @Environment(\.colorScheme) private var colorScheme
    @State private var maskIPs: Bool = true
    @State private var showClientsSheet: Bool = false

    private var isDark: Bool { colorScheme == .dark }

    public init(
        vm: IOSDashboardViewModel,
        hinge: DuoHingeMonitor,
        isDualPane: Bool = false,
        stackLatencyAndRadio: Bool = false,
        bottomInset: CGFloat = 24,
        onOpenControls: ((IOSControlCenterTab) -> Void)? = nil
    ) {
        self.vm = vm
        self.hinge = hinge
        self.isDualPane = isDualPane
        self.stackLatencyAndRadio = stackLatencyAndRadio
        self.bottomInset = bottomInset
        self.onOpenControls = onOpenControls
    }

    public var body: some View {
        ScrollView {
            GlisseIOSContainer(spacing: 12) {
                VStack(spacing: 12) {
                    statusHeaderZone

                    if vm.snapshot.isConnectedToNC03 {
                        speedAndHealthZone
                        dataUsageZone
                        quickActionRow
                    } else {
                        offlineStandbyZone
                    }

                    if let banner = vm.toastMessage {
                        Text(banner)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(GlissePalette.cyan(isDark: isDark))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .glisseInteractiveSurface(
                                in: RoundedRectangle(cornerRadius: 14, style: .continuous),
                                tint: GlissePalette.cyan(isDark: isDark)
                            )
                            .transition(.opacity)
                    }
                }
                .padding(.horizontal, isDualPane ? 4 : 18)
                .padding(.top, isDualPane ? 7 : 12)
                .padding(.bottom, bottomInset)
            }
        }
        .refreshable {
            await vm.forceRefreshNow()
        }
        .sheet(isPresented: $showClientsSheet) {
            IOSClientsSheetView(vm: vm)
        }
    }

    // MARK: - Zone 1: Header
    private var statusHeaderZone: some View {
        let cyan = GlissePalette.cyan(isDark: isDark)
        let warning = GlissePalette.warning(isDark: isDark)
        let onGreen = GlissePalette.onGreen(isDark: isDark)

        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 7) {
                Circle()
                    .fill(
                        vm.snapshot.isConnectedToNC03
                            ? (vm.snapshot.isLoggedIn ? onGreen : warning)
                            : Color.secondary
                    )
                    .frame(width: 8.5, height: 8.5)

                let headerTitle = (vm.snapshot.isConnectedToNC03 && vm.snapshot.operatorName != "-")
                    ? vm.snapshot.localizedOperatorName
                    : vm.snapshot.productName
                Text(headerTitle)
                    .font(.system(size: 16.5, weight: .bold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                if vm.snapshot.isConnectedToNC03 {
                    let cellularTag = vm.snapshot.band.map { "\(vm.snapshot.cellularModeTag) · \($0)" } ?? vm.snapshot.cellularModeTag
                    Button {
                        Haptics.tap()
                        onOpenControls?(.cellular)
                    } label: {
                        Text(cellularTag)
                            .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3.5)
                            .foregroundStyle(cyan)
                            .glisseInteractiveSurface(in: Capsule(), tint: cyan)
                    }
                    .buttonStyle(.plain)
                }

                Spacer(minLength: 4)

                if vm.snapshot.isConnectedToNC03, let temp = vm.snapshot.temperatureC, temp >= 45.0 {
                    HStack(spacing: 3) {
                        Image(systemName: "thermometer.high")
                            .font(.system(size: 10.5, weight: .semibold))
                        Text(String(format: "%.0f°C", temp))
                            .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    }
                    .foregroundStyle(warning)
                    .fixedSize(horizontal: true, vertical: false)
                    .padding(.horizontal, 7.5)
                    .padding(.vertical, 3.5)
                    .glisseInteractiveSurface(in: Capsule(), tint: warning)
                }

                if vm.snapshot.isConnectedToNC03 || vm.snapshot.batteryPercent != nil {
                    batteryPill
                } else {
                    Text(vm.t("未连 NC03", "Offline"))
                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3.5)
                        .foregroundStyle(warning)
                        .glisseInteractiveSurface(in: Capsule(), tint: warning)
                }
            }

            if vm.snapshot.isConnectedToNC03 {
                HStack(alignment: .center, spacing: 6) {
                    let indigo = GlissePalette.indigo(isDark: isDark)
                    Text(vm.linkMedium.displayTitle)
                        .font(.system(size: 10, weight: .semibold))
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2.5)
                        .background(indigo.opacity(isDark ? 0.20 : 0.12), in: Capsule())
                        .foregroundStyle(indigo)

                    if !isDualPane && hinge.isHingeHardwareDetected {
                        let mint = GlissePalette.mint(isDark: isDark)
                        Text(hinge.localizedPostureLabel(vm.t))
                            .font(.system(size: 10, weight: .semibold))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2.5)
                            .background(mint.opacity(isDark ? 0.18 : 0.12), in: Capsule())
                            .foregroundStyle(mint)
                    }

                    signalBarsView(level: vm.snapshot.signalLevel)

                    let rfSummaryParts: [String] = [
                        vm.snapshot.rsrp.map { "\($0) dBm" },
                        vm.snapshot.sinr.map { String(format: "SINR %.1f dB", $0) }
                    ].compactMap { $0 }
                    if !rfSummaryParts.isEmpty {
                        Text(rfSummaryParts.joined(separator: " · "))
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }

                    Spacer(minLength: 4)

                    Text(vm.t("在线 \(vm.snapshot.localizedUptimeText)", "Up \(vm.snapshot.localizedUptimeText)"))
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                }
            }
        }
        .glisseIOSCard(cornerRadius: 18, padding: 13)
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
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(tint)
            Text(pct.map { "\($0)%" } ?? "--%")
                .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                .lineLimit(1)
            if vm.snapshot.batterySafeChargeEnabled {
                Image(systemName: "checkmark.shield.fill")
                    .font(.system(size: 10))
                    .foregroundStyle(GlissePalette.onGreen(isDark: isDark))
            }
        }
        .fixedSize(horizontal: true, vertical: false)
        .padding(.horizontal, 7.5)
        .padding(.vertical, 3.5)
        .glisseInteractiveSurface(in: Capsule())
    }

    private func signalBarsView(level: Int) -> some View {
        let activeCount = max(0, min(4, level))
        let activeColor = GlissePalette.fill(isDark: isDark)
        return HStack(alignment: .bottom, spacing: 2.5) {
            ForEach(0..<4, id: \.self) { idx in
                RoundedRectangle(cornerRadius: 1.2, style: .continuous)
                    .fill(idx < activeCount ? activeColor : activeColor.opacity(0.22))
                    .frame(width: 3.5, height: CGFloat(4.5 + Double(idx) * 2.4))
            }
        }
        .frame(height: 12, alignment: .bottom)
    }

    // MARK: - Zone 2: Speed Waveform & Link Health Card
    private var speedAndHealthZone: some View {
        let cyan = GlissePalette.cyan(isDark: isDark)
        let indigo = GlissePalette.indigo(isDark: isDark)

        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.down")
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundStyle(cyan)
                        Text(vm.t("下行", "Download"))
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                        Text("Peak \(ByteFormatter.mbpsString(vm.peakDownloadBps))")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .padding(.horizontal, 6.5)
                            .padding(.vertical, 2)
                            .background(cyan.opacity(isDark ? 0.16 : 0.12), in: Capsule())
                            .foregroundStyle(cyan)
                    }
                    Text(ByteFormatter.speedString(vm.currentDownloadBps))
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .lineLimit(1)
                        .contentTransition(.numericText())
                }

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 3) {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.up")
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundStyle(indigo)
                        Text(vm.t("上行", "Upload"))
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    Text(ByteFormatter.speedString(vm.currentUploadBps))
                        .font(.system(size: 20, weight: .semibold, design: .rounded))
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
                    .lineStyle(StrokeStyle(lineWidth: 2.0))
                    .foregroundStyle(cyan)

                    LineMark(
                        x: .value("Sec", idx),
                        y: .value("Up", item.uploadBps / (1024.0 * 1024.0)),
                        series: .value("Type", "Upload")
                    )
                    .interpolationMethod(.catmullRom)
                    .lineStyle(StrokeStyle(lineWidth: 1.4, dash: [3, 2]))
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
            .frame(height: 118)

            Divider().opacity(isDark ? 0.35 : 0.55)

            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 6) {
                    pingPill(
                        label: vm.t("内网网关", "LAN"),
                        valueMs: vm.lanLatencyMs,
                        thresholdGood: 8,
                        thresholdWarn: 25
                    )
                    Text("·")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                    pingPill(
                        label: vm.t("5G 基站", "5G WAN"),
                        valueMs: vm.wanLatencyMs,
                        thresholdGood: 45,
                        thresholdWarn: 95
                    )

                    Spacer(minLength: 4)

                    Button {
                        Haptics.tap()
                        showClientsSheet = true
                    } label: {
                        HStack(spacing: 4) {
                            Text(vm.t("\(vm.effectiveClientCount) 台终端", "\(vm.effectiveClientCount) Devices"))
                                .font(.system(size: 10.5, weight: .semibold))
                                .monospacedDigit()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 10, weight: .semibold))
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3.5)
                        .foregroundStyle(.primary)
                        .glisseInteractiveSurface(in: Capsule())
                    }
                    .buttonStyle(.plain)
                }

                HStack(spacing: 6) {
                    let wanRaw = vm.snapshot.wanIP
                    let wanDisplay = (maskIPs && wanRaw != "-") ? ByteFormatter.maskedIP(wanRaw) : wanRaw
                    Button {
                        copyAddress(wanRaw, label: "WAN")
                    } label: {
                        HStack(spacing: 4) {
                            Text("WAN")
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(.secondary)
                            Text(wanDisplay)
                                .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                                .foregroundStyle(.primary)
                        }
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                    }
                    .buttonStyle(.plain)

                    Spacer(minLength: 4)

                    let exitRaw = vm.publicIP.displayIP
                    let isProbing = (exitRaw == "探测中..." || exitRaw == "Probing...")
                    let exitDisplay = (maskIPs && exitRaw != "-" && !isProbing) ? ByteFormatter.maskedIP(exitRaw) : exitRaw
                    Button {
                        guard !isProbing else { return }
                        copyAddress(exitRaw, label: vm.t("公网出口", "Exit IP"))
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "globe")
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(cyan)
                            if !vm.publicIP.regionBadge.isEmpty {
                                Text(vm.publicIP.regionBadge)
                                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(.secondary)
                            }
                            Text(exitDisplay)
                                .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                                .foregroundStyle(.primary)
                        }
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                    }
                    .buttonStyle(.plain)

                    Button {
                        Haptics.tap()
                        maskIPs.toggle()
                    } label: {
                        Image(systemName: maskIPs ? "eye.slash" : "eye")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                            .frame(width: 24, height: 22)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .glisseIOSCard(cornerRadius: 18, padding: 14)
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
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
            Circle()
                .fill(dotColor)
                .frame(width: 6, height: 6)
            Text(msText)
                .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
        }
        .lineLimit(1)
        .fixedSize(horizontal: true, vertical: false)
    }

    private func copyAddress(_ raw: String, label: String) {
        guard !raw.isEmpty, raw != "-" else { return }
        Haptics.tap()
        UIPasteboard.general.string = raw
        vm.showToast(vm.t("已复制 \(label): \(raw)", "Copied \(label): \(raw)"))
    }

    // MARK: - Zone 3: Clean Data Usage Card
    private var dataUsageZone: some View {
        let cyan = GlissePalette.cyan(isDark: isDark)

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(vm.t("流量统计", "Data Usage"), systemImage: "chart.bar.fill")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(cyan)
                    .lineLimit(1)
                Spacer()
                if vm.monthlyQuotaGB > 0 {
                    let pct = Int(((vm.monthlyQuotaUsageRatio ?? 0) * 100.0).rounded())
                    Text(vm.t("已用 \(pct)% · 总额 \(vm.monthlyQuotaGB) GB", "Used \(pct)% · \(vm.monthlyQuotaGB) GB"))
                        .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                } else {
                    Text(vm.t("NC03 整机统计", "Router Total"))
                        .font(.system(size: 10.5))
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
                    GlisseIOSProgressBar(value: ratio, startColor: sColor, endColor: eColor)

                    HStack {
                        Text(vm.t("月度套餐进度", "Monthly Allowance"))
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                        Spacer()
                        if ratio >= 1.0 {
                            Text(vm.t("已超额", "Exceeded"))
                                .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                .foregroundStyle(GlissePalette.destructive(isDark: isDark))
                        } else {
                            let remGB = max(0, (1.0 - ratio) * Double(vm.monthlyQuotaGB))
                            Text(vm.t(String(format: "剩余 %.1f GB", remGB), String(format: "%.1f GB left", remGB)))
                                .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .glisseIOSCard(cornerRadius: 18, padding: 14)
    }

    private func usageMetricBox(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text(value)
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 11)
        .padding(.vertical, 9)
        .background(GlissePalette.subtleSurface(isDark: isDark), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(GlissePalette.subtleBorder(isDark: isDark), lineWidth: 0.6)
        )
    }

    // MARK: - Offline Standby Card
    private var offlineStandbyZone: some View {
        VStack(spacing: 12) {
            Image(systemName: "wifi.slash")
                .font(.system(size: 30, weight: .light))
                .foregroundStyle(.secondary)
                .padding(.top, 4)

            Text(vm.t("未检测到 NC03 随身 Wi-Fi", "NC03 Not Detected"))
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .multilineTextAlignment(.center)

            Text(vm.t(
                "已进入 0% CPU 零功耗休眠\n连入 NC03 热点后自动唤醒",
                "Sleeping at 0% CPU.\nJoin NC03 hotspot to wake automatically."
            ))
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .lineSpacing(3)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 8)

            GlisseIOSPillButton(vm.t("立即重连", "Reconnect Now"), icon: "arrow.clockwise", variant: .filled) {
                Task { await vm.forceRefreshNow() }
            }
            .padding(.top, 2)
        }
        .frame(maxWidth: .infinity)
        .glisseIOSCard(cornerRadius: 18, padding: 18)
    }

    // MARK: - Quick Action Bar
    private var quickActionRow: some View {
        HStack(spacing: 10) {
            GlisseIOSPillButton(vm.t("频段与控制", "Controls"), icon: "slider.horizontal.3", variant: .filled) {
                onOpenControls?(.cellular)
            }
            .frame(maxWidth: .infinity)

            GlisseIOSPillButton(
                vm.isRedialing ? vm.t("重拨中...", "Redialing") : vm.t("一键换 IP", "New IP"),
                icon: "arrow.triangle.2.circlepath",
                variant: .glass,
                isLoading: vm.isRedialing
            ) {
                Task { await vm.redialForNewIP() }
            }
            .frame(maxWidth: .infinity)
        }
    }
}

/// iPhone Duo Flex / Partially-Open Desk Stand Top Screen Telemetry HUD
public struct IOSFlexTopHUDView: View {
    @ObservedObject var vm: IOSDashboardViewModel
    @ObservedObject var hinge: DuoHingeMonitor

    @Environment(\.colorScheme) private var colorScheme
    private var isDark: Bool { colorScheme == .dark }

    public init(vm: IOSDashboardViewModel, hinge: DuoHingeMonitor) {
        self.vm = vm
        self.hinge = hinge
    }

    public var body: some View {
        let cyan = GlissePalette.cyan(isDark: isDark)
        let mint = GlissePalette.mint(isDark: isDark)
        let onGreen = GlissePalette.onGreen(isDark: isDark)
        let warning = GlissePalette.warning(isDark: isDark)

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 7) {
                Circle()
                    .fill(vm.snapshot.isConnectedToNC03 ? (vm.snapshot.isLoggedIn ? onGreen : warning) : .secondary)
                    .frame(width: 9, height: 9)

                let title = (vm.snapshot.isConnectedToNC03 && vm.snapshot.operatorName != "-")
                    ? vm.snapshot.localizedOperatorName
                    : vm.snapshot.productName
                Text(title)
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .lineLimit(1)

                if vm.snapshot.isConnectedToNC03 {
                    let cellularTag = vm.snapshot.band.map { "\(vm.snapshot.cellularModeTag) · \($0)" } ?? vm.snapshot.cellularModeTag
                    Text(cellularTag)
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .foregroundStyle(cyan)
                        .glisseInteractiveSurface(in: Capsule(), tint: cyan)
                }

                Spacer(minLength: 4)

                Text(hinge.localizedPostureLabel(vm.t))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(mint)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3.5)
                    .glisseInteractiveSurface(in: Capsule(), tint: mint)

                let pct = vm.snapshot.batteryPercent
                let batIcon: String = {
                    if vm.snapshot.isCharging { return "battery.100.bolt" }
                    if (pct ?? 100) <= 15 { return "battery.25" }
                    return "battery.75"
                }()
                let batTint: Color = vm.snapshot.isCharging
                    ? onGreen
                    : ((pct ?? 100) <= 15 ? GlissePalette.destructive(isDark: isDark) : cyan)

                HStack(spacing: 3.5) {
                    Image(systemName: batIcon)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(batTint)
                    Text(pct.map { "\($0)%" } ?? "--%")
                        .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                }
            }

            if vm.snapshot.isConnectedToNC03 {
                HStack(alignment: .bottom, spacing: 18) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.down")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(cyan)
                            Text(vm.t("实时下行", "Download"))
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                        }
                        Text(ByteFormatter.speedString(vm.currentDownloadBps))
                            .font(.system(size: 34, weight: .heavy, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(.primary)
                            .contentTransition(.numericText())
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 2) {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.up")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(GlissePalette.indigo(isDark: isDark))
                            Text(vm.t("实时上行", "Upload"))
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                        }
                        Text(ByteFormatter.speedString(vm.currentUploadBps))
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(cyan)
                            .contentTransition(.numericText())
                    }
                }

                HStack(spacing: 8) {
                    flexStatChip(vm.t("今日已用", "Today"), ByteFormatter.volumeString(vm.effectiveDayBytes))
                    flexStatChip(vm.t("本月累计", "Month"), ByteFormatter.volumeString(vm.effectiveMonthBytes))
                    flexStatChip("SINR", vm.snapshot.sinr.map { String(format: "%.1f dB", $0) } ?? "--")
                    flexStatChip(vm.t("5G 基站", "5G Ping"), vm.wanLatencyMs.map { String(format: "%.0f ms", $0) } ?? "--")
                }
            } else {
                HStack(spacing: 12) {
                    Image(systemName: "wifi.slash")
                        .font(.system(size: 24, weight: .light))
                        .foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(vm.t("未检测到 NC03 随身 Wi-Fi", "NC03 Not Detected"))
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                        Text(vm.t("连入 NC03 热点后自动唤醒", "Join NC03 hotspot to wake automatically"))
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    GlisseIOSPillButton(vm.t("重连", "Sync"), icon: "arrow.clockwise", variant: .filled) {
                        Task { await vm.forceRefreshNow() }
                    }
                }
                .padding(.vertical, 8)
            }
        }
        .glisseIOSCard(cornerRadius: 20, padding: 16)
    }

    private func flexStatChip(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 13, weight: .bold, design: .monospaced))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(9)
        .background(GlissePalette.subtleSurface(isDark: isDark), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(GlissePalette.subtleBorder(isDark: isDark), lineWidth: 0.55)
        )
    }
}
