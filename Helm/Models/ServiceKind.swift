import SwiftUI

/// Every navigable section in the app. The five services plus Overview/Settings.
enum ServiceKind: String, CaseIterable, Identifiable, Hashable {
    case overview
    case analytics
    case appStore
    case supabase
    case cloudflare
    case eas
    case resend
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .overview:   return "Overview"
        case .analytics:  return "Analytics"
        case .appStore:   return "App Store"
        case .supabase:   return "Supabase"
        case .cloudflare: return "Cloudflare"
        case .eas:        return "Expo / EAS"
        case .resend:     return "Resend"
        case .settings:   return "Settings"
        }
    }

    var symbol: String {
        switch self {
        case .overview:   return "square.grid.2x2.fill"
        case .analytics:  return "chart.xyaxis.line"
        case .appStore:   return "app.badge.fill"
        case .supabase:   return "cylinder.split.1x2.fill"
        case .cloudflare: return "cloud.fill"
        case .eas:        return "shippingbox.fill"
        case .resend:     return "envelope.fill"
        case .settings:   return "gearshape.fill"
        }
    }

    var tint: Color {
        switch self {
        case .overview:   return .info
        case .analytics:  return .skylCyan
        case .appStore:   return Color(red: 0.39, green: 0.55, blue: 0.96)
        case .supabase:   return Color(red: 0.24, green: 0.78, blue: 0.51)
        case .cloudflare: return Color(red: 0.95, green: 0.58, blue: 0.16)
        case .eas:        return Color(red: 0.40, green: 0.36, blue: 0.95)
        case .resend:     return Color(red: 0.55, green: 0.55, blue: 0.60)
        case .settings:   return Color.gray
        }
    }

    /// Services that represent an external integration (excludes Overview/Settings).
    static var services: [ServiceKind] { [.appStore, .supabase, .cloudflare, .eas, .resend] }
}
