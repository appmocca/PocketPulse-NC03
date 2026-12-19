import XCTest
import SwiftUI
import AppKit
@testable import PocketPulseKit

final class RealDeviceSnapshotTests: XCTestCase {
    private static let outputDir = URL(
        fileURLWithPath: "/Users/felix/.gemini/antigravity/brain/6b9009ff-532e-4c5e-b58a-301281c60f31/screenshots",
        isDirectory: true
    )

    @MainActor
    func testRenderAllRealDeviceSnapshots() throws {
        _ = NSApplication.shared
        NSApp.setActivationPolicy(.accessory)

        let originalLanguage = L10n.current
        defer { L10n.current = originalLanguage }

        try FileManager.default.createDirectory(
            at: Self.outputDir,
            withIntermediateDirectories: true
        )

        // 1. 01_dashboard_connected_dark.png
        do {
            L10n.current = .zhHans
            let vm = makeConnectedViewModel(language: .zhHans)
            try renderSnapshot(
                PopoverDashboardView(vm: vm),
                filename: "01_dashboard_connected_dark.png",
                isLight: false
            )
        }

        // 2. 02_dashboard_connected_light.png
        do {
            L10n.current = .zhHans
            let vm = makeConnectedViewModel(language: .zhHans)
            try renderSnapshot(
                PopoverDashboardView(vm: vm),
                filename: "02_dashboard_connected_light.png",
                isLight: true
            )
        }

        // 3. 03_dashboard_thermal_warning.png
        do {
            L10n.current = .zhHans
            let vm = makeConnectedViewModel(language: .zhHans)
            vm.snapshot.temperatureC = 48.0
            vm.snapshot.batteryPercent = 14
            vm.snapshot.isCharging = false
            vm.snapshot.batterySafeChargeEnabled = false
            vm.snapshot.routerMonthUsedBytes = 197_568_495_616
            vm.monthlyQuotaGB = 200
            try renderSnapshot(
                PopoverDashboardView(vm: vm),
                filename: "03_dashboard_thermal_warning.png",
                isLight: false
            )
        }

        // 4. 04_dashboard_offline_standby.png
        do {
            L10n.current = .zhHans
            let vm = DashboardViewModel(startLoops: false)
            vm.appLanguage = .zhHans
            vm.snapshot = NC03Snapshot()
            vm.snapshot.isConnectedToNC03 = false
            vm.snapshot.isLoggedIn = false
            vm.isStandbySleeping = true
            vm.linkMedium = .standby
            try renderSnapshot(
                PopoverDashboardView(vm: vm),
                filename: "04_dashboard_offline_standby.png",
                isLight: false
            )
        }

        // 5. 05_control_cellular_bands.png
        do {
            L10n.current = .zhHans
            let vm = makeConnectedViewModel(language: .zhHans)
            vm.snapshot.availableNR5GBands = ["N1", "N3", "N28", "N41", "N77", "N78", "N79"]
            vm.snapshot.availableLTEBands = ["B1", "B3", "B5", "B8", "B38", "B39", "B40", "B41"]
            vm.snapshot.lockedNR5GBands = ["N41"]
            vm.snapshot.acqOrder = "5g only"
            vm.snapshot.nr5gConfigMode = "sa"
            vm.bandScanResults = [
                BandScanResult(band: "N41", is5G: true, isCovered: true, rsrp: -85, rsrq: -9.2, sinr: 17.4, signalLevel: 4, sysmode: "NR", score: 95.0),
                BandScanResult(band: "N28", is5G: true, isCovered: true, rsrp: -93, rsrq: -11.4, sinr: 11.8, signalLevel: 3, sysmode: "NR", score: 78.0),
                BandScanResult(band: "N79", is5G: true, isCovered: true, rsrp: -102, rsrq: -13.6, sinr: 6.2, signalLevel: 2, sysmode: "NR", score: 54.0)
            ]
            try renderSnapshot(
                ControlCenterSheet(vm: vm, initialTab: .cellular),
                filename: "05_control_cellular_bands.png",
                isLight: false
            )
        }

        // 6. 06_control_link_power.png
        do {
            L10n.current = .zhHans
            let vm = makeConnectedViewModel(language: .zhHans)
            vm.snapshot.batterySafeChargeEnabled = true
            vm.snapshot.acAutoStartEnabled = true
            vm.snapshot.usbTetheringEnabled = true
            vm.snapshot.dhcpServerEnabled = true
            vm.snapshot.dhcpPoolSummary = "192.168.0.100 – 192.168.0.200"
            vm.snapshot.ipv6Enabled = false
            vm.snapshot.activeProfileIPType = "ipv4"
            vm.snapshot.powerSavingMode = "normal"
            vm.snapshot.autoSleepTimer = "0"
            vm.snapshot.wifiTxPowerLevel = "20"
            try renderSnapshot(
                ControlCenterSheet(vm: vm, initialTab: .linkPower),
                filename: "06_control_link_power.png",
                isLight: false
            )
        }

        // 7. 07_settings_automation.png
        do {
            L10n.current = .zhHans
            let vm = makeConnectedViewModel(language: .zhHans)
            vm.monthlyQuotaGB = 200
            vm.autoHideWhenOffline = true
            vm.autoSafeChargeOnUSB = true
            vm.enableHealthNotifications = true
            vm.densityMode = .full
            vm.appLanguage = .zhHans
            try renderSnapshot(
                SettingsSheetView(vm: vm),
                filename: "07_settings_automation.png",
                isLight: false
            )
        }

        // 8. 08_dashboard_connected_en.png
        do {
            L10n.current = .en
            let vm = makeConnectedViewModel(language: .en)
            try renderSnapshot(
                PopoverDashboardView(vm: vm),
                filename: "08_dashboard_connected_en.png",
                isLight: false
            )
            L10n.current = .zhHans
        }

        // 9. 09_menubar_densities_2x.png
        do {
            L10n.current = .zhHans
            let samples = makeSmoothSpeedSamples()
            let gallery = MenuBarDensityComparisonView(
                samples: samples,
                downloadBps: 42.6 * 1024 * 1024,
                uploadBps: 9.4 * 1024 * 1024
            )
            try renderSnapshot(
                gallery,
                filename: "09_menubar_densities_2x.png",
                isLight: false
            )
        }
    }

    // MARK: - Fixtures

    @MainActor
    private func makeConnectedViewModel(language: AppLanguage) -> DashboardViewModel {
        let vm = DashboardViewModel(startLoops: false)
        vm.appLanguage = language
        L10n.current = language

        var snap = NC03Snapshot()
        snap.isConnectedToNC03 = true
        snap.isLoggedIn = true
        snap.operatorName = "中国移动"
        snap.networkTypeBadge = "5G"
        snap.subSysmode = "nr"
        snap.band = "n41"
        snap.signalLevel = 4
        snap.rsrp = -85
        snap.rsrq = -9.2
        snap.sinr = 17.4
        snap.batteryPercent = 78
        snap.isCharging = true
        snap.batterySafeChargeEnabled = true
        snap.temperatureC = 34.0
        snap.rawUptimeSeconds = "21840"
        snap.uptimeText = "21840"
        snap.routerDayUsedBytes = 3_680_000_000
        snap.routerMonthUsedBytes = 98_420_000_000
        snap.wanIP = "10.128.42.19"
        snap.wifiWorkStatus = "open"
        snap.wifiWorkBand = "5g"
        snap.clientCount5G = 2
        snap.routerHostsCount = 2
        snap.connectedClients = [
            ConnectedClient(hostname: "MacBook-Pro", ip: "192.168.0.105", mac: "AA:BB:CC:DD:EE:01", band: "5GHz", uptimeSeconds: 21840),
            ConnectedClient(hostname: "iPhone-16-Pro", ip: "192.168.0.118", mac: "AA:BB:CC:DD:EE:02", band: "5GHz", uptimeSeconds: 14210)
        ]
        snap.simICCID = "89860000000000000001"
        snap.diagnosticStatus = "OK"

        vm.snapshot = snap
        vm.linkMedium = .usbDirect
        vm.localIP = "192.168.0.105"
        vm.activeInterfaceName = "en6"
        vm.currentDownloadBps = 42.6 * 1024 * 1024
        vm.currentUploadBps = 9.4 * 1024 * 1024
        vm.peakDownloadBps = 54.25 * 1024 * 1024
        vm.speedHistory = makeSmoothSpeedSamples()
        vm.lanLatencyMs = 2.1
        vm.wanLatencyMs = 19.4
        vm.monthlyQuotaGB = 200
        vm.publicIP = PublicIPInfo(
            ip: "203.0.113.42",
            countryCode: "CN",
            city: "Shanghai",
            isp: "China Mobile",
            asn: "AS9808"
        )
        return vm
    }

    private func makeSmoothSpeedSamples() -> [SpeedSample] {
        let now = Date()
        let mb: Double = 1024.0 * 1024.0
        return (0..<60).map { idx in
            let t = Double(idx) / 59.0
            let wave1 = sin(t * .pi * 3.4) * 9.5
            let wave2 = cos(t * .pi * 6.8) * 4.2
            let ramp = t * 14.0
            let downMB = max(8.0, min(54.25, 29.0 + ramp + wave1 + wave2))
            let upMB = max(2.2, min(14.0, 6.2 + t * 3.2 + sin(t * .pi * 4.2) * 1.9))
            return SpeedSample(
                id: idx,
                timestamp: now.addingTimeInterval(Double(idx - 59)),
                downloadBps: downMB * mb,
                uploadBps: upMB * mb
            )
        }
    }

    // MARK: - 2x Retina AppKit Offscreen Snapshot Engine

    @MainActor
    private func renderSnapshot<V: View>(
        _ view: V,
        filename: String,
        isLight: Bool
    ) throws {
        let framed = StudioSnapshotFrame(isLight: isLight) {
            view
        }
        .environment(\.colorScheme, isLight ? .light : .dark)

        let appearance = NSAppearance(named: isLight ? .aqua : .darkAqua)
        let originalAppearance = NSApp.appearance
        NSApp.appearance = appearance
        defer { NSApp.appearance = originalAppearance }

        let hostingView = NSHostingView(rootView: framed)
        hostingView.appearance = appearance
        hostingView.wantsLayer = true
        hostingView.layoutSubtreeIfNeeded()

        let initialSize = hostingView.fittingSize
        XCTAssertGreaterThan(initialSize.width, 10)
        XCTAssertGreaterThan(initialSize.height, 10)
        hostingView.frame = NSRect(origin: .zero, size: initialSize)

        let screenFrame = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let origin = NSPoint(
            x: screenFrame.midX - initialSize.width * 0.5,
            y: screenFrame.midY - initialSize.height * 0.5
        )

        let window = NSWindow(
            contentRect: NSRect(origin: origin, size: initialSize),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.appearance = appearance
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.contentView = hostingView
        window.orderFrontRegardless()
        window.displayIfNeeded()

        defer {
            window.orderOut(nil)
            window.close()
        }

        hostingView.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.25))
        hostingView.layoutSubtreeIfNeeded()

        let finalSize = hostingView.fittingSize
        if abs(finalSize.width - hostingView.bounds.width) > 0.5 || abs(finalSize.height - hostingView.bounds.height) > 0.5 {
            window.setContentSize(finalSize)
            hostingView.frame = NSRect(origin: .zero, size: finalSize)
            hostingView.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.08))
        }
        window.displayIfNeeded()

        let bounds = hostingView.bounds
        let fileURL = Self.outputDir.appendingPathComponent(filename)

        var capturedViaWindowServer = false
        if window.windowNumber > 0 {
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            proc.arguments = ["-l", "\(window.windowNumber)", "-x", "-o", fileURL.path]
            try? proc.run()
            proc.waitUntilExit()
            if proc.terminationStatus == 0,
               FileManager.default.fileExists(atPath: fileURL.path) {
                capturedViaWindowServer = true
            }
        }

        if !capturedViaWindowServer {
            let pixelWidth = max(1, Int((bounds.width * 2.0).rounded()))
            let pixelHeight = max(1, Int((bounds.height * 2.0).rounded()))

            guard let rep = NSBitmapImageRep(
                bitmapDataPlanes: nil,
                pixelsWide: pixelWidth,
                pixelsHigh: pixelHeight,
                bitsPerSample: 8,
                samplesPerPixel: 4,
                hasAlpha: true,
                isPlanar: false,
                colorSpaceName: .deviceRGB,
                bytesPerRow: 0,
                bitsPerPixel: 0
            ) else {
                XCTFail("Failed to allocate 2x NSBitmapImageRep for \(filename)")
                return
            }
            rep.size = bounds.size

            appearance?.performAsCurrentDrawingAppearance {
                hostingView.cacheDisplay(in: bounds, to: rep)
            }

            guard let pngData = rep.representation(using: .png, properties: [:]) else {
                XCTFail("Failed to encode PNG data for \(filename)")
                return
            }
            try pngData.write(to: fileURL, options: .atomic)
        }

        XCTAssertTrue(FileManager.default.fileExists(atPath: fileURL.path), "Missing output PNG: \(filename)")
        let attrs = try FileManager.default.attributesOfItem(atPath: fileURL.path)
        let fileSize = (attrs[.size] as? NSNumber)?.intValue ?? 0
        XCTAssertGreaterThan(fileSize, 5_000, "Output PNG \(filename) unexpectedly small: \(fileSize) bytes")
    }
}

// MARK: - Studio Framing Container

private struct StudioSnapshotFrame<Content: View>: View {
    let isLight: Bool
    let content: Content

    init(isLight: Bool, @ViewBuilder content: () -> Content) {
        self.isLight = isLight
        self.content = content()
    }

    var body: some View {
        ZStack {
            wallpaperBackdrop

            content
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: isLight
                                    ? [Color.white.opacity(0.92), Color.black.opacity(0.10)]
                                    : [Color.white.opacity(0.30), Color.white.opacity(0.08)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.0
                        )
                )
                .shadow(
                    color: isLight ? Color.black.opacity(0.16) : Color.black.opacity(0.55),
                    radius: 22,
                    x: 0,
                    y: 14
                )
        }
        .padding(36)
        .background(wallpaperBackdrop)
    }

    @ViewBuilder
    private var wallpaperBackdrop: some View {
        if isLight {
            ZStack {
                LinearGradient(
                    colors: [
                        Color(red: 0.90, green: 0.95, blue: 0.99),
                        Color(red: 0.94, green: 0.93, blue: 0.98),
                        Color(red: 0.87, green: 0.93, blue: 0.97)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                RadialGradient(
                    colors: [Color(red: 0.56, green: 0.80, blue: 0.98).opacity(0.35), Color.clear],
                    center: UnitPoint(x: 0.18, y: 0.14),
                    startRadius: 10,
                    endRadius: 380
                )
                RadialGradient(
                    colors: [Color(red: 0.72, green: 0.68, blue: 0.98).opacity(0.28), Color.clear],
                    center: UnitPoint(x: 0.85, y: 0.86),
                    startRadius: 10,
                    endRadius: 380
                )
            }
        } else {
            ZStack {
                LinearGradient(
                    colors: [
                        Color(red: 0.05, green: 0.08, blue: 0.14),
                        Color(red: 0.07, green: 0.10, blue: 0.18),
                        Color(red: 0.04, green: 0.07, blue: 0.12)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                RadialGradient(
                    colors: [Color(red: 0.10, green: 0.36, blue: 0.56).opacity(0.45), Color.clear],
                    center: UnitPoint(x: 0.16, y: 0.14),
                    startRadius: 10,
                    endRadius: 360
                )
                RadialGradient(
                    colors: [Color(red: 0.24, green: 0.20, blue: 0.58).opacity(0.42), Color.clear],
                    center: UnitPoint(x: 0.84, y: 0.84),
                    startRadius: 10,
                    endRadius: 360
                )
            }
        }
    }
}

// MARK: - Menu Bar Density Comparison Gallery

private struct MenuBarDensityComparisonView: View {
    let samples: [SpeedSample]
    let downloadBps: Double
    let uploadBps: Double

    private struct MenuBarSpecimen: Identifiable {
        let id = UUID()
        let title: String
        let subtitle: String
        let mode: MenuBarDensityMode
        let isConnected: Bool
    }

    private var specimens: [MenuBarSpecimen] {
        [
            MenuBarSpecimen(
                title: "48pt Ultra Compact",
                subtitle: "48pt · 超窄紧凑",
                mode: .ultraCompact,
                isConnected: true
            ),
            MenuBarSpecimen(
                title: "82pt Standard Dual",
                subtitle: "82pt · 标准双行",
                mode: .compact,
                isConnected: true
            ),
            MenuBarSpecimen(
                title: "108pt Full Sparkline",
                subtitle: "108pt · 炫技波形",
                mode: .full,
                isConnected: true
            ),
            MenuBarSpecimen(
                title: "38pt OFF (Ultra)",
                subtitle: "38pt · 离线待机",
                mode: .ultraCompact,
                isConnected: false
            ),
            MenuBarSpecimen(
                title: "52pt OFF (Standard)",
                subtitle: "52pt · 离线待机",
                mode: .compact,
                isConnected: false
            )
        ]
    }

    var body: some View {
        ZStack {
            GlisseBackdrop()
                .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Image(systemName: "menubar.rectangle")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(GlissePalette.cyan(isDark: true))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("StatusBarRenderer · 2x Retina Menu Bar Matrix")
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Text("Actual NSStatusItem bitmaps rendered across Dark & Light macOS menu bars")
                            .font(.system(size: 11))
                            .foregroundStyle(.white.opacity(0.68))
                    }
                    Spacer()
                }

                VStack(spacing: 12) {
                    menuBarStripRow(isDarkMenuBar: true, stripLabel: "macOS Dark Menu Bar")
                    menuBarStripRow(isDarkMenuBar: false, stripLabel: "macOS Light Menu Bar")
                }
            }
            .padding(18)
        }
        .frame(width: 660)
    }

    private func menuBarStripRow(isDarkMenuBar: Bool, stripLabel: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: isDarkMenuBar ? "moon.stars.fill" : "sun.max.fill")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(isDarkMenuBar ? GlissePalette.cyan(isDark: true) : GlissePalette.warning(isDark: true))
                Text(stripLabel)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.92))
            }

            HStack(spacing: 10) {
                ForEach(specimens) { spec in
                    let img = StatusBarRenderer.renderMenuBarImage(
                        networkBadge: "5G",
                        signalLevel: 4,
                        isConnected: spec.isConnected,
                        sparklineSamples: samples,
                        uploadBps: uploadBps,
                        downloadBps: downloadBps,
                        densityMode: spec.mode,
                        isDarkMenuBar: isDarkMenuBar
                    )

                    VStack(spacing: 6) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(
                                    isDarkMenuBar
                                        ? Color(red: 0.11, green: 0.13, blue: 0.18)
                                        : Color(red: 0.91, green: 0.93, blue: 0.96)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .strokeBorder(
                                            isDarkMenuBar ? Color.white.opacity(0.14) : Color.black.opacity(0.12),
                                            lineWidth: 0.75
                                        )
                                )

                            Image(nsImage: img)
                                .interpolation(.none)
                                .frame(width: img.size.width, height: img.size.height)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 4)
                        }
                        .fixedSize()

                        VStack(spacing: 1) {
                            Text(spec.title)
                                .font(.system(size: 10, weight: .semibold, design: .rounded))
                                .foregroundStyle(.white.opacity(0.9))
                                .lineLimit(1)
                            Text(spec.subtitle)
                                .font(.system(size: 9, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.56))
                                .lineLimit(1)
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(12)
            .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.12), lineWidth: 0.75)
            )
        }
    }
}
