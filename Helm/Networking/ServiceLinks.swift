import Foundation

/// Builds deep links into each provider's web console so action buttons can
/// take you straight to the right page when an action isn't performed in-app.
@MainActor
enum ServiceLinks {
    static func supabaseRef(_ c: SupabaseCredentials) -> String {
        if !c.projectRef.isEmpty { return c.projectRef }
        if let host = URL(string: c.projectURL)?.host {
            return host.split(separator: ".").first.map(String.init) ?? ""
        }
        return ""
    }

    static func supabaseProject(_ store: CredentialStore, _ path: String = "") -> URL? {
        let ref = supabaseRef(store.supabase)
        let base = ref.isEmpty
            ? "https://supabase.com/dashboard/projects"
            : "https://supabase.com/dashboard/project/\(ref)\(path)"
        return URL(string: base)
    }

    static func cloudflare() -> URL? { URL(string: "https://dash.cloudflare.com") }

    static func appStore(_ path: String = "/apps") -> URL? {
        URL(string: "https://appstoreconnect.apple.com\(path)")
    }

    static func appStoreTestFlight(_ store: CredentialStore) -> URL? {
        let id = store.appStore.appAppleId
        return id.isEmpty ? appStore() : URL(string: "https://appstoreconnect.apple.com/apps/\(id)/testflight/ios")
    }

    static func expo(_ store: CredentialStore, _ path: String = "") -> URL? {
        let owner = store.eas.accountName
        let base = owner.isEmpty ? "https://expo.dev" : "https://expo.dev/accounts/\(owner)\(path)"
        return URL(string: base)
    }

    static func resend(_ path: String = "/overview") -> URL? {
        URL(string: "https://resend.com\(path)")
    }
}
