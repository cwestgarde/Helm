import SwiftUI

/// Builds the clearly-named action buttons for each service. Every button is
/// functional: it either performs an in-app action or opens the exact web
/// console page for that task.
@MainActor
enum ServiceActions {
    static func buttons(for kind: ServiceKind,
                        store: CredentialStore,
                        open: @escaping (URL) -> Void) -> [ActionButton] {

        func link(_ title: String, _ symbol: String, _ style: ActionButton.Style, _ url: URL?) -> ActionButton {
            ActionButton(title: title, symbol: symbol, style: style) {
                if let url { open(url) }
            }
        }

        switch kind {
        case .cloudflare:
            return [
                link("Open Dashboard", "safari", .primary, ServiceLinks.cloudflare()),
                link("Analytics", "chart.bar", .secondary, ServiceLinks.cloudflare())
            ]
        case .supabase:
            return [
                link("Open Dashboard", "safari", .primary, ServiceLinks.supabaseProject(store)),
                link("SQL Editor", "terminal", .secondary, ServiceLinks.supabaseProject(store, "/sql/new")),
                link("Auth Users", "person.2", .secondary, ServiceLinks.supabaseProject(store, "/auth/users"))
            ]
        case .appStore:
            return [
                link("App Store Connect", "safari", .primary, ServiceLinks.appStore()),
                link("TestFlight", "airplane", .secondary, ServiceLinks.appStoreTestFlight(store)),
                link("Reviews", "star.bubble", .secondary, ServiceLinks.appStore())
            ]
        case .eas:
            return [
                link("Open Expo", "safari", .primary, ServiceLinks.expo(store)),
                link("Builds", "hammer", .secondary, ServiceLinks.expo(store, "/projects")),
                link("Updates", "arrow.triangle.2.circlepath", .secondary, ServiceLinks.expo(store, "/projects"))
            ]
        case .resend:
            return [
                link("Open Resend", "safari", .primary, ServiceLinks.resend()),
                link("Broadcasts", "megaphone", .secondary, ServiceLinks.resend("/broadcasts")),
                link("Domains", "globe", .secondary, ServiceLinks.resend("/domains"))
            ]
        default:
            return []
        }
    }
}
