import Foundation

struct AppStoreSummary {
    var apps: [String]
    var latestBuildVersion: String?
    var latestBuildState: String?
    var averageRating: Double?
    var reviewSampleCount: Int?
}

struct AppStoreReviewAnalytics {
    var reviewCounts: [SeriesPoint] = []
    var ratingAverage: [SeriesPoint] = []
    var fiveStarCounts: [SeriesPoint] = []
    var lowStarCounts: [SeriesPoint] = []
    var totalSampled: Int = 0
    var overallAverage: Double = 0
}

struct AppStoreBusinessDetail {
    var appName: String?
    var latestBuildVersion: String?
    var latestBuildState: String?
    var averageRating: Double?
    var reviewCount: Int?
    var latestReviewRating: Int?
    var latestReviewTitle: String?
    var buildNeedsAttention: Bool
}

/// Wraps the App Store Connect API using a freshly-signed ES256 JWT per call.
struct AppStoreConnectService {
    let credentials: AppStoreConnectCredentials
    private let client = APIClient()
    private let base = URL(string: "https://api.appstoreconnect.apple.com/v1")!

    private func authHeader() throws -> [String: String] {
        let token = try AppStoreJWT.make(
            issuerId: credentials.issuerId,
            keyId: credentials.keyId,
            privateKeyP8: credentials.privateKeyP8
        )
        return ["Authorization": "Bearer \(token)"]
    }

    func businessDetail() async throws -> AppStoreBusinessDetail {
        let headers = try authHeader()
        let apps = try await fetchApps(headers: headers)
        let target = credentials.appAppleId.isEmpty ? apps.first : apps.first(where: { $0.id == credentials.appAppleId }) ?? apps.first

        var detail = AppStoreBusinessDetail(buildNeedsAttention: false)
        detail.appName = target?.name

        guard let appId = target?.id else { return detail }

        if let build = try? await fetchLatestBuild(appId: appId, headers: headers) {
            detail.latestBuildVersion = build.version
            detail.latestBuildState = build.processingState
            let state = (build.processingState ?? "").lowercased()
            detail.buildNeedsAttention = state.contains("invalid") || state.contains("failed") || state == "processing"
        }
        if let reviews = try? await fetchReviews(appId: appId, headers: headers) {
            detail.averageRating = reviews.average
            detail.reviewCount = reviews.count
        }
        if let latest = try? await fetchLatestReview(appId: appId, headers: headers) {
            detail.latestReviewRating = latest.rating
            detail.latestReviewTitle = latest.title
        }
        return detail
    }

    func reviewAnalytics(days: Int = 180) async throws -> AppStoreReviewAnalytics {
        let headers = try authHeader()
        let apps = try await fetchApps(headers: headers)
        let target = credentials.appAppleId.isEmpty ? apps.first : apps.first(where: { $0.id == credentials.appAppleId }) ?? apps.first
        guard let appId = target?.id else { return AppStoreReviewAnalytics() }

        let reviews = try await fetchReviewTimeline(appId: appId, headers: headers, limit: 200)
        let cutoff = Calendar.current.date(byAdding: .day, value: -days, to: Date()) ?? Date()
        let filtered = reviews.filter { $0.date >= cutoff }

        var countBuckets: [Date: Int] = [:]
        var ratingBuckets: [Date: (sum: Double, count: Int)] = [:]
        var fiveStarBuckets: [Date: Int] = [:]
        var lowStarBuckets: [Date: Int] = [:]
        let cal = Calendar.current

        for review in filtered {
            let day = cal.startOfDay(for: review.date)
            countBuckets[day, default: 0] += 1
            var bucket = ratingBuckets[day] ?? (0, 0)
            bucket.sum += Double(review.rating)
            bucket.count += 1
            ratingBuckets[day] = bucket
            if review.rating >= 5 { fiveStarBuckets[day, default: 0] += 1 }
            if review.rating <= 2 { lowStarBuckets[day, default: 0] += 1 }
        }

        let sortedDays = countBuckets.keys.sorted()
        let counts = sortedDays.map { SeriesPoint(date: $0, value: Double(countBuckets[$0] ?? 0)) }
        let ratings = sortedDays.map { day in
            let b = ratingBuckets[day] ?? (0, 0)
            let avg = b.count > 0 ? b.sum / Double(b.count) : 0
            return SeriesPoint(date: day, value: avg)
        }
        let fiveStars = sortedDays.map { SeriesPoint(date: $0, value: Double(fiveStarBuckets[$0] ?? 0)) }
        let lowStars = sortedDays.map { SeriesPoint(date: $0, value: Double(lowStarBuckets[$0] ?? 0)) }
        let overall = filtered.isEmpty ? 0 : Double(filtered.reduce(0) { $0 + $1.rating }) / Double(filtered.count)

        return AppStoreReviewAnalytics(
            reviewCounts: counts,
            ratingAverage: ratings,
            fiveStarCounts: fiveStars,
            lowStarCounts: lowStars,
            totalSampled: filtered.count,
            overallAverage: overall
        )
    }

    func summary() async throws -> AppStoreSummary {
        let headers = try authHeader()
        let apps = try await fetchApps(headers: headers)

        var version: String?
        var state: String?
        var rating: Double?
        var reviewCount: Int?

        let targetAppId = credentials.appAppleId.isEmpty ? apps.first?.id : credentials.appAppleId
        if let appId = targetAppId {
            if let build = try? await fetchLatestBuild(appId: appId, headers: headers) {
                version = build.version
                state = build.processingState
            }
            if let reviews = try? await fetchReviews(appId: appId, headers: headers) {
                rating = reviews.average
                reviewCount = reviews.count
            }
        }

        return AppStoreSummary(
            apps: apps.map { $0.name },
            latestBuildVersion: version,
            latestBuildState: state,
            averageRating: rating,
            reviewSampleCount: reviewCount
        )
    }

    // MARK: Apps

    private struct AppsEnvelope: Decodable { let data: [AppData] }
    private struct AppData: Decodable { let id: String; let attributes: Attr; struct Attr: Decodable { let name: String } }
    private struct AppInfo { let id: String; let name: String }

    private func fetchApps(headers: [String: String]) async throws -> [AppInfo] {
        let url = base.appendingPathComponent("apps")
        let query = [URLQueryItem(name: "limit", value: "50")]
        let env = try await client.get(AppsEnvelope.self, url: url, headers: headers, query: query)
        return env.data.map { AppInfo(id: $0.id, name: $0.attributes.name) }
    }

    // MARK: Latest build

    private struct BuildsEnvelope: Decodable { let data: [BuildData] }
    private struct BuildData: Decodable { let attributes: Attr; struct Attr: Decodable { let version: String?; let processingState: String? } }
    private struct BuildInfo { let version: String?; let processingState: String? }

    private func fetchLatestBuild(appId: String, headers: [String: String]) async throws -> BuildInfo? {
        let url = base.appendingPathComponent("builds")
        let query = [
            URLQueryItem(name: "filter[app]", value: appId),
            URLQueryItem(name: "sort", value: "-uploadedDate"),
            URLQueryItem(name: "limit", value: "1")
        ]
        let env = try await client.get(BuildsEnvelope.self, url: url, headers: headers, query: query)
        guard let first = env.data.first else { return nil }
        return BuildInfo(version: first.attributes.version, processingState: first.attributes.processingState)
    }

    // MARK: Reviews (sample average)

    private struct ReviewsEnvelope: Decodable { let data: [ReviewData] }
    private struct ReviewData: Decodable {
        let attributes: Attr
        struct Attr: Decodable {
            let rating: Int
            let title: String?
            let body: String?
            let createdDate: String?
        }
    }
    private struct ReviewEntry { let date: Date; let rating: Int }
    private struct ReviewStats { let average: Double; let count: Int }
    private struct LatestReview { let rating: Int; let title: String }

    private func fetchLatestReview(appId: String, headers: [String: String]) async throws -> LatestReview? {
        let url = base.appendingPathComponent("apps/\(appId)/customerReviews")
        let query = [
            URLQueryItem(name: "sort", value: "-createdDate"),
            URLQueryItem(name: "limit", value: "1")
        ]
        let env = try await client.get(ReviewsEnvelope.self, url: url, headers: headers, query: query)
        guard let first = env.data.first else { return nil }
        let title = first.attributes.title ?? first.attributes.body.map { String($0.prefix(80)) } ?? "New review"
        return LatestReview(rating: first.attributes.rating, title: title)
    }

    private func fetchReviewTimeline(appId: String, headers: [String: String], limit: Int) async throws -> [ReviewEntry] {
        let url = base.appendingPathComponent("apps/\(appId)/customerReviews")
        let query = [
            URLQueryItem(name: "sort", value: "-createdDate"),
            URLQueryItem(name: "limit", value: "\(limit)")
        ]
        let env = try await client.get(ReviewsEnvelope.self, url: url, headers: headers, query: query)
        let parser = ISO8601DateFormatter()
        parser.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return env.data.compactMap { item in
            guard let raw = item.attributes.createdDate else { return nil }
            let date = parser.date(from: raw) ?? ISO8601DateFormatter().date(from: raw)
            guard let date else { return nil }
            return ReviewEntry(date: date, rating: item.attributes.rating)
        }
    }

    private func fetchReviews(appId: String, headers: [String: String]) async throws -> ReviewStats {
        let url = base.appendingPathComponent("apps/\(appId)/customerReviews")
        let query = [
            URLQueryItem(name: "sort", value: "-createdDate"),
            URLQueryItem(name: "limit", value: "50")
        ]
        let env = try await client.get(ReviewsEnvelope.self, url: url, headers: headers, query: query)
        guard !env.data.isEmpty else { return ReviewStats(average: 0, count: 0) }
        let avg = Double(env.data.reduce(0) { $0 + $1.attributes.rating }) / Double(env.data.count)
        return ReviewStats(average: avg, count: env.data.count)
    }
}
