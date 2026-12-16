import SwiftUI
import Observation

enum ServiceState {
    case offline, connecting, online, error

    var color: Color {
        switch self {
        case .offline:    return Color.secondary
        case .connecting: return Color.warning
        case .online:     return Color.positive
        case .error:      return Color.negative
        }
    }

    var label: String {
        switch self {
        case .offline:    return "OFFLINE"
        case .connecting: return "LINKING"
        case .online:     return "ONLINE"
        case .error:      return "ERROR"
        }
    }
}

@MainActor
@Observable
final class OverviewModel {
    struct Metrics {
        var requests7d = 0.0
        var uniques7d = 0.0
        var threats7d = 0.0
        var bandwidth7d = 0.0
        var requestSeries: [SeriesPoint] = []
        var uniqueSeries: [SeriesPoint] = []
        var requestsPrior7d = 0.0
        var uniquesPrior7d = 0.0
        var threatsPrior7d = 0.0

        var users = 0
        var usersApprox = false
        var tables = 0
        var newUsers7d = 0
        var newUsersPrior7d = 0
        var signupSeries: [SeriesPoint] = []

        var apps = 0
        var avgRating = 0.0
        var reviewCount = 0
        var latestBuild: String?
        var latestBuildState: String?

        var domainsTotal = 0
        var domainsVerified = 0

        var easAccount = ""
        var easConnected = false
    }

    var metrics = Metrics()
    var status: [ServiceKind: ServiceState] = [:]
    var healthProbes: [HealthProbe] = []
    var isLoading = false
    var isPinging = false
    var lastUpdated: Date?

    var onlineCount: Int { ServiceKind.services.filter { status[$0] == .online }.count }

    func state(_ kind: ServiceKind) -> ServiceState { status[kind] ?? .offline }

    func loadAll(_ store: CredentialStore, includeHealthPing: Bool = true) async {
        isLoading = true

        // Show "linking" state in one batch — one SwiftUI redraw instead of 5.
        var initialStatus: [ServiceKind: ServiceState] = [:]
        for kind in ServiceKind.services {
            initialStatus[kind] = store.isConfigured(kind) ? .connecting : .offline
        }
        status = initialStatus
        metrics = Metrics()

        // Fetch everything off-main concurrently, collecting results as plain
        // value types so the @Observable properties only get touched once at the end.
        async let cfResult    = fetchCloudflare(store)
        async let sbResult    = fetchSupabase(store)
        async let asResult    = fetchAppStore(store)
        async let resResult   = fetchResend(store)
        async let easResult   = fetchEAS(store)

        let (cf, sb, as_, res, eas) = await (cfResult, sbResult, asResult, resResult, easResult)

        // Single batch assignment — one SwiftUI observation notification.
        var m = Metrics()
        var s: [ServiceKind: ServiceState] = [:]

        // Cloudflare
        switch cf {
        case .success(let d):
            m.requests7d      = d.requests7d
            m.uniques7d       = d.uniques7d
            m.threats7d       = d.threats7d
            m.bandwidth7d     = d.bandwidth7d
            m.requestSeries   = d.dailyRequests
            m.uniqueSeries    = d.dailyUniques
            m.requestsPrior7d = d.requestsPrior7d
            m.uniquesPrior7d  = d.uniquesPrior7d
            m.threatsPrior7d  = d.threatsPrior7d
            s[.cloudflare]    = .online
        case .failure:
            s[.cloudflare]    = .error
        case .unconfigured:
            s[.cloudflare]    = .offline
        }

        // Supabase
        switch sb {
        case .success(let d):
            m.users           = d.userCount
            m.usersApprox     = d.userCountIsApprox
            m.tables          = d.tables.count
            m.newUsers7d      = d.newUsers7d
            m.newUsersPrior7d = d.newUsersPrior7d
            m.signupSeries    = d.signupSeries
            s[.supabase]      = .online
        case .failure:
            s[.supabase]      = .error
        case .unconfigured:
            s[.supabase]      = .offline
        }

        // App Store
        switch as_ {
        case .success(let d):
            m.apps            = d.apps.count
            m.avgRating       = d.averageRating ?? 0
            m.reviewCount     = d.reviewSampleCount ?? 0
            m.latestBuild     = d.latestBuildVersion
            m.latestBuildState = d.latestBuildState
            s[.appStore]      = .online
        case .failure:
            s[.appStore]      = .error
        case .unconfigured:
            s[.appStore]      = .offline
        }

        // Resend
        switch res {
        case .success(let d):
            m.domainsTotal    = d.domains.count
            m.domainsVerified = d.domains.filter { $0.status.lowercased() == "verified" }.count
            s[.resend]        = .online
        case .failure:
            s[.resend]        = .error
        case .unconfigured:
            s[.resend]        = .offline
        }

        // EAS
        switch eas {
        case .success(let d):
            m.easAccount      = d.account
            m.easConnected    = d.connected
            s[.eas]           = d.connected ? .online : .error
        case .failure:
            s[.eas]           = .error
        case .unconfigured:
            s[.eas]           = .offline
        }

        // One write — one redraw.
        metrics     = m
        status      = s
        lastUpdated = Date()
        isLoading   = false

        if includeHealthPing { await pingHealth(store) }
    }

    func pingHealth(_ store: CredentialStore) async {
        isPinging = true
        healthProbes = await HealthCheckService(
            supabase: store.supabase,
            cloudflare: store.cloudflare,
            resend: store.resend
        ).runAll()
        isPinging = false
    }

    // MARK: - Off-main fetchers (return plain Result values, no @Observable touches)

    private enum FetchResult<T> {
        case unconfigured
        case success(T)
        case failure(Error)
    }

    private func fetchCloudflare(_ store: CredentialStore) async -> FetchResult<CloudflareSummary> {
        guard store.cloudflare.isConfigured else { return .unconfigured }
        do    { return .success(try await CloudflareService(credentials: store.cloudflare).summary()) }
        catch { return .failure(error) }
    }

    private func fetchSupabase(_ store: CredentialStore) async -> FetchResult<SupabaseSummary> {
        guard store.supabase.isConfigured else { return .unconfigured }
        do    { return .success(try await SupabaseService(credentials: store.supabase).summary()) }
        catch { return .failure(error) }
    }

    private func fetchAppStore(_ store: CredentialStore) async -> FetchResult<AppStoreSummary> {
        guard store.appStore.isConfigured else { return .unconfigured }
        do    { return .success(try await AppStoreConnectService(credentials: store.appStore).summary()) }
        catch { return .failure(error) }
    }

    private func fetchResend(_ store: CredentialStore) async -> FetchResult<ResendSummary> {
        guard store.resend.isConfigured else { return .unconfigured }
        do    { return .success(try await ResendService(credentials: store.resend).summary()) }
        catch { return .failure(error) }
    }

    private func fetchEAS(_ store: CredentialStore) async -> FetchResult<EASSummary> {
        guard store.eas.isConfigured else { return .unconfigured }
        do    { return .success(try await EASService(credentials: store.eas).summary()) }
        catch { return .failure(error) }
    }

    func reportText() -> String {
        func line(_ kind: ServiceKind, _ detail: String) -> String {
            "\(kind.title.padding(toLength: 14, withPad: " ", startingAt: 0)) \(state(kind).label.padding(toLength: 8, withPad: " ", startingAt: 0)) \(detail)"
        }
        var lines = [
            "\(AppInfo.name) — Stack Report",
            "Generated \(Date().formatted(date: .abbreviated, time: .shortened))",
            "Connected: \(onlineCount)/\(ServiceKind.services.count)",
            "Health: \(healthProbes.filter(\.ok).count)/\(healthProbes.count) green",
            ""
        ]
        lines.append(line(.cloudflare, "\(metrics.requests7d.compact) req · \(metrics.uniques7d.compact) visitors · \(metrics.threats7d.compact) threats (7d)"))
        lines.append(line(.supabase, "\(metrics.users)\(metrics.usersApprox ? "+" : "") users · \(metrics.newUsers7d) new this wk"))
        lines.append(line(.appStore, "\(metrics.apps) apps · build \(metrics.latestBuild ?? "—")"))
        lines.append(line(.eas, metrics.easConnected ? metrics.easAccount : "not linked"))
        lines.append(line(.resend, "\(metrics.domainsVerified)/\(metrics.domainsTotal) domains verified"))
        return lines.joined(separator: "\n")
    }
}
