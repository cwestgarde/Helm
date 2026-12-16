import SwiftUI
import Observation

/// All credentials in one blob — stored on disk (reliable) and Keychain (when trusted).
struct CredentialBundle: Codable, Equatable {
    var supabase: SupabaseCredentials = .init()
    var cloudflare: CloudflareCredentials = .init()
    var appStore: AppStoreConnectCredentials = .init()
    var eas: EASCredentials = .init()
    var resend: ResendCredentials = .init()
}

/// Observable source of truth for all service credentials.
@MainActor
@Observable
final class CredentialStore {
    private static let bundleKey = "credentials.v1"
    private static let legacyKeys = ["supabase", "cloudflare", "appstore", "eas", "resend"]

    var supabase: SupabaseCredentials = .init()
    var cloudflare: CloudflareCredentials = .init()
    var appStore: AppStoreConnectCredentials = .init()
    var eas: EASCredentials = .init()
    var resend: ResendCredentials = .init()

    private(set) var isKeychainLoaded = false
    private(set) var lastKeychainStatus: String?

    private var persisted = CredentialBundle()

    /// Load credentials after the window is on screen. File store is tried first.
    func loadFromKeychain() {
        guard !isKeychainLoaded else { return }
        apply(loadCredentials(allowUI: true))
        isKeychainLoaded = true
    }

    var hasAnyConfigured: Bool {
        ServiceKind.services.contains { isConfigured($0) }
    }

    func isConfigured(_ kind: ServiceKind) -> Bool {
        switch kind {
        case .appStore:   return appStore.isConfigured
        case .supabase:   return supabase.isConfigured
        case .cloudflare: return cloudflare.isConfigured
        case .eas:        return eas.isConfigured
        case .resend:     return resend.isConfigured
        default:          return true
        }
    }

    /// Retry loading — tries Keychain with UI, then the `security` CLI which
    /// actually shows the macOS trust dialog on debug builds.
    func retryKeychainLoad() {
        isKeychainLoaded = false
        apply(loadCredentials(allowUI: true))
        isKeychainLoaded = true
    }

    func saveAll() {
        guard isKeychainLoaded else { return }
        let current = currentBundle()
        guard current != persisted else { return }
        CredentialFileStore.save(current)
        KeychainStore.setCodable(current, for: Self.bundleKey)
        persisted = current
    }

    // MARK: - Private

    private func currentBundle() -> CredentialBundle {
        CredentialBundle(supabase: supabase, cloudflare: cloudflare,
                         appStore: appStore, eas: eas, resend: resend)
    }

    private func apply(_ bundle: CredentialBundle) {
        supabase = bundle.supabase
        cloudflare = bundle.cloudflare
        appStore = bundle.appStore
        eas = bundle.eas
        resend = bundle.resend
        persisted = bundle
        if hasAnyConfigured {
            CredentialFileStore.save(bundle)
        }
    }

    private func loadCredentials(allowUI: Bool) -> CredentialBundle {
        // 1. File store — always works, survives debug rebuilds.
        if let file = CredentialFileStore.load(CredentialBundle.self), fileHasData(file) {
            lastKeychainStatus = "Loaded from Application Support."
            return file
        }

        // 2. Keychain API — silent first, then with UI.
        var read = KeychainStore.readAll(allowUI: false)
        if read.items.isEmpty && allowUI {
            read = KeychainStore.readAll(allowUI: true)
        }

        if !read.items.isEmpty {
            let (bundle, decodeError) = Self.decodeBundle(from: read.items)
            if fileHasData(bundle) {
                lastKeychainStatus = "Keychain OK — \(read.foundAccounts.joined(separator: ", "))"
                return bundle
            }
            if let decodeError {
                lastKeychainStatus = decodeError
                return CredentialBundle()
            }
        }

        // 3. security CLI fallback when API read fails (common on debug builds).
        if allowUI {
            let cli = loadViaSecurityCLI()
            if fileHasData(cli) { return cli }
        }

        lastKeychainStatus = statusText(read)
        return CredentialBundle()
    }

    private func loadViaSecurityCLI() -> CredentialBundle {
        lastKeychainStatus = "Asking macOS via security CLI…"
        var items: [String: Data] = [:]
        for account in Self.legacyKeys + [Self.bundleKey] {
            if let data = KeychainStore.readAccountViaCLI(account) {
                items[account] = data
            }
        }
        guard !items.isEmpty else {
            lastKeychainStatus = "CLI read failed — open Keychain Access and allow all apps, or re-enter keys."
            return currentBundle()
        }
        let (bundle, decodeError) = Self.decodeBundle(from: items)
        if fileHasData(bundle) {
            lastKeychainStatus = "Recovered \(items.count) item(s) from Keychain."
        } else {
            lastKeychainStatus = decodeError ?? "Keychain returned data but nothing decoded — re-enter keys once."
        }
        return bundle
    }

    private func fileHasData(_ bundle: CredentialBundle) -> Bool {
        bundle.supabase.isConfigured || bundle.cloudflare.isConfigured
            || bundle.appStore.isConfigured || bundle.eas.isConfigured || bundle.resend.isConfigured
    }

    private func statusText(_ read: KeychainReadResult) -> String {
        if !read.items.isEmpty {
            return "Found \(read.foundAccounts.joined(separator: ", ")) in Keychain but could not decode — tap Retry or re-enter keys."
        }
        if read.status == errSecItemNotFound { return "No Keychain entries found — enter keys in Settings." }
        if read.status == -50 { return "Keychain query failed (err -50) — tap Retry or re-enter keys." }
        if read.status == errSecInteractionNotAllowed { return "Keychain blocked — tap Retry to allow access." }
        return "Keychain err \(read.status) — tap Retry or re-enter keys in Settings."
    }

    private static func decodeBundle(from items: [String: Data]) -> (CredentialBundle, String?) {
        let decoder = JSONDecoder()

        if let data = items[bundleKey] {
            do {
                let bundle = try decoder.decode(CredentialBundle.self, from: data)
                return (bundle, nil)
            } catch {
                return (CredentialBundle(), "Keychain decode failed — \(error.localizedDescription)")
            }
        }

        var bundle = CredentialBundle()
        var hadLegacy = false

        if let data = items["supabase"], let v = try? decoder.decode(SupabaseCredentials.self, from: data), v.isConfigured {
            bundle.supabase = v; hadLegacy = true
        }
        if let data = items["cloudflare"], let v = try? decoder.decode(CloudflareCredentials.self, from: data), v.isConfigured {
            bundle.cloudflare = v; hadLegacy = true
        }
        if let data = items["appstore"], let v = try? decoder.decode(AppStoreConnectCredentials.self, from: data), v.isConfigured {
            bundle.appStore = v; hadLegacy = true
        }
        if let data = items["eas"], let v = try? decoder.decode(EASCredentials.self, from: data), v.isConfigured {
            bundle.eas = v; hadLegacy = true
        }
        if let data = items["resend"], let v = try? decoder.decode(ResendCredentials.self, from: data), v.isConfigured {
            bundle.resend = v; hadLegacy = true
        }

        if hadLegacy {
            KeychainStore.setCodable(bundle, for: bundleKey)
            CredentialFileStore.save(bundle)
            for key in legacyKeys { KeychainStore.remove(key) }
        }

        return (bundle, nil)
    }
}
