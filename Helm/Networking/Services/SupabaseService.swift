import Foundation

struct SupabaseAnalytics {
    var signups: [SeriesPoint] = []
    var posts: [SeriesPoint] = []
    var likes: [SeriesPoint] = []
    var comments: [SeriesPoint] = []
    var favourites: [SeriesPoint] = []
    var activeUsers: [SeriesPoint] = []
    var engagement: [SeriesPoint] = []
}

struct SupabaseSummary {
    var reachable: Bool
    var tables: [String]
    var userCount: Int
    var userCountIsApprox: Bool
    var newUsers7d: Int
    var newUsersPrior7d: Int
    var signupSeries: [SeriesPoint]
    var schema: AppSchemaConfig
}

struct UserLookupResult {
    var id: String
    var email: String
    var username: String?
    var fullName: String?
    var trade: String?
    var moderationStatus: String?
    var coinBalance: Int?
    var createdAt: Date?
    var lastSignIn: Date?
    var postCount: Int
    var likeCount: Int
    var commentCount: Int
    var favouriteCount: Int
    var followerCount: Int
    var followingCount: Int
    var lastActivityAt: Date?
    var activitySummary: [String]
}

/// Reads project shape, user metrics, and per-user activity via PostgREST + GoTrue admin.
struct SupabaseService {
    let credentials: SupabaseCredentials
    private let client = APIClient()

    private var restBase: URL? { URL(string: credentials.projectURL) }

    private var headers: [String: String] {
        [
            "apikey": credentials.serviceKey,
            "Authorization": "Bearer \(credentials.serviceKey)"
        ]
    }

    func summary() async throws -> SupabaseSummary {
        guard let base = restBase else { throw APIError.badURL }

        let tables = try await fetchTables(base: base)
        let resolved = credentials.schema.profilesTable.isEmpty
            ? AppSchemaConfig.autoDetect(from: tables).merging(credentials.schema)
            : credentials.schema
        let (count, approx) = await fetchUserCount(base: base)
        let signups = await fetchSignupMetrics(base: base, schema: resolved)

        return SupabaseSummary(
            reachable: true,
            tables: tables,
            userCount: count,
            userCountIsApprox: approx,
            newUsers7d: signups.current7d,
            newUsersPrior7d: signups.prior7d,
            signupSeries: signups.series,
            schema: resolved
        )
    }

    // MARK: - User actions

    func setModerationStatus(userId: String, status: String) async throws {
        guard let base = restBase else { throw APIError.badURL }
        let schema = await resolveSchema()
        guard !schema.profilesTable.isEmpty else { throw APIError.transport("Profiles table not configured") }

        let url = base.appendingPathComponent("rest/v1/\(schema.profilesTable)")
        var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        components?.queryItems = [URLQueryItem(name: "id", value: "eq.\(userId)")]
        guard let finalURL = components?.url else { throw APIError.badURL }

        var h = headers
        h["Content-Type"] = "application/json"
        h["Prefer"] = "return=minimal"
        let body = try JSONSerialization.data(withJSONObject: ["moderation_status": status])
        try await client.write(method: "PATCH", url: finalURL, body: body, headers: h)
    }

    func adjustCoinBalance(userId: String, delta: Int) async throws -> Int {
        guard let base = restBase else { throw APIError.badURL }
        let schema = await resolveSchema()
        guard !schema.profilesTable.isEmpty else { throw APIError.transport("Profiles table not configured") }

        let url = base.appendingPathComponent("rest/v1/\(schema.profilesTable)")
        let query = [
            URLQueryItem(name: "select", value: "coin_balance"),
            URLQueryItem(name: "id", value: "eq.\(userId)"),
            URLQueryItem(name: "limit", value: "1")
        ]
        guard let data = try? await rawGET(url: url, query: query),
              let rows = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]],
              let row = rows.first else {
            throw APIError.transport("Could not read current coin balance")
        }
        let current = (row["coin_balance"] as? Int) ?? (row["coin_balance"] as? Double).map { Int($0) } ?? 0
        let next = max(0, current + delta)

        var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        components?.queryItems = [URLQueryItem(name: "id", value: "eq.\(userId)")]
        guard let patchURL = components?.url else { throw APIError.badURL }

        var h = headers
        h["Content-Type"] = "application/json"
        h["Prefer"] = "return=minimal"
        let body = try JSONSerialization.data(withJSONObject: ["coin_balance": next])
        try await client.write(method: "PATCH", url: patchURL, body: body, headers: h)
        return next
    }

    func setAuthBanned(userId: String, banned: Bool) async throws {
        guard let base = restBase else { throw APIError.badURL }
        let url = base.appendingPathComponent("auth/v1/admin/users/\(userId)")
        var h = headers
        h["Content-Type"] = "application/json"
        let body = try JSONSerialization.data(withJSONObject: [
            "ban_duration": banned ? "876000h" : "none"
        ])
        try await client.write(method: "PUT", url: url, body: body, headers: h)
    }

    func fetchFollowGraph(userId: String, direction: FollowDirection, limit: Int = 50) async -> [FollowEdge] {
        guard let base = restBase else { return [] }
        let schema = await resolveSchema()
        guard !schema.followsTable.isEmpty, !schema.profilesTable.isEmpty else { return [] }

        let followsURL = base.appendingPathComponent("rest/v1/\(schema.followsTable)")
        let filterColumn = direction == .followers ? "following_id" : "follower_id"
        let peerColumn = direction == .followers ? "follower_id" : "following_id"

        let query = [
            URLQueryItem(name: "select", value: peerColumn),
            URLQueryItem(name: filterColumn, value: "eq.\(userId)"),
            URLQueryItem(name: "limit", value: "\(limit)")
        ]
        guard let data = try? await rawGET(url: followsURL, query: query),
              let rows = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            return []
        }

        let peerIds = rows.compactMap { $0[peerColumn] as? String }
        guard !peerIds.isEmpty else { return [] }

        let profilesURL = base.appendingPathComponent("rest/v1/\(schema.profilesTable)")
        let idList = peerIds.joined(separator: ",")
        let profileQuery = [
            URLQueryItem(name: "select", value: "id,\(schema.emailColumn),\(schema.usernameColumn),full_name"),
            URLQueryItem(name: "id", value: "in.(\(idList))"),
            URLQueryItem(name: "limit", value: "\(limit)")
        ]
        guard let profileData = try? await rawGET(url: profilesURL, query: profileQuery),
              let profiles = try? JSONSerialization.jsonObject(with: profileData) as? [[String: Any]] else {
            return peerIds.map { FollowEdge(id: $0) }
        }

        return profiles.compactMap { row in
            guard let id = row["id"] as? String else { return nil }
            return FollowEdge(
                id: id,
                username: row[schema.usernameColumn] as? String,
                email: row[schema.emailColumn] as? String,
                fullName: row["full_name"] as? String
            )
        }
    }

    func fetchActivityTimeline(userId: String, limit: Int = 50) async -> [ActivityEvent] {
        guard let base = restBase else { return [] }
        let schema = await resolveSchema()

        async let posts = recentEvents(base: base, schema: schema, table: schema.postsTable,
                                       userId: userId, kind: "Post", symbol: "square.and.pencil",
                                       summary: "Created a post", perTable: 12)
        async let likes = recentEvents(base: base, schema: schema, table: schema.likesTable,
                                       userId: userId, kind: "Like", symbol: "heart.fill",
                                       summary: "Liked something", perTable: 12)
        async let comments = recentEvents(base: base, schema: schema, table: schema.commentsTable,
                                          userId: userId, kind: "Comment", symbol: "bubble.left.fill",
                                          summary: "Left a comment", perTable: 12)
        async let favourites = recentEvents(base: base, schema: schema, table: schema.favouritesTable,
                                             userId: userId, kind: "Saved", symbol: "bookmark.fill",
                                             summary: "Saved a post", perTable: 12)
        async let followed = followEvents(base: base, schema: schema, userId: userId, asFollower: true, perTable: 8)
        async let followers = followEvents(base: base, schema: schema, userId: userId, asFollower: false, perTable: 8)

        var all = await posts + likes + comments + favourites + followed + followers
        all.sort { $0.date > $1.date }
        return Array(all.prefix(limit))
    }

    struct BusinessMetrics {
        var totalUsers = 0
        var usersApprox = false
        var newUsers7d = 0
        var newUsersPrior7d = 0
        var signupSeries: [SeriesPoint] = []
        var activeUsers7d = 0
        var posts7d = 0
        var likes7d = 0
        var comments7d = 0
        var activitySeries: [SeriesPoint] = []
        var suspendedCount = 0
        var ghostCount = 0
    }

    func businessMetrics() async -> BusinessMetrics {
        guard let base = restBase else { return BusinessMetrics() }
        let schema = await resolveSchema()
        guard !schema.profilesTable.isEmpty else { return BusinessMetrics() }

        let (total, approx) = await fetchUserCount(base: base)
        let signups = await fetchSignupMetrics(base: base, schema: schema)
        let since = isoDaysAgo(7)

        async let posts7d = countSince(base: base, table: schema.postsTable, schema: schema, sinceISO: since)
        async let likes7d = countSince(base: base, table: schema.likesTable, schema: schema, sinceISO: since)
        async let comments7d = countSince(base: base, table: schema.commentsTable, schema: schema, sinceISO: since)
        async let active = activeUsers7d(base: base, schema: schema, sinceISO: since)
        async let activitySeries = postActivitySeries(base: base, schema: schema, days: 14)
        async let suspended = suspendedCount(base: base, schema: schema)
        async let ghosts = fetchGhostAccounts(base: base, schema: schema, segment: .ghostAccounts)

        return BusinessMetrics(
            totalUsers: total,
            usersApprox: approx,
            newUsers7d: signups.current7d,
            newUsersPrior7d: signups.prior7d,
            signupSeries: signups.series,
            activeUsers7d: await active,
            posts7d: await posts7d,
            likes7d: await likes7d,
            comments7d: await comments7d,
            activitySeries: await activitySeries,
            suspendedCount: await suspended,
            ghostCount: await ghosts.count
        )
    }

    func analytics(days: Int = 84) async -> SupabaseAnalytics {
        guard let base = restBase else { return SupabaseAnalytics() }
        let schema = await resolveSchema()
        guard !schema.profilesTable.isEmpty else { return SupabaseAnalytics() }

        async let signups = dailyCountSeries(base: base, table: schema.profilesTable,
                                             column: schema.createdAtColumn, days: days)
        async let posts = dailyCountSeries(base: base, table: schema.postsTable,
                                           column: schema.createdAtColumn, days: days)
        async let likes = dailyCountSeries(base: base, table: schema.likesTable,
                                           column: schema.createdAtColumn, days: days)
        async let comments = dailyCountSeries(base: base, table: schema.commentsTable,
                                              column: schema.createdAtColumn, days: days)
        async let favourites = dailyCountSeries(base: base, table: schema.favouritesTable,
                                                column: schema.createdAtColumn, days: days)
        async let activeUsers = dailyActiveUserSeries(base: base, schema: schema, days: days)

        let s = await signups, p = await posts, l = await likes, c = await comments
        let f = await favourites, dau = await activeUsers
        return SupabaseAnalytics(
            signups: s,
            posts: p,
            likes: l,
            comments: c,
            favourites: f,
            activeUsers: dau,
            engagement: combineSeries([p, l, c, f])
        )
    }

    private func dailyActiveUserSeries(base: URL, schema: AppSchemaConfig, days: Int) async -> [SeriesPoint] {
        let tables = [schema.postsTable, schema.likesTable, schema.commentsTable, schema.favouritesTable]
            .filter { !$0.isEmpty }
        guard !tables.isEmpty else { return [] }

        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        guard let start = cal.date(byAdding: .day, value: -(days - 1), to: today) else { return [] }

        var dayUsers: [Date: Set<String>] = [:]
        for offset in 0..<days {
            if let day = cal.date(byAdding: .day, value: offset, to: start) {
                dayUsers[day] = []
            }
        }

        let since = isoDaysAgo(days)
        for table in tables {
            let url = base.appendingPathComponent("rest/v1/\(table)")
            let query = [
                URLQueryItem(name: "select", value: "\(schema.userIdColumn),\(schema.createdAtColumn)"),
                URLQueryItem(name: schema.createdAtColumn, value: "gte.\(since)"),
                URLQueryItem(name: "limit", value: "5000")
            ]
            guard let data = try? await rawGET(url: url, query: query),
                  let rows = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { continue }
            for row in rows {
                guard let uid = row[schema.userIdColumn] as? String,
                      let raw = row[schema.createdAtColumn] as? String,
                      let date = parseDate(raw) else { continue }
                let day = cal.startOfDay(for: date)
                dayUsers[day]?.insert(uid)
            }
        }

        return dayUsers.keys.sorted().map { SeriesPoint(date: $0, value: Double(dayUsers[$0]?.count ?? 0)) }
    }

    private func dailyCountSeries(base: URL, table: String, column: String, days: Int) async -> [SeriesPoint] {
        guard !table.isEmpty else { return [] }
        let since = isoDaysAgo(days)
        let url = base.appendingPathComponent("rest/v1/\(table)")
        let query = [
            URLQueryItem(name: "select", value: column),
            URLQueryItem(name: column, value: "gte.\(since)"),
            URLQueryItem(name: "order", value: "\(column).asc"),
            URLQueryItem(name: "limit", value: "5000")
        ]
        guard let data = try? await rawGET(url: url, query: query),
              let json = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            return []
        }
        let dates = json.compactMap { parseDate($0[column] as? String) }
        return bucketDates(dates, days: days)
    }

    private func bucketDates(_ dates: [Date], days: Int) -> [SeriesPoint] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        guard let start = cal.date(byAdding: .day, value: -(days - 1), to: today) else { return [] }

        var buckets: [Date: Int] = [:]
        for offset in 0..<days {
            if let day = cal.date(byAdding: .day, value: offset, to: start) {
                buckets[day] = 0
            }
        }
        for date in dates {
            let day = cal.startOfDay(for: date)
            if buckets[day] != nil { buckets[day, default: 0] += 1 }
        }
        return buckets.keys.sorted().map { SeriesPoint(date: $0, value: Double(buckets[$0] ?? 0)) }
    }

    private func combineSeries(_ series: [[SeriesPoint]]) -> [SeriesPoint] {
        var merged: [Date: Double] = [:]
        for s in series {
            for pt in s { merged[pt.date, default: 0] += pt.value }
        }
        return merged.keys.sorted().map { SeriesPoint(date: $0, value: merged[$0] ?? 0) }
    }

    func fetchSegment(_ segment: UserSegment) async -> UserSegmentResult {
        guard let base = restBase else {
            return UserSegmentResult(segment: segment, count: 0, users: [])
        }
        let schema = await resolveSchema()
        guard !schema.profilesTable.isEmpty else {
            return UserSegmentResult(segment: segment, count: 0, users: [])
        }

        switch segment {
        case .newThisWeek:
            return await fetchRecentSignups(base: base, schema: schema, days: 7, segment: segment)
        case .suspended:
            return await fetchByModeration(base: base, schema: schema, segment: segment)
        case .ghostAccounts:
            return await fetchGhostAccounts(base: base, schema: schema, segment: segment)
        }
    }

    func lookupUser(query: String) async throws -> UserLookupResult? {
        guard let base = restBase else { throw APIError.badURL }
        let tables = (try? await fetchTables(base: base)) ?? []
        let resolved = credentials.schema.profilesTable.isEmpty
            ? AppSchemaConfig.autoDetect(from: tables).merging(credentials.schema)
            : credentials.schema

        guard let user = await findUser(base: base, query: query, schema: resolved) else { return nil }
        let activity = await fetchActivity(base: base, userId: user.id, schema: resolved)
        return UserLookupResult(
            id: user.id,
            email: user.email ?? query,
            username: user.username,
            fullName: user.fullName,
            trade: user.trade,
            moderationStatus: user.moderationStatus,
            coinBalance: user.coinBalance,
            createdAt: user.createdAt,
            lastSignIn: user.lastSignIn,
            postCount: activity.posts,
            likeCount: activity.likes,
            commentCount: activity.comments,
            favouriteCount: activity.favourites,
            followerCount: activity.followers,
            followingCount: activity.following,
            lastActivityAt: activity.lastAt,
            activitySummary: activity.lines
        )
    }

    // MARK: Tables

    private struct OpenAPIDoc: Decodable {
        let definitions: [String: EmptyDef]?
        struct EmptyDef: Decodable {}
    }

    private func fetchTables(base: URL) async throws -> [String] {
        let url = base.appendingPathComponent("rest/v1/")
        let doc = try await client.get(OpenAPIDoc.self, url: url, headers: headers)
        return (doc.definitions?.keys.sorted() ?? []).filter { !$0.hasPrefix("rpc/") }
    }

    // MARK: Auth users

    private struct UsersResponse: Decodable {
        let users: [AuthUser]
        struct AuthUser: Decodable {
            let id: String
            let email: String?
            let created_at: String?
            let last_sign_in_at: String?
        }
    }

    private struct AuthUserInfo {
        var id: String
        var email: String?
        var createdAt: Date?
        var lastSignIn: Date?
    }

    private func fetchUserCount(base: URL) async -> (Int, Bool) {
        let tables = (try? await fetchTables(base: base)) ?? []
        let schema = credentials.schema.profilesTable.isEmpty
            ? AppSchemaConfig.autoDetect(from: tables) : credentials.schema
        if !schema.profilesTable.isEmpty {
            let url = base.appendingPathComponent("rest/v1/\(schema.profilesTable)")
            if let count = await client.count(url: url, headers: headers) {
                return (count, false)
            }
        }
        let url = base.appendingPathComponent("auth/v1/admin/users")
        let query = [URLQueryItem(name: "per_page", value: "100"), URLQueryItem(name: "page", value: "1")]
        guard let resp = try? await client.get(UsersResponse.self, url: url, headers: headers, query: query) else {
            return (0, false)
        }
        return (resp.users.count, resp.users.count >= 100)
    }

    private struct UserRecord {
        var id: String
        var email: String?
        var username: String?
        var fullName: String?
        var trade: String?
        var moderationStatus: String?
        var coinBalance: Int?
        var createdAt: Date?
        var lastSignIn: Date?
    }

    private func findUser(base: URL, query: String, schema: AppSchemaConfig) async -> UserRecord? {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        let isEmail = trimmed.contains("@")

        if !schema.profilesTable.isEmpty {
            if let row = await fetchUserRow(base: base, schema: schema, filterColumn: isEmail ? schema.emailColumn : schema.usernameColumn,
                                          value: isEmail ? trimmed.lowercased() : trimmed.lowercased()) {
                return row
            }
            if !isEmail, let row = await fetchUserRow(base: base, schema: schema, filterColumn: schema.usernameColumn, value: trimmed) {
                return row
            }
        }

        guard isEmail else { return nil }
        for page in 1...5 {
            let url = base.appendingPathComponent("auth/v1/admin/users")
            let q = [URLQueryItem(name: "per_page", value: "200"), URLQueryItem(name: "page", value: "\(page)")]
            guard let resp = try? await client.get(UsersResponse.self, url: url, headers: headers, query: q) else { break }
            if let match = resp.users.first(where: { ($0.email ?? "").lowercased() == trimmed.lowercased() }) {
                return UserRecord(id: match.id, email: match.email, createdAt: parseDate(match.created_at),
                                  lastSignIn: parseDate(match.last_sign_in_at))
            }
            if resp.users.count < 200 { break }
        }
        return nil
    }

    private func fetchUserRow(base: URL, schema: AppSchemaConfig, filterColumn: String, value: String) async -> UserRecord? {
        let url = base.appendingPathComponent("rest/v1/\(schema.profilesTable)")
        let select = "id,\(schema.emailColumn),\(schema.usernameColumn),full_name,trade,moderation_status,coin_balance,\(schema.createdAtColumn)"
        let query = [
            URLQueryItem(name: "select", value: select),
            URLQueryItem(name: filterColumn, value: "eq.\(value)"),
            URLQueryItem(name: "limit", value: "1")
        ]
        guard let data = try? await rawGET(url: url, query: query),
              let rows = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]],
              let row = rows.first,
              let id = row["id"] as? String else { return nil }

        return UserRecord(
            id: id,
            email: row[schema.emailColumn] as? String,
            username: row[schema.usernameColumn] as? String,
            fullName: row["full_name"] as? String,
            trade: row["trade"] as? String,
            moderationStatus: row["moderation_status"] as? String,
            coinBalance: (row["coin_balance"] as? Int) ?? (row["coin_balance"] as? Double).map { Int($0) },
            createdAt: parseDate(row[schema.createdAtColumn] as? String),
            lastSignIn: nil
        )
    }

    // MARK: Signup metrics

    private struct SignupMetrics {
        var current7d = 0
        var prior7d = 0
        var series: [SeriesPoint] = []
    }

    private func fetchSignupMetrics(base: URL, schema: AppSchemaConfig) async -> SignupMetrics {
        guard !schema.profilesTable.isEmpty else { return SignupMetrics() }

        let since = Calendar.current.date(byAdding: .day, value: -14, to: Date()) ?? Date()
        let iso = ISO8601DateFormatter().string(from: since)
        let url = base.appendingPathComponent("rest/v1/\(schema.profilesTable)")
        let selectKey = schema.createdAtColumn
        let queryWithSelect = [
            URLQueryItem(name: "select", value: selectKey),
            URLQueryItem(name: selectKey, value: "gte.\(iso)"),
            URLQueryItem(name: "order", value: "\(selectKey).asc"),
            URLQueryItem(name: "limit", value: "5000")
        ]
        // Dynamic column — decode as generic JSON objects
        guard let data = try? await rawGET(url: url, query: queryWithSelect),
              let json = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            return SignupMetrics()
        }

        let dates = json.compactMap { parseDate($0[selectKey] as? String) }
        return bucketSignups(dates)
    }

    private func bucketSignups(_ dates: [Date]) -> SignupMetrics {
        var result = SignupMetrics()
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        guard let start14 = cal.date(byAdding: .day, value: -13, to: today) else { return result }

        var buckets: [Date: Int] = [:]
        for offset in 0..<14 {
            if let day = cal.date(byAdding: .day, value: offset, to: start14) {
                buckets[day] = 0
            }
        }

        for date in dates {
            let day = cal.startOfDay(for: date)
            if buckets[day] != nil { buckets[day, default: 0] += 1 }
        }

        let sorted = buckets.keys.sorted()
        let last7 = sorted.suffix(7)
        let prior7 = sorted.prefix(7)

        result.series = last7.map { SeriesPoint(date: $0, value: Double(buckets[$0] ?? 0)) }
        result.current7d = last7.reduce(0) { $0 + (buckets[$1] ?? 0) }
        result.prior7d = prior7.reduce(0) { $0 + (buckets[$1] ?? 0) }
        return result
    }

    // MARK: Activity

    private struct ActivityInfo {
        var posts = 0
        var likes = 0
        var comments = 0
        var favourites = 0
        var followers = 0
        var following = 0
        var lastAt: Date?
        var lines: [String] = []
    }

    private func fetchActivity(base: URL, userId: String, schema: AppSchemaConfig) async -> ActivityInfo {
        var info = ActivityInfo()

        if !schema.postsTable.isEmpty {
            let url = base.appendingPathComponent("rest/v1/\(schema.postsTable)")
            info.posts = await client.count(url: url, headers: headers, query: [
                URLQueryItem(name: schema.userIdColumn, value: "eq.\(userId)")
            ]) ?? 0
            await trackLast(base: base, table: schema.postsTable, userId: userId, schema: schema, label: "post", into: &info)
        }

        if !schema.likesTable.isEmpty {
            let url = base.appendingPathComponent("rest/v1/\(schema.likesTable)")
            info.likes = await client.count(url: url, headers: headers, query: [
                URLQueryItem(name: schema.userIdColumn, value: "eq.\(userId)")
            ]) ?? 0
            await trackLast(base: base, table: schema.likesTable, userId: userId, schema: schema, label: "like", into: &info)
        }

        if !schema.commentsTable.isEmpty {
            let url = base.appendingPathComponent("rest/v1/\(schema.commentsTable)")
            info.comments = await client.count(url: url, headers: headers, query: [
                URLQueryItem(name: schema.userIdColumn, value: "eq.\(userId)")
            ]) ?? 0
            await trackLast(base: base, table: schema.commentsTable, userId: userId, schema: schema, label: "comment", into: &info)
        }

        if !schema.favouritesTable.isEmpty {
            let url = base.appendingPathComponent("rest/v1/\(schema.favouritesTable)")
            info.favourites = await client.count(url: url, headers: headers, query: [
                URLQueryItem(name: schema.userIdColumn, value: "eq.\(userId)")
            ]) ?? 0
            await trackLast(base: base, table: schema.favouritesTable, userId: userId, schema: schema, label: "favourite", into: &info)
        }

        if !schema.followsTable.isEmpty {
            let url = base.appendingPathComponent("rest/v1/\(schema.followsTable)")
            info.followers = await client.count(url: url, headers: headers, query: [
                URLQueryItem(name: "following_id", value: "eq.\(userId)")
            ]) ?? 0
            info.following = await client.count(url: url, headers: headers, query: [
                URLQueryItem(name: "follower_id", value: "eq.\(userId)")
            ]) ?? 0
        }

        let total = info.posts + info.likes + info.comments + info.favourites
        if total == 0 && info.followers == 0 {
            info.lines.append("No activity yet")
        } else {
            info.lines.append("\(info.posts) posts · \(info.likes) likes · \(info.comments) comments · \(info.favourites) saved")
            if info.followers > 0 || info.following > 0 {
                info.lines.append("\(info.followers) followers · \(info.following) following")
            }
        }

        return info
    }

    private func trackLast(base: URL, table: String, userId: String, schema: AppSchemaConfig,
                           label: String, into info: inout ActivityInfo) async {
        if let last = await fetchLastRow(base: base, table: table, userId: userId, schema: schema, label: label) {
            if info.lastAt == nil || last.date > (info.lastAt ?? .distantPast) {
                info.lastAt = last.date
            }
            if label == "post" || label == "comment" {
                info.lines.insert(last.line, at: 0)
            }
        }
    }

    private struct LastRow {
        var date: Date
        var line: String
    }

    private func fetchLastRow(base: URL, table: String, userId: String, schema: AppSchemaConfig, label: String) async -> LastRow? {
        let url = base.appendingPathComponent("rest/v1/\(table)")
        let query = [
            URLQueryItem(name: "select", value: schema.createdAtColumn),
            URLQueryItem(name: schema.userIdColumn, value: "eq.\(userId)"),
            URLQueryItem(name: "order", value: "\(schema.createdAtColumn).desc"),
            URLQueryItem(name: "limit", value: "1")
        ]
        guard let data = try? await rawGET(url: url, query: query),
              let rows = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]],
              let row = rows.first,
              let raw = row[schema.createdAtColumn] as? String,
              let date = parseDate(raw) else { return nil }
        let ago = RelativeDateTimeFormatter().localizedString(for: date, relativeTo: Date())
        return LastRow(date: date, line: "Last \(label.lowercased()): \(ago)")
    }

    private func rawGET(url: URL, query: [URLQueryItem]) async throws -> Data {
        var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        components?.queryItems = query
        guard let finalURL = components?.url else { throw APIError.badURL }
        var request = URLRequest(url: finalURL)
        request.httpMethod = "GET"
        headers.forEach { request.setValue($0.value, forHTTPHeaderField: $0.key) }
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw APIError.transport("Request failed")
        }
        return data
    }

    private func parseDate(_ raw: String?) -> Date? {
        guard let raw else { return nil }
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = iso.date(from: raw) { return d }
        iso.formatOptions = [.withInternetDateTime]
        return iso.date(from: raw)
    }

    private func recentEvents(base: URL, schema: AppSchemaConfig, table: String, userId: String,
                              kind: String, symbol: String, summary: String, perTable: Int) async -> [ActivityEvent] {
        guard !table.isEmpty else { return [] }
        let url = base.appendingPathComponent("rest/v1/\(table)")
        let query = [
            URLQueryItem(name: "select", value: "id,\(schema.createdAtColumn)"),
            URLQueryItem(name: schema.userIdColumn, value: "eq.\(userId)"),
            URLQueryItem(name: "order", value: "\(schema.createdAtColumn).desc"),
            URLQueryItem(name: "limit", value: "\(perTable)")
        ]
        guard let data = try? await rawGET(url: url, query: query),
              let rows = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            return []
        }
        return rows.compactMap { row in
            guard let id = row["id"] as? String,
                  let raw = row[schema.createdAtColumn] as? String,
                  let date = parseDate(raw) else { return nil }
            return ActivityEvent(id: "\(kind)-\(id)", date: date, kind: kind, symbol: symbol, summary: summary)
        }
    }

    private func followEvents(base: URL, schema: AppSchemaConfig, userId: String,
                              asFollower: Bool, perTable: Int) async -> [ActivityEvent] {
        guard !schema.followsTable.isEmpty else { return [] }
        let url = base.appendingPathComponent("rest/v1/\(schema.followsTable)")
        let filterCol = asFollower ? "follower_id" : "following_id"
        let query = [
            URLQueryItem(name: "select", value: "id,\(schema.createdAtColumn)"),
            URLQueryItem(name: filterCol, value: "eq.\(userId)"),
            URLQueryItem(name: "order", value: "\(schema.createdAtColumn).desc"),
            URLQueryItem(name: "limit", value: "\(perTable)")
        ]
        guard let data = try? await rawGET(url: url, query: query),
              let rows = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            return []
        }
        return rows.compactMap { row in
            guard let id = row["id"] as? String,
                  let raw = row[schema.createdAtColumn] as? String,
                  let date = parseDate(raw) else { return nil }
            let summary = asFollower ? "Followed someone" : "Gained a follower"
            let kind = asFollower ? "Follow" : "Follower"
            return ActivityEvent(id: "\(kind)-\(id)", date: date, kind: kind,
                                 symbol: "person.2.fill", summary: summary)
        }
    }

    private func resolveSchema() async -> AppSchemaConfig {
        guard let base = restBase else { return credentials.schema }
        let tables = (try? await fetchTables(base: base)) ?? []
        return credentials.schema.profilesTable.isEmpty
            ? AppSchemaConfig.autoDetect(from: tables).merging(credentials.schema)
            : credentials.schema
    }

    // MARK: Business metrics helpers

    private func isoDaysAgo(_ days: Int) -> String {
        let since = Calendar.current.date(byAdding: .day, value: -days, to: Date()) ?? Date()
        return ISO8601DateFormatter().string(from: since)
    }

    private func countSince(base: URL, table: String, schema: AppSchemaConfig, sinceISO: String) async -> Int {
        guard !table.isEmpty else { return 0 }
        let url = base.appendingPathComponent("rest/v1/\(table)")
        return await client.count(url: url, headers: headers, query: [
            URLQueryItem(name: schema.createdAtColumn, value: "gte.\(sinceISO)")
        ]) ?? 0
    }

    private func activeUsers7d(base: URL, schema: AppSchemaConfig, sinceISO: String) async -> Int {
        var ids = Set<String>()
        for table in [schema.postsTable, schema.likesTable, schema.commentsTable] {
            ids.formUnion(await userIdsSince(base: base, table: table, schema: schema, sinceISO: sinceISO))
        }
        return ids.count
    }

    private func userIdsSince(base: URL, table: String, schema: AppSchemaConfig, sinceISO: String) async -> Set<String> {
        guard !table.isEmpty else { return [] }
        let url = base.appendingPathComponent("rest/v1/\(table)")
        let query = [
            URLQueryItem(name: "select", value: schema.userIdColumn),
            URLQueryItem(name: schema.createdAtColumn, value: "gte.\(sinceISO)"),
            URLQueryItem(name: "limit", value: "2000")
        ]
        guard let data = try? await rawGET(url: url, query: query),
              let rows = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            return []
        }
        return Set(rows.compactMap { $0[schema.userIdColumn] as? String })
    }

    private func postActivitySeries(base: URL, schema: AppSchemaConfig, days: Int) async -> [SeriesPoint] {
        guard !schema.postsTable.isEmpty else { return [] }
        let since = isoDaysAgo(days)
        let url = base.appendingPathComponent("rest/v1/\(schema.postsTable)")
        let query = [
            URLQueryItem(name: "select", value: schema.createdAtColumn),
            URLQueryItem(name: schema.createdAtColumn, value: "gte.\(since)"),
            URLQueryItem(name: "order", value: "\(schema.createdAtColumn).asc"),
            URLQueryItem(name: "limit", value: "5000")
        ]
        guard let data = try? await rawGET(url: url, query: query),
              let json = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            return []
        }
        let dates = json.compactMap { parseDate($0[schema.createdAtColumn] as? String) }
        return bucketSignups(dates).series
    }

    private func suspendedCount(base: URL, schema: AppSchemaConfig) async -> Int {
        let url = base.appendingPathComponent("rest/v1/\(schema.profilesTable)")
        return await client.count(url: url, headers: headers, query: [
            URLQueryItem(name: "moderation_status", value: "neq.active")
        ]) ?? 0
    }

    // MARK: Segments

    private func fetchRecentSignups(base: URL, schema: AppSchemaConfig, days: Int, segment: UserSegment) async -> UserSegmentResult {
        let since = Calendar.current.date(byAdding: .day, value: -days, to: Date()) ?? Date()
        let iso = ISO8601DateFormatter().string(from: since)
        let url = base.appendingPathComponent("rest/v1/\(schema.profilesTable)")
        let select = "id,\(schema.emailColumn),\(schema.usernameColumn),\(schema.createdAtColumn)"
        let query = [
            URLQueryItem(name: "select", value: select),
            URLQueryItem(name: schema.createdAtColumn, value: "gte.\(iso)"),
            URLQueryItem(name: "order", value: "\(schema.createdAtColumn).desc"),
            URLQueryItem(name: "limit", value: "100")
        ]
        guard let data = try? await rawGET(url: url, query: query),
              let rows = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            return UserSegmentResult(segment: segment, count: 0, users: [])
        }
        let users = rows.compactMap { row -> SegmentUser? in
            guard let id = row["id"] as? String else { return nil }
            let created = parseDate(row[schema.createdAtColumn] as? String)
            let detail = created.map { "Joined \($0.formatted(date: .abbreviated, time: .omitted))" } ?? "Recent signup"
            return SegmentUser(
                id: id,
                username: row[schema.usernameColumn] as? String,
                email: row[schema.emailColumn] as? String,
                detail: detail
            )
        }
        return UserSegmentResult(segment: segment, count: users.count, users: users)
    }

    private func fetchByModeration(base: URL, schema: AppSchemaConfig, segment: UserSegment) async -> UserSegmentResult {
        let url = base.appendingPathComponent("rest/v1/\(schema.profilesTable)")
        let select = "id,\(schema.emailColumn),\(schema.usernameColumn),moderation_status"
        let query = [
            URLQueryItem(name: "select", value: select),
            URLQueryItem(name: "moderation_status", value: "neq.active"),
            URLQueryItem(name: "limit", value: "100")
        ]
        guard let data = try? await rawGET(url: url, query: query),
              let rows = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            return UserSegmentResult(segment: segment, count: 0, users: [])
        }
        let users = rows.compactMap { row -> SegmentUser? in
            guard let id = row["id"] as? String else { return nil }
            let status = (row["moderation_status"] as? String) ?? "unknown"
            return SegmentUser(
                id: id,
                username: row[schema.usernameColumn] as? String,
                email: row[schema.emailColumn] as? String,
                detail: status
            )
        }
        return UserSegmentResult(segment: segment, count: users.count, users: users)
    }

    private func fetchGhostAccounts(base: URL, schema: AppSchemaConfig, segment: UserSegment) async -> UserSegmentResult {
        let recent = await fetchRecentSignups(base: base, schema: schema, days: 14, segment: segment)
        guard !schema.postsTable.isEmpty else { return recent }

        var ghosts: [SegmentUser] = []
        for user in recent.users {
            let postsURL = base.appendingPathComponent("rest/v1/\(schema.postsTable)")
            let count = await client.count(url: postsURL, headers: headers, query: [
                URLQueryItem(name: schema.userIdColumn, value: "eq.\(user.id)")
            ]) ?? -1
            if count == 0 {
                ghosts.append(SegmentUser(id: user.id, username: user.username, email: user.email, detail: "0 posts"))
            }
        }
        return UserSegmentResult(segment: segment, count: ghosts.count, users: ghosts)
    }
}

private extension AppSchemaConfig {
    /// Manual overrides win over auto-detected empty slots.
    func merging(_ manual: AppSchemaConfig) -> AppSchemaConfig {
        var m = self
        if !manual.profilesTable.isEmpty { m.profilesTable = manual.profilesTable }
        if !manual.postsTable.isEmpty { m.postsTable = manual.postsTable }
        if !manual.likesTable.isEmpty { m.likesTable = manual.likesTable }
        if !manual.commentsTable.isEmpty { m.commentsTable = manual.commentsTable }
        if !manual.favouritesTable.isEmpty { m.favouritesTable = manual.favouritesTable }
        if !manual.followsTable.isEmpty { m.followsTable = manual.followsTable }
        if manual.userIdColumn != "user_id" { m.userIdColumn = manual.userIdColumn }
        if manual.usernameColumn != "username" { m.usernameColumn = manual.usernameColumn }
        if manual.createdAtColumn != "created_at" { m.createdAtColumn = manual.createdAtColumn }
        if manual.emailColumn != "email" { m.emailColumn = manual.emailColumn }
        return m
    }
}
