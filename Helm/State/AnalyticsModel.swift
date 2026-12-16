import SwiftUI
import Observation

@MainActor
@Observable
final class AnalyticsModel {
    var period: AnalyticsPeriod = .daily
    var category: AnalyticsCategory = .all
    var metrics: [AnalyticsMetric] = []
    var isLoading = false
    var lastUpdated: Date?
    var loadError: String?

    private var cfData: CloudflareAnalytics?
    private var sbData: SupabaseAnalytics?
    private var reviewData: AppStoreReviewAnalytics?
    private var cfConfigured = false
    private var sbConfigured = false
    private var asConfigured = false

    var visibleMetrics: [AnalyticsMetric] {
        let filtered = category == .all
            ? metrics
            : metrics.filter { $0.category == category }
        return filtered.sorted { $0.total > $1.total }
    }

    func load(_ store: CredentialStore) async {
        isLoading = true
        loadError = nil
        let days = AnalyticsPeriod.maxFetchDays

        cfConfigured = store.cloudflare.isConfigured
        sbConfigured = store.supabase.isConfigured
        asConfigured = store.appStore.isConfigured

        if cfConfigured {
            cfData = try? await CloudflareService(credentials: store.cloudflare).analytics(days: days)
        } else {
            cfData = nil
        }

        if sbConfigured {
            sbData = await SupabaseService(credentials: store.supabase).analytics(days: days)
        } else {
            sbData = nil
        }

        if asConfigured {
            reviewData = try? await AppStoreConnectService(credentials: store.appStore).reviewAnalytics(days: days)
        } else {
            reviewData = nil
        }

        rebuildMetrics()
        lastUpdated = Date()
        isLoading = false
    }

    func rebucket() {
        rebuildMetrics()
    }

    // MARK: - Rebuild

    private func rebuildMetrics() {
        var built: [AnalyticsMetric] = []

        if cfConfigured, let cf = cfData {
            built.append(contentsOf: cloudflareMetrics(cf))
        } else if !cfConfigured {
            built.append(placeholder(id: "cf-visitors", title: "Unique Visitors", category: .visitors,
                                     symbol: "person.2.fill", tint: ServiceKind.cloudflare.tint, source: "Cloudflare"))
            built.append(placeholder(id: "cf-requests", title: "CDN Requests", category: .resources,
                                     symbol: "arrow.left.arrow.right", tint: ServiceKind.cloudflare.tint, source: "Cloudflare"))
        }

        if sbConfigured, let sb = sbData {
            built.append(contentsOf: supabaseMetrics(sb))
        } else if !sbConfigured {
            built.append(placeholder(id: "sb-signups", title: "New Sign-ups", category: .signups,
                                     symbol: "person.badge.plus", tint: ServiceKind.supabase.tint, source: "Supabase"))
            built.append(placeholder(id: "sb-activity", title: "User Engagement", category: .userActivity,
                                     symbol: "waveform.path.ecg", tint: ServiceKind.supabase.tint, source: "Supabase"))
        }

        if asConfigured, let reviews = reviewData {
            built.append(contentsOf: reviewMetrics(reviews))
        } else if !asConfigured {
            built.append(placeholder(id: "as-reviews", title: "App Store Reviews", category: .reviews,
                                     symbol: "star.fill", tint: ServiceKind.appStore.tint, source: "App Store"))
        }

        if cfConfigured, sbConfigured, let cf = cfData, let sb = sbData {
            built.append(contentsOf: derivedMetrics(cf: cf, sb: sb))
        }

        metrics = built
    }

    // MARK: - Builders

    private func cloudflareMetrics(_ data: CloudflareAnalytics) -> [AnalyticsMetric] {
        [
            makeMetric(id: "visitors", title: "Unique Visitors", category: .visitors,
                       symbol: "person.2.fill", tint: ServiceKind.cloudflare.tint,
                       raw: data.uniques, unit: "count", source: "Cloudflare",
                       insight: "Distinct visitors hitting your CDN — popularity signal."),
            makeMetric(id: "requests", title: "CDN Requests", category: .resources,
                       symbol: "arrow.left.arrow.right", tint: .skylCyan,
                       raw: data.requests, unit: "count", source: "Cloudflare",
                       insight: "Total HTTP requests — primary backend/CDN load indicator."),
            makeMetric(id: "bandwidth", title: "Bandwidth", category: .resources,
                       symbol: "arrow.down.circle.fill", tint: ServiceKind.cloudflare.tint,
                       raw: data.bandwidth, unit: "bytes", source: "Cloudflare",
                       insight: "Data transferred — drives CDN cost and infra sizing."),
            makeMetric(id: "threats", title: "Threats Blocked", category: .resources,
                       symbol: "shield.lefthalf.filled", tint: .warning,
                       raw: data.threats, unit: "count", source: "Cloudflare",
                       insight: "Malicious traffic stopped at the edge."),
            makeRatioMetric(id: "req-per-visitor", title: "Requests per Visitor", category: .visitors,
                            symbol: "arrow.triangle.branch", tint: .info,
                            numerator: data.requests, denominator: data.uniques,
                            unit: "ratio", source: "Cloudflare",
                            insight: "Pages/API calls per unique visitor — depth of usage."),
        ]
    }

    private func supabaseMetrics(_ data: SupabaseAnalytics) -> [AnalyticsMetric] {
        var metrics = [
            makeMetric(id: "signups", title: "New Sign-ups", category: .signups,
                       symbol: "person.badge.plus", tint: ServiceKind.supabase.tint,
                       raw: data.signups, unit: "count", source: "Supabase",
                       insight: "New registered users — growth velocity."),
            makeMetric(id: "dau", title: "Daily Active Users", category: .userActivity,
                       symbol: "person.crop.circle.badge.checkmark", tint: .positive,
                       raw: data.activeUsers, unit: "count", source: "Supabase",
                       insight: "Unique users posting, liking, commenting, or saving each day."),
            makeMetric(id: "engagement", title: "Total Engagement", category: .userActivity,
                       symbol: "waveform.path.ecg", tint: ServiceKind.supabase.tint,
                       raw: data.engagement, unit: "count", source: "Supabase",
                       insight: "Posts + likes + comments + saves — community activity volume."),
            makeMetric(id: "posts", title: "Posts Created", category: .userActivity,
                       symbol: "square.and.pencil", tint: ServiceKind.supabase.tint.opacity(0.85),
                       raw: data.posts, unit: "count", source: "Supabase",
                       insight: "Content creation volume — drives database writes."),
            makeMetric(id: "likes", title: "Likes", category: .userActivity,
                       symbol: "heart.fill", tint: Color.negative.opacity(0.85),
                       raw: data.likes, unit: "count", source: "Supabase",
                       insight: "Lightweight engagement actions."),
            makeMetric(id: "comments", title: "Comments", category: .userActivity,
                       symbol: "bubble.left.fill", tint: .info,
                       raw: data.comments, unit: "count", source: "Supabase",
                       insight: "Deeper engagement — conversation depth."),
        ]

        if !data.favourites.isEmpty {
            metrics.append(
                makeMetric(id: "favourites", title: "Saves / Favourites", category: .userActivity,
                           symbol: "bookmark.fill", tint: .warning,
                           raw: data.favourites, unit: "count", source: "Supabase",
                           insight: "Content saved for later — intent signal.")
            )
        }

        if !data.activeUsers.isEmpty {
            metrics.append(
                makeRatioMetric(id: "actions-per-dau", title: "Actions per Active User", category: .userActivity,
                                symbol: "bolt.heart.fill", tint: ServiceKind.supabase.tint.opacity(0.9),
                                numerator: data.engagement, denominator: data.activeUsers,
                                unit: "ratio", source: "Supabase",
                                insight: "Engagement intensity — how much each active user does.")
            )
        }

        return metrics
    }

    private func derivedMetrics(cf: CloudflareAnalytics, sb: SupabaseAnalytics) -> [AnalyticsMetric] {
        let signupRate = SeriesAggregation.ratioSeries(
            numerator: sb.signups,
            denominator: cf.uniques,
            period: period
        ).map { SeriesPoint(date: $0.date, value: $0.value * 100) }
        return [
            AnalyticsMetric(
                id: "signup-rate", title: "Sign-up Conversion", category: .signups,
                symbol: "percent", tint: .positive,
                series: signupRate,
                total: SeriesAggregation.average(signupRate),
                average: SeriesAggregation.average(signupRate),
                unit: "percent",
                insight: "New sign-ups as % of site visitors — acquisition efficiency.",
                source: "Derived",
                configured: true
            ),
        ]
    }

    private func reviewMetrics(_ data: AppStoreReviewAnalytics) -> [AnalyticsMetric] {
        let bucketed = SeriesAggregation.bucket(data.reviewCounts, period: period)
        let ratingBucketed = SeriesAggregation.averageBucket(data.ratingAverage, period: period)
        return [
            AnalyticsMetric(
                id: "reviews", title: "App Store Reviews", category: .reviews,
                symbol: "star.fill", tint: ServiceKind.appStore.tint,
                series: bucketed,
                total: SeriesAggregation.total(bucketed),
                average: SeriesAggregation.average(bucketed),
                unit: "count",
                insight: "Review volume over time — sentiment pipeline (\(data.totalSampled) sampled).",
                source: "App Store",
                configured: true
            ),
            AnalyticsMetric(
                id: "rating", title: "Average Rating", category: .reviews,
                symbol: "star.leadinghalf.filled", tint: ServiceKind.appStore.tint,
                series: ratingBucketed,
                total: data.overallAverage,
                average: data.overallAverage,
                unit: "stars",
                insight: "Star rating trend — product quality signal.",
                source: "App Store",
                configured: true
            ),
            makeMetric(id: "five-star", title: "5-Star Reviews", category: .reviews,
                       symbol: "star.circle.fill", tint: .positive,
                       raw: data.fiveStarCounts, unit: "count", source: "App Store",
                       insight: "Glowing reviews — word-of-mouth fuel."),
            makeMetric(id: "low-star", title: "Critical Reviews (1–2★)", category: .reviews,
                       symbol: "exclamationmark.triangle.fill", tint: .negative,
                       raw: data.lowStarCounts, unit: "count", source: "App Store",
                       insight: "Low ratings — prioritize fixes when this spikes."),
        ]
    }

    private func makeMetric(id: String, title: String, category: AnalyticsCategory,
                            symbol: String, tint: Color, raw: [SeriesPoint],
                            unit: String, source: String, insight: String) -> AnalyticsMetric {
        let bucketed = SeriesAggregation.bucket(raw, period: period)
        return AnalyticsMetric(
            id: id, title: title, category: category, symbol: symbol, tint: tint,
            series: bucketed,
            total: SeriesAggregation.total(bucketed),
            average: SeriesAggregation.average(bucketed),
            unit: unit, insight: insight, source: source, configured: true
        )
    }

    private func makeRatioMetric(id: String, title: String, category: AnalyticsCategory,
                                 symbol: String, tint: Color,
                                 numerator: [SeriesPoint], denominator: [SeriesPoint],
                                 unit: String, source: String, insight: String) -> AnalyticsMetric {
        let bucketed = SeriesAggregation.ratioSeries(numerator: numerator, denominator: denominator, period: period)
        return AnalyticsMetric(
            id: id, title: title, category: category, symbol: symbol, tint: tint,
            series: bucketed,
            total: SeriesAggregation.average(bucketed),
            average: SeriesAggregation.average(bucketed),
            unit: unit, insight: insight, source: source, configured: true
        )
    }

    private func placeholder(id: String, title: String, category: AnalyticsCategory,
                             symbol: String, tint: Color, source: String) -> AnalyticsMetric {
        AnalyticsMetric(
            id: id, title: title, category: category, symbol: symbol, tint: tint,
            series: [], total: 0, average: 0, unit: "count",
            insight: "Connect \(source) in Settings to load this chart.",
            source: source,
            configured: false
        )
    }
}
