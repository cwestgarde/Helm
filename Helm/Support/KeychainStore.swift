import Foundation
import Security

struct KeychainReadResult {
    var items: [String: Data] = [:]
    var status: OSStatus = errSecSuccess
    var foundAccounts: [String] = []
}

/// Thin wrapper over the macOS Keychain for storing sensitive API credentials.
enum KeychainStore {
    static let service = Bundle.main.bundleIdentifier ?? "com.managerialapp.helm"

    private static let knownAccounts = ["credentials.v1", "supabase", "cloudflare", "appstore", "eas", "resend"]

    @discardableResult
    static func set(_ data: Data, for account: String) -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]

        let update: [String: Any] = [kSecValueData as String: data]
        let updateStatus = SecItemUpdate(query as CFDictionary, update as CFDictionary)
        if updateStatus == errSecSuccess { return true }
        guard updateStatus == errSecItemNotFound else { return false }

        var add = query
        add[kSecValueData as String] = data
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        return SecItemAdd(add as CFDictionary, nil) == errSecSuccess
    }

    static func setCodable<T: Encodable>(_ value: T, for account: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        set(data, for: account)
    }

    @discardableResult
    static func remove(_ account: String) -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        return SecItemDelete(query as CFDictionary) == errSecSuccess
    }

    /// Reads all known credential accounts one at a time — avoids batch-query errSecParam (-50).
    static func readAll(allowUI: Bool) -> KeychainReadResult {
        var result = KeychainReadResult()
        for account in knownAccounts {
            if let data = readOne(account: account, allowUI: allowUI) {
                result.items[account] = data
                result.foundAccounts.append(account)
            }
        }
        result.status = result.items.isEmpty ? errSecItemNotFound : errSecSuccess
        return result
    }

    /// Single-item read — the most reliable Keychain query shape on macOS.
    static func readOne(account: String, allowUI: Bool) -> Data? {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        query[kSecUseAuthenticationUI as String] = allowUI
            ? kSecUseAuthenticationUIAllow
            : kSecUseAuthenticationUIFail

        var item: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess else { return nil }
        return item as? Data
    }

    /// Reads one account via `/usr/bin/security` — triggers the macOS trust dialog on debug builds.
    static func readAccountViaCLI(_ account: String) -> Data? {
        let process = Process()
        let output = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/security")
        process.arguments = ["find-generic-password", "-s", service, "-a", account, "-w"]
        process.standardOutput = output
        process.standardError = Pipe()
        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            return nil
        }
        guard process.terminationStatus == 0 else { return nil }
        let raw = output.fileHandleForReading.readDataToEndOfFile()
        guard let text = String(data: raw, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines),
              !text.isEmpty else { return nil }
        return Data(text.utf8)
    }
}
