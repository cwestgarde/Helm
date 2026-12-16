import SwiftUI
import Observation

struct BoardAttentionItem: Identifiable {
    let id: String
    var title: String
    var detail: String
    var symbol: String
    var severity: AttentionSeverity

    enum AttentionSeverity { case none, info, warn }
}

@MainActor
@Observable
final class BoardRoomModel {
    var supabase = SupabaseService.BusinessMetrics()
    var appStore = AppStoreBusinessDetail(buildNeedsAttention: false)
    var resendDomainsUnverified = 0
    var isLoading = false
    var lastUpdated: Date?
    var supabaseOnline = false
    var appStoreOnline = false

    var attentionItems: [BoardAttentionItem] {
        var items: [BoardAttentionItem] = []
        if supabase.suspendedCount > 0 {
            items.append(.init(id: "suspended", title: "Suspended users",
                               detail: "\(supabase.suspendedCount) account\(supabase.suspendedCount == 1 ? "" : "s")",
                               symbol: "hand.raised.fill", severity: .warn))
        }
        if supabase.ghostCount > 0 {
            items.append(.init(id: "ghosts", title: "Ghost accounts",
                               detail: "\(supabase.ghostCount) signed up, never posted",
                               symbol: "figure.walk", severity: .info))
        }
        if appStore.buildNeedsAttention {
            items.append(.init(id: "build", title: "Build needs attention",
                               detail: "\(appStore.latestBuildVersion ?? "—") · \(appStore.latestBuildState ?? "unknown")",
                               symbol: "hammer.fill", severity: .warn))
        }
        if resendDomainsUnverified > 0 {
            items.append(.init(id: "resend", title: "Email domains",
                               detail: "\(resendDomainsUnverified) unverified domain\(resendDomainsUnverified == 1 ? "" : "s")",
                               symbol: "envelope.badge.fill", severity: .warn))
        }
        if items.isEmpty {
            items.append(.init(id: "clear", title: "All clear",
                               detail: "No business issues flagged right now",
                               symbol: "checkmark.seal.fill", severity: .none))
        }
        return items
    }

    var growthSummary: String {
        let delta = Double(supabase.newUsers7d).deltaText(comparedTo: Double(supabase.newUsersPrior7d))
        let pct = delta?.1 ?? "no prior week data"
        return "\(supabase.newUsers7d) new users this week — \(pct)"
    }

    var engagementSummary: String {
        "\(supabase.activeUsers7d) active users · \(supabase.posts7d) posts · \(supabase.likes7d) likes · \(supabase.comments7d) comments (7d)"
    }

    enum ExecutiveMood {
        case bullish, steady, caution

        var label: String {
            switch self {
            case .bullish: return "BULLISH"
            case .steady: return "STEADY"
            case .caution: return "CAUTION"
            }
        }

        var symbol: String {
            switch self {
            case .bullish: return "arrow.up.right.circle.fill"
            case .steady: return "equal.circle.fill"
            case .caution: return "exclamationmark.triangle.fill"
            }
        }
    }

    struct StackReadinessItem: Identifiable {
        let id: String
        var name: String
        var symbol: String
        var online: Bool
        var detail: String
    }

    /// 0–100 composite score for the executive pulse ring.
    var executivePulseScore: Int {
        var score = 62
        if supabase.newUsers7d > supabase.newUsersPrior7d { score += 14 }
        else if supabase.newUsers7d < supabase.newUsersPrior7d { score -= 10 }
        if supabase.activeUsers7d > 0 { score += min(supabase.activeUsers7d / 5, 12) }
        if let rating = appStore.averageRating {
            if rating >= 4.5 { score += 10 }
            else if rating < 3.5 { score -= 12 }
        }
        let warnCount = attentionItems.filter { $0.severity == .warn }.count
        score -= warnCount * 9
        if attentionItems.contains(where: { $0.id == "clear" }) { score += 6 }
        return min(max(score, 12), 98)
    }

    var executiveMood: ExecutiveMood {
        let score = executivePulseScore
        let hasWarn = attentionItems.contains { $0.severity == .warn }
        if score >= 78 && !hasWarn { return .bullish }
        if score < 55 || warnCount >= 2 { return .caution }
        return .steady
    }

    private var warnCount: Int { attentionItems.filter { $0.severity == .warn }.count }

    var executiveHeadline: String {
        switch executiveMood {
        case .bullish: return "Business momentum is strong"
        case .steady: return "Operations holding steady"
        case .caution: return "Leadership attention recommended"
        }
    }

    var executiveSubline: String {
        let delta = Double(supabase.newUsers7d).deltaText(comparedTo: Double(supabase.newUsersPrior7d))
        let trend = delta?.1 ?? "flat week-over-week"
        let rating = appStore.averageRating.map { String(format: "%.1f★", $0) } ?? "no rating"
        return "+\(supabase.newUsers7d) signups (\(trend)) · \(supabase.activeUsers7d) active · \(rating) App Store"
    }

    var strategicPriorities: [String] {
        var items: [String] = []
        if supabase.newUsers7d > supabase.newUsersPrior7d && supabase.newUsers7d > 0 {
            items.append("Capitalize on signup momentum — \(supabase.newUsers7d) new users this week")
        }
        if supabase.ghostCount > 5 {
            items.append("Convert \(supabase.ghostCount) ghost accounts into first-time posters")
        }
        if appStore.buildNeedsAttention {
            items.append("Unblock App Store build \(appStore.latestBuildVersion ?? "—") before next release window")
        }
        if let rating = appStore.averageRating, rating < 4.0, let count = appStore.reviewCount, count > 0 {
            items.append("Address App Store sentiment — \(String(format: "%.1f", rating)) across \(count) reviews")
        }
        if resendDomainsUnverified > 0 {
            items.append("Verify \(resendDomainsUnverified) Resend domain\(resendDomainsUnverified == 1 ? "" : "s") for outbound comms")
        }
        if supabase.suspendedCount > 0 {
            items.append("Review \(supabase.suspendedCount) suspended account\(supabase.suspendedCount == 1 ? "" : "s")")
        }
        if items.isEmpty {
            items.append("No urgent strategic shifts — maintain course and monitor weekly KPIs")
            items.append("Keep engagement loops tight while signup velocity stays healthy")
        }
        return Array(items.prefix(3))
    }

    func stackReadiness(resendConfigured: Bool) -> [StackReadinessItem] {
        [
            .init(id: "supabase", name: "Users & Data", symbol: "cylinder.fill",
                  online: supabaseOnline, detail: supabaseOnline ? "\(supabase.totalUsers) users indexed" : "not connected"),
            .init(id: "appstore", name: "App Store", symbol: "app.badge.fill",
                  online: appStoreOnline, detail: appStoreOnline ? (appStore.appName ?? "connected") : "not connected"),
            .init(id: "resend", name: "Email", symbol: "envelope.fill",
                  online: resendConfigured && resendDomainsUnverified == 0,
                  detail: resendConfigured
                    ? (resendDomainsUnverified == 0 ? "domains verified" : "\(resendDomainsUnverified) domain\(resendDomainsUnverified == 1 ? "" : "s") pending")
                    : "not configured")
        ]
    }

    func loadAll(_ store: CredentialStore) async {
        isLoading = true
        supabase = SupabaseService.BusinessMetrics()
        appStore = AppStoreBusinessDetail(buildNeedsAttention: false)
        resendDomainsUnverified = 0
        supabaseOnline = false
        appStoreOnline = false

        async let a: Void = loadSupabase(store)
        async let b: Void = loadAppStore(store)
        async let c: Void = loadResend(store)
        _ = await (a, b, c)

        lastUpdated = Date()
        isLoading = false
    }

    func executiveBrief() -> String {
        let delta = Double(supabase.newUsers7d).deltaText(comparedTo: Double(supabase.newUsersPrior7d))
        let trend = delta?.1 ?? "—"
        let rating = appStore.averageRating.map { String(format: "%.1f★", $0) } ?? "—"
        let reviews = appStore.reviewCount.map { "\($0) reviews" } ?? "no reviews"
        let build = [appStore.latestBuildVersion, appStore.latestBuildState?.capitalized]
            .compactMap { $0 }.joined(separator: " · ")

        var lines = [
            "\(AppInfo.name) — Executive Brief",
            "Generated \(Date().formatted(date: .abbreviated, time: .shortened))",
            "",
            "PULSE     \(executiveMood.label) · score \(executivePulseScore)/100",
            "VERDICT   \(executiveHeadline)",
            "",
            "USERS     \(supabase.totalUsers)\(supabase.usersApprox ? "+" : "") total · +\(supabase.newUsers7d) this week (\(trend))",
            "ENGAGED   \(engagementSummary)",
            "APP STORE \(rating) (\(reviews)) · Build \(build.isEmpty ? "—" : build)",
            "",
            "PRIORITIES"
        ]
        for (i, p) in strategicPriorities.enumerated() {
            lines.append("\(i + 1). \(p)")
        }
        lines.append("")
        lines.append("ATTENTION")
        for item in attentionItems where item.id != "clear" {
            lines.append("· \(item.title): \(item.detail)")
        }
        if attentionItems.contains(where: { $0.id == "clear" }) {
            lines.append("· Nothing flagged — business looks healthy")
        }
        return lines.joined(separator: "\n")
    }

    private func loadSupabase(_ store: CredentialStore) async {
        guard store.supabase.isConfigured else { return }
        supabase = await SupabaseService(credentials: store.supabase).businessMetrics()
        supabaseOnline = true
    }

    private func loadAppStore(_ store: CredentialStore) async {
        guard store.appStore.isConfigured else { return }
        do {
            appStore = try await AppStoreConnectService(credentials: store.appStore).businessDetail()
            appStoreOnline = true
        } catch {
            appStoreOnline = false
        }
    }

    private func loadResend(_ store: CredentialStore) async {
        guard store.resend.isConfigured else { return }
        guard let summary = try? await ResendService(credentials: store.resend).summary() else { return }
        resendDomainsUnverified = summary.domains.filter { $0.status.lowercased() != "verified" }.count
    }
}
