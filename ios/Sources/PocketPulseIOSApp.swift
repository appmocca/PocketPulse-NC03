import SwiftUI

@main
struct PocketPulseIOSApp: App {
    @StateObject private var vm = IOSDashboardViewModel()
    @StateObject private var hinge = DuoHingeMonitor()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootAdaptiveView(vm: vm, hinge: hinge)
        }
        .onChange(of: scenePhase) { _, phase in
            vm.setAppActive(phase == .active)
        }
    }
}

private enum IOSTab: Hashable {
    case dashboard
    case controls
    case settings
}

private struct RootAdaptiveView: View {
    @ObservedObject var vm: IOSDashboardViewModel
    @ObservedObject var hinge: DuoHingeMonitor
    @Environment(\.horizontalSizeClass) private var hSizeClass
    @Environment(\.colorScheme) private var colorScheme

    @State private var activeTab: IOSTab = .dashboard
    @State private var controlTab: IOSControlCenterTab = .cellular
    @State private var showWideSettingsSheet: Bool = false

    private var isDark: Bool { colorScheme == .dark }

    var body: some View {
        ZStack {
            GlisseIOSBackdrop()

            GeometryReader { geo in
                let isFlexPosture = (hinge.posture == .flex && geo.size.height > 480)
                let isWideUnfolded = vm.preferDuoDualPane && (
                    geo.size.width >= 600 ||
                    hSizeClass == .regular ||
                    hinge.posture == .unfolded
                )

                if isFlexPosture {
                    flexDeskSplitLayout(geo: geo)
                } else if isWideUnfolded {
                    duoUnfoldedDualPaneLayout(geo: geo)
                } else {
                    compactTabLayout
                }
            }

            DuoHingeObserverView(monitor: hinge)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .allowsHitTesting(false)
        }
        .sheet(isPresented: $showWideSettingsSheet) {
            NavigationStack {
                ZStack {
                    GlisseIOSBackdrop()
                    IOSSettingsView(vm: vm, hinge: hinge)
                }
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button(vm.t("关闭", "Close")) { showWideSettingsSheet = false }
                    }
                }
            }
        }
    }

    // MARK: - iPhone Duo Flex / Half-Open Desk HUD Layout
    private func flexDeskSplitLayout(geo: GeometryProxy) -> some View {
        let topPad: CGFloat = geo.safeAreaInsets.top >= 44 ? 0 : 12
        let bottomScrollPad: CGFloat = max(24, geo.safeAreaInsets.bottom + 12)
        let cyan = GlissePalette.cyan(isDark: isDark)

        return VStack(spacing: 14) {
            IOSFlexTopHUDView(vm: vm, hinge: hinge)
                .frame(maxHeight: geo.size.height * 0.44)

            Rectangle()
                .fill(GlissePalette.subtleBorder(isDark: isDark))
                .frame(height: 1)
                .padding(.horizontal, 10)

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Label(vm.t("快捷硬件操控", "Quick Controls"), systemImage: "slider.horizontal.3")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(cyan)
                            Spacer()
                            GlisseIOSOptionStrip(
                                options: [
                                    ("5g only", vm.t("5G", "5G")),
                                    ("auto", vm.t("Auto", "Auto")),
                                    ("4g only", vm.t("4G", "4G"))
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

                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                            GlisseIOSPillButton(
                                vm.t("扫描最优 5G", "Scan Best 5G"),
                                icon: "dot.radiowaves.left.and.right",
                                variant: .filled,
                                isLoading: vm.isScanningBands
                            ) {
                                vm.startBandScan(scan5G: true)
                            }
                            .frame(maxWidth: .infinity)

                            GlisseIOSPillButton(
                                vm.t("一键换 IP", "New IP"),
                                icon: "arrow.triangle.2.circlepath",
                                variant: .glass,
                                isLoading: vm.isRedialing
                            ) {
                                Task { await vm.redialForNewIP() }
                            }
                            .frame(maxWidth: .infinity)
                        }

                        HStack {
                            Text(vm.t("强制救回 Wi-Fi", "Rescue Wi-Fi"))
                                .font(.system(size: 13, weight: .medium))
                            Spacer()
                            GlisseIOSPillButton(vm.t("强制开启", "Enable AP"), icon: "wifi", variant: .glass) {
                                Task { await vm.recoverWifiNow() }
                            }
                        }

                        Divider().opacity(isDark ? 0.28 : 0.45)

                        GlisseIOSToggleRow(
                            vm.t("电池保护", "Battery Safe-Charge"),
                            subtitle: vm.t("长期插电限充保护", "Limits charge when plugged in"),
                            isOn: Binding(
                                get: { vm.snapshot.batterySafeChargeEnabled },
                                set: { newVal in
                                    if newVal != vm.snapshot.batterySafeChargeEnabled {
                                        Task { await vm.toggleBatterySafeCharge() }
                                    }
                                }
                            )
                        )
                    }
                    .glisseIOSCard()
                }
                .padding(.bottom, bottomScrollPad)
            }
        }
        .padding(.top, topPad)
        .padding(.horizontal, 16)
    }

    // MARK: - iPhone Duo Unfolded / Wide Dual-Pane Command Center
    private func duoUnfoldedDualPaneLayout(geo: GeometryProxy) -> some View {
        let topPad: CGFloat = geo.safeAreaInsets.top >= 44 ? 0 : (geo.safeAreaInsets.top > 0 ? 4 : 12)
        let leadingPad: CGFloat = geo.safeAreaInsets.leading >= 30 ? 6 : 16
        let trailingPad: CGFloat = geo.safeAreaInsets.trailing >= 30 ? 6 : 16
        let bottomScrollPad: CGFloat = max(28, geo.safeAreaInsets.bottom + 14)
        let innerWidth = max(320, geo.size.width - leadingPad - trailingPad)
        let dividerAndSpacing: CGFloat = 29
        let leftWidth = max(308, (innerWidth - dividerAndSpacing) * (geo.size.height > geo.size.width ? 0.48 : 0.46))
        let rightWidth = max(300, innerWidth - leftWidth - dividerAndSpacing)

        let statusColor: Color = vm.snapshot.isConnectedToNC03
            ? (vm.snapshot.isLoggedIn ? GlissePalette.onGreen(isDark: isDark) : GlissePalette.warning(isDark: isDark))
            : .secondary
        let mint = GlissePalette.mint(isDark: isDark)

        return VStack(spacing: 0) {
            HStack(spacing: 10) {
                HStack(spacing: 8) {
                    Circle()
                        .fill(statusColor)
                        .frame(width: 9, height: 9)
                    Text("PocketPulse")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                    if hinge.isHingeHardwareDetected {
                        Text(hinge.localizedPostureLabel(vm.t))
                            .font(.system(size: 10.5, weight: .semibold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .foregroundStyle(mint)
                            .glisseInteractiveSurface(in: Capsule(), tint: mint)
                    }
                }

                Spacer()

                GlisseIOSPillButton(vm.t("设置", "Settings"), icon: "gearshape.fill", variant: .glass) {
                    showWideSettingsSheet = true
                }
                GlisseIOSPillButton(vm.t("刷新", "Sync"), icon: "arrow.clockwise", variant: .filled) {
                    Task { await vm.forceRefreshNow() }
                }
            }
            .padding(.horizontal, 4)
            .padding(.bottom, 7)

            Divider().opacity(isDark ? 0.25 : 0.45)

            HStack(alignment: .top, spacing: 14) {
                IOSDashboardView(
                    vm: vm,
                    hinge: hinge,
                    isDualPane: true,
                    stackLatencyAndRadio: leftWidth < 390,
                    bottomInset: bottomScrollPad
                ) { tab in
                    controlTab = tab
                }
                .frame(width: leftWidth)

                Rectangle()
                    .fill(GlissePalette.subtleBorder(isDark: isDark))
                    .frame(width: 0.7)
                    .padding(.top, 6)

                IOSControlCenterView(
                    vm: vm,
                    selectedTab: $controlTab,
                    isWideLayout: true,
                    bandGridColumns: rightWidth < 410 ? 5 : 7,
                    bottomInset: bottomScrollPad
                )
                .frame(maxWidth: .infinity)
            }
            .ignoresSafeArea(edges: .bottom)
        }
        .padding(.top, topPad)
        .padding(.leading, leadingPad)
        .padding(.trailing, trailingPad)
    }

    // MARK: - Folded Duo / Standard iPhone Compact 3-Tab Layout
    private var compactTabLayout: some View {
        TabView(selection: $activeTab) {
            IOSDashboardView(vm: vm, hinge: hinge, isDualPane: false) { tab in
                controlTab = tab
                activeTab = .controls
            }
            .tabItem {
                Label(vm.t("看板", "Dashboard"), systemImage: "gauge.with.dots.needle.67percent")
            }
            .tag(IOSTab.dashboard)

            IOSControlCenterView(vm: vm, selectedTab: $controlTab, isWideLayout: false)
                .tabItem {
                    Label(vm.t("控制", "Controls"), systemImage: "slider.horizontal.3")
                }
                .tag(IOSTab.controls)

            IOSSettingsView(vm: vm, hinge: hinge)
                .tabItem {
                    Label(vm.t("设置", "Settings"), systemImage: "gearshape.fill")
                }
                .tag(IOSTab.settings)
        }
        .tint(GlissePalette.cyan(isDark: isDark))
    }
}
