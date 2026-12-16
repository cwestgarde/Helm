import SwiftUI

@MainActor
@Observable
final class SupabaseViewModel {
    var state: LoadState<SupabaseSummary> = .idle

    func load(_ creds: SupabaseCredentials) async {
        guard creds.isConfigured else { state = .needsSetup; return }
        state = .loading
        do {
            state = .loaded(try await SupabaseService(credentials: creds).summary())
        } catch {
            state = .failed(CloudflareViewModel.describe(error))
        }
    }
}

struct SupabaseView: View {
    @Environment(CredentialStore.self) private var store
    @Environment(AppModel.self) private var app
    @Environment(ActionLog.self) private var log
    @Environment(\.openSettings) private var openSettings
    @Environment(\.openURL) private var openURL
    @State private var model = SupabaseViewModel()
    @State private var focusLookupQuery: String?
    @State private var emailTarget: UserLookupResult?
    @State private var defaultFromEmail: String?

    private func actions() -> [ActionButton] {
        ServiceActions.buttons(for: .supabase, store: store) { openURL($0) }
    }

    private var service: SupabaseService { SupabaseService(credentials: store.supabase) }

    var body: some View {
        SectionScaffold(
            kind: .supabase,
            subtitle: FlavourText.sectionSubtitle(for: .supabase),
            status: status,
            isLoading: model.state.isLoading,
            onRefresh: refresh
        ) {
            content
        }
        .task(id: store.supabase) { await model.load(store.supabase) }
        .onChange(of: app.pendingUserLookup) { _, query in
            guard let query, !query.isEmpty else { return }
            focusLookupQuery = query
            app.pendingUserLookup = nil
        }
        .sheet(item: $emailTarget) { user in
            VStack(alignment: .leading, spacing: 16) {
                Text("Email \(user.email)")
                    .font(.headline)
                EmailComposerPanel(
                    defaultFrom: defaultFromEmail,
                    prefillTo: user.email,
                    prefillSubject: "Regarding your \(AppInfo.name) account",
                    prefillBody: "Hi\(user.fullName.map { " \($0)" } ?? ""),\n\n"
                ) { from, to, subject, body in
                    let result = try await ResendService(credentials: store.resend)
                        .sendEmail(from: from, to: to, subject: subject, body: body)
                    log.log("Email sent to \(to) via Resend", symbol: "envelope.fill", level: .success)
                    _ = result
                }
                .task {
                    defaultFromEmail = await ResendService(credentials: store.resend).defaultFromAddress()
                }
            }
            .padding(20)
            .frame(width: 480)
        }
    }

    @ViewBuilder
    private var content: some View {
        switch model.state {
        case .idle, .loading:
            LoadingView()
        case .needsSetup:
            NeedsSetupView(kind: .supabase) { openSettings() }
        case let .failed(message):
            FailureView(message: message, retry: refresh)
        case let .loaded(summary):
            VStack(alignment: .leading, spacing: Theme.cardSpacing) {
                ActionBar(actions: actions(), tint: ServiceKind.supabase.tint)
                UserLookupPanel(
                    schema: summary.schema,
                    resendConfigured: store.resend.isConfigured,
                    onSearch: lookupUser,
                    onRefresh: refreshUser,
                    onSuspend: suspendUser,
                    onAdjustCoins: adjustCoins,
                    onDisableAuth: disableAuth,
                    onFetchFollowGraph: fetchFollowGraph,
                    onFetchTimeline: fetchTimeline,
                    onEmailUser: { emailTarget = $0 },
                    onOpenAuth: {
                        if let url = ServiceLinks.supabaseProject(store, "/auth/users") { openURL(url) }
                    },
                    focusQuery: focusLookupQuery
                )
                UserSegmentsPanel(
                    onLoad: { await service.fetchSegment($0) },
                    onSelectUser: { user in
                        focusLookupQuery = user.email ?? user.username ?? user.id
                    }
                )
                MetricGrid(items: tiles(summary), tint: ServiceKind.supabase.tint)
                tableList(summary)
            }
        }
    }

    private func lookupUser(_ query: String) async -> UserLookupResult? {
        let result = try? await service.lookupUser(query: query)
        if let result {
            log.log("User found: \(result.username.map { "@\($0)" } ?? result.email)", symbol: "person.fill", level: .success)
        }
        return result
    }

    private func fetchTimeline(_ userId: String) async -> [ActivityEvent] {
        await service.fetchActivityTimeline(userId: userId)
    }

    private func refreshUser(_ user: UserLookupResult) async -> UserLookupResult? {
        let q = user.username.map { "@\($0)" } ?? user.email
        return try? await service.lookupUser(query: q)
    }

    private func suspendUser(_ user: UserLookupResult, suspend: Bool) async throws {
        try await service.setModerationStatus(userId: user.id, status: suspend ? "suspended" : "active")
        let label = user.username.map { "@\($0)" } ?? user.email
        log.log("\(suspend ? "Suspended" : "Restored") \(label)", symbol: "hand.raised", level: suspend ? .destructive : .success)
    }

    private func adjustCoins(_ user: UserLookupResult, delta: Int) async throws -> Int {
        let next = try await service.adjustCoinBalance(userId: user.id, delta: delta)
        let label = user.username.map { "@\($0)" } ?? user.email
        log.log("Coins \(delta >= 0 ? "+" : "")\(delta) for \(label) → \(next)", symbol: "bitcoinsign.circle", level: .action)
        return next
    }

    private func disableAuth(_ user: UserLookupResult, disabled: Bool) async throws {
        try await service.setAuthBanned(userId: user.id, banned: disabled)
        let label = user.username.map { "@\($0)" } ?? user.email
        log.log("Auth \(disabled ? "disabled" : "enabled") for \(label)", symbol: "lock.slash", level: disabled ? .destructive : .success)
    }

    private func fetchFollowGraph(_ userId: String, _ direction: FollowDirection) async -> [FollowEdge] {
        await service.fetchFollowGraph(userId: userId, direction: direction)
    }

    private func tiles(_ s: SupabaseSummary) -> [MetricItem] {
        [
            MetricItem(title: "Auth Users", value: "\(s.userCount)\(s.userCountIsApprox ? "+" : "")",
                       caption: s.userCountIsApprox ? FlavourText.Metrics.authUsersApprox : FlavourText.Metrics.authUsersTotal,
                       systemImage: "person.crop.circle.fill"),
            MetricItem(title: "New This Week", value: "\(s.newUsers7d)",
                       caption: "signups · 7d",
                       trend: Double(s.newUsers7d).deltaText(comparedTo: Double(s.newUsersPrior7d))?.0,
                       trendText: Double(s.newUsers7d).deltaText(comparedTo: Double(s.newUsersPrior7d))?.1,
                       systemImage: "person.badge.plus",
                       series: s.signupSeries),
            MetricItem(title: "Tables & Views", value: "\(s.tables.count)",
                       caption: FlavourText.Metrics.tablesInSchema, systemImage: "tablecells.fill"),
            MetricItem(title: "Status", value: s.reachable ? "Online" : "Offline",
                       caption: FlavourText.Metrics.postgrest, systemImage: "bolt.horizontal.fill")
        ]
    }

    private func tableList(_ s: SupabaseSummary) -> some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("TABLES")
                    .font(.system(size: 10, weight: .semibold)).tracking(0.6)
                    .foregroundStyle(Theme.secondaryText)
                if s.tables.isEmpty {
                    Text(FlavourText.States.noTables)
                        .font(.subheadline).foregroundStyle(Theme.tertiaryText)
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 160), spacing: 8)], alignment: .leading, spacing: 8) {
                        ForEach(s.tables, id: \.self) { table in
                            HStack(spacing: 6) {
                                Image(systemName: "tablecells")
                                    .font(.caption2)
                                    .foregroundStyle(ServiceKind.supabase.tint)
                                Text(table).font(.callout).lineLimit(1)
                            }
                        }
                    }
                }
            }
        }
    }

    private var status: (String, StatusPill.Kind)? {
        switch model.state {
        case .loaded: return ("Online", .good)
        case .failed: return ("Error", .bad)
        default: return nil
        }
    }

    private func refresh() { Task { await model.load(store.supabase) } }
}

extension UserLookupResult: Identifiable {}
