import SwiftUI
import UIKit

public struct IOSClientsSheetView: View {
    @ObservedObject var vm: IOSDashboardViewModel
    @Environment(\.dismiss) private var dismiss

    public init(vm: IOSDashboardViewModel) {
        self.vm = vm
    }

    private var displayClients: [ConnectedClient] {
        if !vm.snapshot.connectedClients.isEmpty {
            return vm.snapshot.connectedClients
        }
        if vm.localIP != "-" && vm.localIP.hasPrefix("192.168.0.") {
            return [
                ConnectedClient(
                    hostname: UIDevice.current.name,
                    ip: vm.localIP,
                    mac: vm.t("本机直连", "Direct Link"),
                    band: vm.linkMedium.displayTitle
                )
            ]
        }
        return []
    }

    public var body: some View {
        NavigationStack {
            ZStack {
                GlisseIOSBackdrop()
                ScrollView {
                    GlisseIOSContainer(spacing: 10) {
                        VStack(spacing: 10) {
                            ForEach(displayClients) { c in
                                HStack {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(c.hostname)
                                            .font(.system(size: 14, weight: .semibold))
                                        let ssidSuffix = c.ssid.map { " (\($0))" } ?? ""
                                        Text("\(c.mac) · \(c.band)\(ssidSuffix)")
                                            .font(.system(size: 11, design: .monospaced))
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    VStack(alignment: .trailing, spacing: 3) {
                                        Text(c.ip)
                                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                                        if c.uptimeSeconds != nil {
                                            Text("\(vm.t("在线", "Online")) \(c.uptimeDisplay)")
                                                .font(.system(size: 10.5, design: .monospaced))
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                }
                                .glisseIOSCard(cornerRadius: 14, padding: 12)
                            }
                        }
                        .padding(16)
                    }
                }
            }
            .navigationTitle(vm.t("在线终端 (\(vm.effectiveClientCount) 台)", "Connected Devices (\(vm.effectiveClientCount))"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(vm.t("关闭", "Close")) { dismiss() }
                }
            }
        }
    }
}

public struct IOSSettingsView: View {
    @ObservedObject var vm: IOSDashboardViewModel
    @ObservedObject var hinge: DuoHingeMonitor
    @Environment(\.colorScheme) private var colorScheme
    @State private var passwordInput: String = ""

    private var isDark: Bool { colorScheme == .dark }

    public init(vm: IOSDashboardViewModel, hinge: DuoHingeMonitor) {
        self.vm = vm
        self.hinge = hinge
        self._passwordInput = State(initialValue: vm.savedPassword)
    }

    public var body: some View {
        let cyan = GlissePalette.cyan(isDark: isDark)

        ScrollView {
            GlisseIOSContainer(spacing: 12) {
                VStack(alignment: .leading, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(vm.t("PocketPulse 设置", "PocketPulse Settings"))
                            .font(.system(size: 19, weight: .bold, design: .rounded))
                        Text("v2.0 · HYBRID Wi-Fi 5G NC03")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                    }

                    // Card 1: Admin Password
                    VStack(alignment: .leading, spacing: 9) {
                        HStack {
                            Text(vm.t("NC03 管理密码", "NC03 Admin Password"))
                                .font(.system(size: 13, weight: .semibold))
                            Spacer()
                            let hasPassword = !passwordInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            let badgeColor = hasPassword
                                ? GlissePalette.onGreen(isDark: isDark)
                                : GlissePalette.warning(isDark: isDark)
                            Text(hasPassword ? vm.t("已保存", "Saved") : vm.t("未设置", "Not Set"))
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(badgeColor)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2.5)
                                .background(badgeColor.opacity(isDark ? 0.18 : 0.12), in: Capsule())
                        }

                        HStack(spacing: 8) {
                            SecureField(
                                vm.t("输入 192.168.0.1 登录密码", "Enter 192.168.0.1 password"),
                                text: $passwordInput
                            )
                            .textFieldStyle(.roundedBorder)

                            GlisseIOSPillButton(vm.t("保存", "Save"), icon: "checkmark", variant: .filled) {
                                vm.updatePassword(passwordInput)
                            }
                        }
                    }
                    .glisseIOSCard(cornerRadius: 18, padding: 14)

                    // Card 2: Automation & Alerts
                    VStack(alignment: .leading, spacing: 11) {
                        Text(vm.t("无感自动化与提醒", "Automation & Alerts"))
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(cyan)

                        GlisseIOSToggleRow(
                            vm.t("USB-C 充电自动限充", "Auto Safe-Charge on USB-C"),
                            isOn: $vm.autoSafeChargeOnUSB
                        )

                        Divider().opacity(isDark ? 0.28 : 0.45)

                        GlisseIOSToggleRow(
                            vm.t("高温 (≥48°C) 与低电量 (≤15%) 通知", "Thermal (≥48°C) & Low Battery (≤15%) Alerts"),
                            isOn: $vm.enableHealthNotifications
                        )

                        Divider().opacity(isDark ? 0.28 : 0.45)

                        VStack(alignment: .leading, spacing: 7) {
                            Text(vm.t("月度流量套餐额度", "Monthly Quota"))
                                .font(.system(size: 13, weight: .medium))

                            ScrollView(.horizontal, showsIndicators: false) {
                                GlisseIOSOptionStrip(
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

                        Divider().opacity(isDark ? 0.28 : 0.45)

                        VStack(alignment: .leading, spacing: 6) {
                            if hinge.isHingeHardwareDetected {
                                HStack {
                                    Text(vm.t("当前铰链形态", "Hinge Posture"))
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(.secondary)
                                    Spacer()
                                    Text(hinge.localizedPostureLabel(vm.t))
                                        .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                                        .foregroundStyle(GlissePalette.mint(isDark: isDark))
                                }
                            }

                            GlisseIOSToggleRow(
                                vm.t("Duo 双栏展开布局", "Duo Unfolded Dual-Pane Layout"),
                                subtitle: vm.t("展开大屏时并排显示看板与控制中心", "Shows dashboard + controls side-by-side when unfolded"),
                                isOn: $vm.preferDuoDualPane
                            )
                        }
                    }
                    .glisseIOSCard(cornerRadius: 18, padding: 14)

                    // Card 3: Interface Language
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text(vm.t("界面语言", "Language"))
                                .font(.system(size: 13, weight: .medium))
                            Spacer()
                            GlisseIOSOptionStrip(
                                options: [
                                    (AppLanguage.system, vm.t("System", "System")),
                                    (AppLanguage.zhHans, "简体中文"),
                                    (AppLanguage.en, "English")
                                ],
                                selection: $vm.appLanguage
                            )
                        }
                    }
                    .glisseIOSCard(cornerRadius: 18, padding: 14)

                    // Card 4: Developer Diagnostics
                    VStack(alignment: .leading, spacing: 10) {
                        Text(vm.t("开发者诊断", "Developer Diagnostics"))
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(cyan)

                        HStack {
                            Text(vm.snapshot.localizedDiagnosticStatus)
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                            Spacer()
                            GlisseIOSPillButton(
                                vm.t("复制底层 MGDB 诊断数据", "Copy MGDB Diagnostics"),
                                icon: "doc.on.doc",
                                variant: .glass
                            ) {
                                vm.copyMGDBDiagnosticsToClipboard()
                            }
                        }
                    }
                    .glisseIOSCard(cornerRadius: 18, padding: 14)

                    if let banner = vm.toastMessage {
                        Text(banner)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(cyan)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .glisseInteractiveSurface(
                                in: RoundedRectangle(cornerRadius: 14, style: .continuous),
                                tint: cyan
                            )
                            .transition(.opacity)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)
                .padding(.bottom, 24)
            }
        }
        .onAppear {
            passwordInput = vm.savedPassword
        }
    }
}
