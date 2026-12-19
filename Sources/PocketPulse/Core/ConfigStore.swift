import Foundation
import Security

public enum ConfigStore {
    private static let service = "com.pocketpulse.nc03"
    private static let account = "admin_password"

    private static var secretFileURL: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = appSupport.appendingPathComponent("PocketPulse", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent(".nc03_auth_token")
    }

    public static func clearPassword() {
        let url = secretFileURL
        if FileManager.default.fileExists(atPath: url.path) {
            try? FileManager.default.removeItem(at: url)
        }
        deleteLegacyKeychainItem()
    }

    private static func deleteLegacyKeychainItem() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
    }

    public static func savePassword(_ password: String) {
        if password.isEmpty {
            clearPassword()
            return
        }
        guard let data = password.data(using: .utf8) else { return }
        let encoded = data.base64EncodedData()
        let targetURL = secretFileURL
        let dirURL = targetURL.deletingLastPathComponent()
        let tmpURL = dirURL.appendingPathComponent(".nc03_auth_token.tmp.\(UUID().uuidString)")
        defer {
            if FileManager.default.fileExists(atPath: tmpURL.path) {
                try? FileManager.default.removeItem(at: tmpURL)
            }
        }
        let created = FileManager.default.createFile(
            atPath: tmpURL.path,
            contents: encoded,
            attributes: [.posixPermissions: 0o600]
        )
        guard created else { return }
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: tmpURL.path)
        if FileManager.default.fileExists(atPath: targetURL.path) {
            _ = try? FileManager.default.replaceItemAt(targetURL, withItemAt: tmpURL)
        } else {
            do {
                try FileManager.default.moveItem(at: tmpURL, to: targetURL)
            } catch {
                _ = try? FileManager.default.replaceItemAt(targetURL, withItemAt: tmpURL)
            }
        }
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: targetURL.path)
    }

    public static func loadPassword() -> String? {
        if let encoded = try? Data(contentsOf: secretFileURL),
           let decoded = Data(base64Encoded: encoded),
           let str = String(data: decoded, encoding: .utf8),
           !str.isEmpty {
            return str
        }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
            kSecUseAuthenticationUI as String: kSecUseAuthenticationUISkip
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecSuccess,
           let data = result as? Data,
           let str = String(data: data, encoding: .utf8),
           !str.isEmpty {
            savePassword(str)
            deleteLegacyKeychainItem()
            return str
        }
        return nil
    }
}
