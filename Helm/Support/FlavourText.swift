import Foundation

/// Stupid-funny marketing copy. Keep field labels, errors, and live data elsewhere.
enum FlavourText {

    // MARK: - Overview

    enum Overview {
        static let subtitle = "The App tools For Gregory Lyle Westgarde"
        static let greeting = "Welcome Supreme Leader"
        static let tagline = "The Command Pit"
        static let connectButton = "Plug into the mainfraim"

        static func connectionStatus(_ connected: Int, _ total: Int) -> String {
            "\(connected)/\(total) vendors bribed"
        }

        static let refreshAll = "Refresh everything maybe lagging"
        static let openSettings = "Secret Settings"
        static let exportReport = "Snitch Report"
    }

    // MARK: - Section subtitles (under the nav title)

    static func sectionSubtitle(for kind: ServiceKind) -> String {
        switch kind {
        case .overview:   return Overview.subtitle
        case .analytics:  return "Traffic, engagement, and whether anyone actually cares"
        case .cloudflare: return "How much internet we burnt this week"
        case .supabase:   return "Where the data lives"
        case .appStore:   return "Apple's app opinionation"
        case .eas:        return "Shipping and handling questions"
        case .resend:     return "Emails and shit from resend"
        case .settings:   return "Keys to the kingdom. copy and paste this and we go to jail"
        }
    }

    // MARK: - Overview service cards

    static func serviceCardBlurb(for kind: ServiceKind) -> String {
        switch kind {
        case .appStore:   return "Downloads, builds,"
        case .supabase:   return "Tables, users"
        case .cloudflare: return "Traffic, bandwidth"
        case .eas:        return "Builds, OTAs"
        case .resend:     return "Domains, lists"
        default:          return ""
        }
    }

    // MARK: - Empty / loading / error chrome

    enum States {
        static let loading = "Consulting the oracle…"
        static let failureHeadline = "fucking broken"
        static let actionBarHeader = "CONTROL DECK"

        static func needsSetupBody(for kind: ServiceKind) -> String {
            switch kind {
            case .supabase:
                return "your Supabase keys in here."
            case .cloudflare:
                return "Cloudflare tokens"
            case .appStore:
                return "Apple shit."
            case .eas:
                return "Expo needs an access token."
            case .resend:
                return "Resend wants an API key. "
            default:
                return "Add credentials in Settings. Keychain keeps them."
            }
        }

        static let noTables = "No tables out here."
        static let noDomains = "No domains yet."
        static let easComingSoon = "Build history arrives in Phase 3."
    }

    // MARK: - Mainframe boot sequence

    enum Boot {
        static let footer = "UNAUTHORIZED ACCESS WILL BE GLORIFIED"

        static let lines: [String] = [
            "SKYL MAINFRAME BIOS v9.2 — COLD START",
            "MEMORY CHECK........................ 640K OK",
            "MOUNTING /dev/supabase.............. OK",
            "CLOUDFLARE TUNNEL HANDSHAKE......... OK",
            "DECRYPTING KEYCHAIN VAULT........... OK",
            "LOADING PALANTIR OVERLORD MODULE.... OK",
            "NEURAL LINK TO SUPREME LEADER....... OK",
            "MATRIX RAIN SUBSYSTEM............... ONLINE",
            "AUDITORY MAINFRAME ARRAY............ ONLINE",
            ">>> WELCOME TO THE HELM OF SKYL",
            ">>> PLUGGING INTO THE MAINFRAIM...",
        ]
    }

    // MARK: - Metric tile captions (flavour only — not data labels)

    enum Metrics {
        static let appsInAccount = "gathering dust"
        static let recentReviews = "recent sessions"
        static let expoActor = "who's on hook"
        static let easAccess = "permission slip status"
        static let sendingDomains = "legit-looking URLs"
        static let contactLists = "future recipients"
        static let campaigns = "scheduled bullshit"
        static let authUsersApprox = "we stopped counting"
        static let authUsersTotal = "alive-ish accounts"
        static let tablesInSchema = "things you can break"
        static let postgrest = "API heartbeat"
        static let threatsBlocked = "Threats bounced"
    }
}
