import XCTest
@testable import PocketPulseKit

final class CoreLogicTests: XCTestCase {
    func testCGNATClassification() {
        let privateOrCGNAT = [
            "10.128.1.1",
            "192.168.0.25",
            "100.64.0.1",
            "100.127.255.254",
            "172.16.0.1",
            "172.31.255.254"
        ]
        for ip in privateOrCGNAT {
            XCTAssertTrue(
                NC03Snapshot.isPrivateOrCGNATIPv4(ip),
                "Expected \(ip) to be classified as private or CGNAT"
            )
        }

        let publicOrInvalid = [
            "172.32.0.1",
            "172.64.10.5",
            "172.217.0.1",
            "172.15.255.255",
            "100.128.0.1",
            "100.63.255.255",
            "223.5.5.5",
            "1.1.1.1",
            "invalid"
        ]
        for ip in publicOrInvalid {
            XCTAssertFalse(
                NC03Snapshot.isPrivateOrCGNATIPv4(ip),
                "Expected \(ip) NOT to be classified as private or CGNAT"
            )
        }
    }

    func testCounterDelta32Wraparound() {
        // Normal increment
        XCTAssertEqual(
            SystemTelemetry.counterDelta32(current: 1_500_000, previous: 500_000),
            1_000_000
        )

        // Wrap across UInt32.max (4_294_967_295 -> 65_536)
        XCTAssertEqual(
            SystemTelemetry.counterDelta32(current: 65_536, previous: 4_294_967_295),
            65_537
        )

        // Huge reset jump (> 1 GiB wrap) returns 0
        XCTAssertEqual(
            SystemTelemetry.counterDelta32(current: 100, previous: 2_000_000_000),
            0
        )
        XCTAssertEqual(
            SystemTelemetry.counterDelta32(current: 0, previous: 2_000_000_000),
            0
        )
    }

    func testConfigStoreSaveLoadAndClear() throws {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let tokenURL = appSupport
            .appendingPathComponent("PocketPulse", isDirectory: true)
            .appendingPathComponent(".nc03_auth_token")

        let hadTokenFile = FileManager.default.fileExists(atPath: tokenURL.path)
        let originalTokenData = try? Data(contentsOf: tokenURL)
        let originalPassword = ConfigStore.loadPassword()

        defer {
            if hadTokenFile, let originalTokenData {
                let dir = tokenURL.deletingLastPathComponent()
                try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
                try? originalTokenData.write(to: tokenURL, options: .atomic)
                try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: tokenURL.path)
            } else if let originalPassword, !originalPassword.isEmpty {
                ConfigStore.savePassword(originalPassword)
            } else {
                ConfigStore.clearPassword()
            }
        }

        ConfigStore.savePassword("test_secret_123")
        XCTAssertTrue(FileManager.default.fileExists(atPath: tokenURL.path))

        let attrs = try FileManager.default.attributesOfItem(atPath: tokenURL.path)
        let perms = (attrs[.posixPermissions] as? NSNumber)?.intValue
        XCTAssertEqual(perms, 0o600)
        XCTAssertEqual(ConfigStore.loadPassword(), "test_secret_123")

        ConfigStore.clearPassword()
        XCTAssertNil(ConfigStore.loadPassword())
        XCTAssertFalse(FileManager.default.fileExists(atPath: tokenURL.path))
    }

    @MainActor
    func testNotificationGuardianHysteresisAndQuota() {
        let guardian = NotificationGuardian()

        // 1. Overheat hysteresis: latch at >= 48.0, clear at <= 43.0
        XCTAssertEqual(
            guardian.evaluateAlerts(
                temperatureC: 48.0,
                batteryPercent: nil,
                isCharging: false,
                monthUsedBytes: 0,
                monthlyQuotaGB: 0,
                monthKey: "2026-12"
            ),
            [.overheat(48.0)]
        )
        XCTAssertEqual(
            guardian.evaluateAlerts(
                temperatureC: 47.5,
                batteryPercent: nil,
                isCharging: false,
                monthUsedBytes: 0,
                monthlyQuotaGB: 0,
                monthKey: "2026-12"
            ),
            []
        )
        XCTAssertEqual(
            guardian.evaluateAlerts(
                temperatureC: 43.0,
                batteryPercent: nil,
                isCharging: false,
                monthUsedBytes: 0,
                monthlyQuotaGB: 0,
                monthKey: "2026-12"
            ),
            []
        )
        XCTAssertEqual(
            guardian.evaluateAlerts(
                temperatureC: 49.0,
                batteryPercent: nil,
                isCharging: false,
                monthUsedBytes: 0,
                monthlyQuotaGB: 0,
                monthKey: "2026-12"
            ),
            [.overheat(49.0)]
        )

        // 2. Low battery hysteresis: latch at <= 15 (not charging), clear at >= 25 or charging
        XCTAssertEqual(
            guardian.evaluateAlerts(
                temperatureC: nil,
                batteryPercent: 15,
                isCharging: false,
                monthUsedBytes: 0,
                monthlyQuotaGB: 0,
                monthKey: "2026-12"
            ),
            [.lowBattery(15)]
        )
        XCTAssertEqual(
            guardian.evaluateAlerts(
                temperatureC: nil,
                batteryPercent: 14,
                isCharging: false,
                monthUsedBytes: 0,
                monthlyQuotaGB: 0,
                monthKey: "2026-12"
            ),
            []
        )
        XCTAssertEqual(
            guardian.evaluateAlerts(
                temperatureC: nil,
                batteryPercent: 20,
                isCharging: false,
                monthUsedBytes: 0,
                monthlyQuotaGB: 0,
                monthKey: "2026-12"
            ),
            []
        )
        XCTAssertEqual(
            guardian.evaluateAlerts(
                temperatureC: nil,
                batteryPercent: 25,
                isCharging: false,
                monthUsedBytes: 0,
                monthlyQuotaGB: 0,
                monthKey: "2026-12"
            ),
            []
        )
        XCTAssertEqual(
            guardian.evaluateAlerts(
                temperatureC: nil,
                batteryPercent: 12,
                isCharging: false,
                monthUsedBytes: 0,
                monthlyQuotaGB: 0,
                monthKey: "2026-12"
            ),
            [.lowBattery(12)]
        )

        // Charging clears latch and never alerts while charging
        XCTAssertEqual(
            guardian.evaluateAlerts(
                temperatureC: nil,
                batteryPercent: 10,
                isCharging: true,
                monthUsedBytes: 0,
                monthlyQuotaGB: 0,
                monthKey: "2026-12"
            ),
            []
        )
        XCTAssertEqual(
            guardian.evaluateAlerts(
                temperatureC: nil,
                batteryPercent: 5,
                isCharging: true,
                monthUsedBytes: 0,
                monthlyQuotaGB: 0,
                monthKey: "2026-12"
            ),
            []
        )
        // Latch was cleared while charging, so dropping off charger at 12% alerts again
        XCTAssertEqual(
            guardian.evaluateAlerts(
                temperatureC: nil,
                batteryPercent: 12,
                isCharging: false,
                monthUsedBytes: 0,
                monthlyQuotaGB: 0,
                monthKey: "2026-12"
            ),
            [.lowBattery(12)]
        )

        // 3. Monthly quota thresholds (monthlyQuotaGB = 200)
        let giB: UInt64 = 1_073_741_824
        XCTAssertEqual(
            guardian.evaluateAlerts(
                temperatureC: nil,
                batteryPercent: nil,
                isCharging: false,
                monthUsedBytes: 170 * giB,
                monthlyQuotaGB: 200,
                monthKey: "2026-12"
            ),
            [.quota85(85)]
        )
        XCTAssertEqual(
            guardian.evaluateAlerts(
                temperatureC: nil,
                batteryPercent: nil,
                isCharging: false,
                monthUsedBytes: 172 * giB,
                monthlyQuotaGB: 200,
                monthKey: "2026-12"
            ),
            []
        )
        XCTAssertEqual(
            guardian.evaluateAlerts(
                temperatureC: nil,
                batteryPercent: nil,
                isCharging: false,
                monthUsedBytes: 190 * giB,
                monthlyQuotaGB: 200,
                monthKey: "2026-12"
            ),
            [.quota95(95)]
        )
        XCTAssertEqual(
            guardian.evaluateAlerts(
                temperatureC: nil,
                batteryPercent: nil,
                isCharging: false,
                monthUsedBytes: 195 * giB,
                monthlyQuotaGB: 200,
                monthKey: "2026-12"
            ),
            []
        )

        // Switching monthKey resets level so 170 GiB emits .quota85(85) again
        XCTAssertEqual(
            guardian.evaluateAlerts(
                temperatureC: nil,
                batteryPercent: nil,
                isCharging: false,
                monthUsedBytes: 170 * giB,
                monthlyQuotaGB: 200,
                monthKey: "2027-01"
            ),
            [.quota85(85)]
        )
    }

    func testPublicIPInfoRegionBadge() {
        XCTAssertEqual(PublicIPInfo(countryCode: "cn").regionBadge, "CN")
        XCTAssertEqual(PublicIPInfo(countryCode: "hk").regionBadge, "HK")
        XCTAssertEqual(PublicIPInfo(countryCode: "").regionBadge, "WAN")
        XCTAssertEqual(PublicIPInfo(countryCode: "INVALID").regionBadge, "WAN")
    }
}
