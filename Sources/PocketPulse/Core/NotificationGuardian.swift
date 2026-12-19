import Foundation
import UserNotifications

public enum GuardianAlertKind: Equatable, Sendable {
    case overheat(Double)
    case lowBattery(Int)
    case quota85(Int)
    case quota95(Int)
}

@MainActor
public final class NotificationGuardian {
    private var isOverheatLatched: Bool = false
    private var isLowBatteryLatched: Bool = false
    private var lastNotifiedMonthKey: String = ""
    private var lastNotifiedQuotaLevel: Int = 0
    private var didRequestAuthorization: Bool = false

    private static let monthKeyFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM"
        return formatter
    }()

    public init() {}

    public func evaluateAlerts(
        temperatureC: Double?,
        batteryPercent: Int?,
        isCharging: Bool,
        monthUsedBytes: UInt64,
        monthlyQuotaGB: Int,
        monthKey: String
    ) -> [GuardianAlertKind] {
        var alerts: [GuardianAlertKind] = []

        // Overheat hysteresis: latch at >= 48.0 C, clear at <= 43.0 C
        if let temp = temperatureC {
            if isOverheatLatched {
                if temp <= 43.0 {
                    isOverheatLatched = false
                }
            } else if temp >= 48.0 {
                isOverheatLatched = true
                alerts.append(.overheat(temp))
            }
        }

        // Low battery hysteresis: latch at <= 15% when not charging, clear at >= 25% or charging
        if let pct = batteryPercent {
            if isLowBatteryLatched {
                if pct >= 25 || isCharging {
                    isLowBatteryLatched = false
                }
            } else if pct <= 15 && !isCharging {
                isLowBatteryLatched = true
                alerts.append(.lowBattery(pct))
            }
        }

        // Monthly quota thresholds: reset when monthKey changes
        if monthKey != lastNotifiedMonthKey {
            lastNotifiedMonthKey = monthKey
            lastNotifiedQuotaLevel = 0
        }

        if monthlyQuotaGB > 0 {
            let quotaBytes = Double(UInt64(monthlyQuotaGB) * 1_073_741_824)
            let pct = Double(monthUsedBytes) / quotaBytes * 100.0
            if pct >= 95.0 && lastNotifiedQuotaLevel < 95 {
                lastNotifiedQuotaLevel = 95
                alerts.append(.quota95(Int(pct.rounded())))
            } else if pct >= 85.0 && lastNotifiedQuotaLevel < 85 {
                lastNotifiedQuotaLevel = 85
                alerts.append(.quota85(Int(pct.rounded())))
            }
        }

        return alerts
    }

    public func checkAndNotify(
        enabled: Bool,
        temperatureC: Double?,
        batteryPercent: Int?,
        isCharging: Bool,
        monthUsedBytes: UInt64,
        monthlyQuotaGB: Int,
        now: Date = Date()
    ) {
        guard enabled else { return }

        let monthKey = Self.monthKeyFormatter.string(from: now)
        let alerts = evaluateAlerts(
            temperatureC: temperatureC,
            batteryPercent: batteryPercent,
            isCharging: isCharging,
            monthUsedBytes: monthUsedBytes,
            monthlyQuotaGB: monthlyQuotaGB,
            monthKey: monthKey
        )

        guard !alerts.isEmpty, Bundle.main.bundleIdentifier != nil else { return }

        Task { @MainActor [weak self] in
            guard let self else { return }
            let center = UNUserNotificationCenter.current()
            if !self.didRequestAuthorization {
                self.didRequestAuthorization = true
                _ = try? await center.requestAuthorization(options: [.alert, .sound])
            }
            let settings = await center.notificationSettings()
            guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else {
                return
            }
            for alert in alerts {
                self.postNotification(for: alert, center: center)
            }
        }
    }

    private func postNotification(for alert: GuardianAlertKind, center: UNUserNotificationCenter) {
        let content = UNMutableNotificationContent()
        content.sound = .default

        let identifier: String
        switch alert {
        case .overheat(let temp):
            identifier = "com.pocketpulse.nc03.overheat"
            let tempText = String(format: "%.1f", temp)
            content.title = L10n.t("NC03 设备温度过高", "NC03 High Temperature Alert")
            content.body = L10n.t(
                "当前机身温度已达 \(tempText)°C，请注意散热。",
                "Device temperature reached \(tempText)°C. Consider cooling."
            )
        case .lowBattery(let pct):
            identifier = "com.pocketpulse.nc03.lowBattery"
            content.title = L10n.t("NC03 电量低", "NC03 Low Battery")
            content.body = L10n.t(
                "剩余电量 \(pct)% 且未接通电源，请及时充电。",
                "Battery is at \(pct)% and not charging."
            )
        case .quota85(let pct):
            identifier = "com.pocketpulse.nc03.quota85"
            content.title = L10n.t("本月流量已用 \(pct)%", "Monthly Data Usage at \(pct)%")
            content.body = L10n.t(
                "已超过月度套餐配额的 85%，请留意流量消耗。",
                "You have used over 85% of your monthly data quota."
            )
        case .quota95(let pct):
            identifier = "com.pocketpulse.nc03.quota95"
            content.title = L10n.t("本月流量即将耗尽 (\(pct)%)", "Monthly Data Quota Almost Exhausted (\(pct)%)")
            content.body = L10n.t(
                "已超过月度套餐配额的 95%，建议减少大流量下载。",
                "You have used over 95% of your monthly data quota."
            )
        }

        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: nil)
        center.add(request)
    }
}
