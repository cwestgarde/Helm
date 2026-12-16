import Foundation

struct CloudflareAnalytics {
    var requests: [SeriesPoint] = []
    var uniques: [SeriesPoint] = []
    var bandwidth: [SeriesPoint] = []
    var threats: [SeriesPoint] = []
}

struct CloudflareSummary {
    var zoneName: String
    var status: String
    var requests7d: Double
    var bandwidth7d: Double      // bytes
    var threats7d: Double
    var uniques7d: Double
    var dailyRequests: [SeriesPoint]
    var requestsPrior7d: Double
    var uniquesPrior7d: Double
    var threatsPrior7d: Double
    var dailyUniques: [SeriesPoint]
}

/// Talks to the Cloudflare v4 REST + GraphQL Analytics APIs.
struct CloudflareService {
    let credentials: CloudflareCredentials
    private let client = APIClient()
    private let base = URL(string: "https://api.cloudflare.com/client/v4")!

    private var authHeaders: [String: String] {
        [
            "Authorization": "Bearer \(credentials.apiToken)",
            "Content-Type": "application/json"
        ]
    }

    func analytics(days: Int = 84) async throws -> CloudflareAnalytics {
        let totals = try await fetchAnalytics(days: days)
        return CloudflareAnalytics(
            requests: totals.series,
            uniques: totals.uniqueSeries,
            bandwidth: totals.bandwidthSeries,
            threats: totals.threatSeries
        )
    }

    func summary() async throws -> CloudflareSummary {
        async let zone = fetchZone()
        async let analytics = fetchAnalytics(days: 14)
        let (zoneInfo, totals) = try await (zone, analytics)
        return CloudflareSummary(
            zoneName: zoneInfo.name,
            status: zoneInfo.status,
            requests7d: totals.requests,
            bandwidth7d: totals.bytes,
            threats7d: totals.threats,
            uniques7d: totals.uniques,
            dailyRequests: Array(totals.series.suffix(7)),
            requestsPrior7d: totals.priorRequests,
            uniquesPrior7d: totals.priorUniques,
            threatsPrior7d: totals.priorThreats,
            dailyUniques: Array(totals.uniqueSeries.suffix(7))
        )
    }

    /// Purges the entire CDN cache for the zone. Real, immediate action.
    func purgeEverything() async throws {
        let url = base.appendingPathComponent("zones/\(credentials.zoneId)/purge_cache")
        let body = try JSONSerialization.data(withJSONObject: ["purge_everything": true])
        _ = try await client.post(EmptyResponse.self, url: url, body: body, headers: authHeaders)
    }

    // MARK: Zone details

    private struct ZoneEnvelope: Decodable { let result: ZoneResult }
    private struct ZoneResult: Decodable { let name: String; let status: String }

    private func fetchZone() async throws -> ZoneResult {
        let url = base.appendingPathComponent("zones/\(credentials.zoneId)")
        let env = try await client.get(ZoneEnvelope.self, url: url, headers: authHeaders)
        return env.result
    }

    // MARK: GraphQL analytics (httpRequests1dGroups, last 7 days)

    private struct Totals {
        var requests = 0.0; var bytes = 0.0; var threats = 0.0; var uniques = 0.0
        var priorRequests = 0.0; var priorUniques = 0.0; var priorThreats = 0.0
        var series: [SeriesPoint] = []
        var uniqueSeries: [SeriesPoint] = []
        var bandwidthSeries: [SeriesPoint] = []
        var threatSeries: [SeriesPoint] = []
    }

    private struct GraphQLResponse: Decodable {
        let data: DataField?
        struct DataField: Decodable { let viewer: Viewer }
        struct Viewer: Decodable { let zones: [Zone] }
        struct Zone: Decodable { let httpRequests1dGroups: [Group] }
        struct Group: Decodable {
            let dimensions: Dimensions
            let sum: Sum
            let uniq: Uniq
        }
        struct Dimensions: Decodable { let date: String }
        struct Sum: Decodable { let requests: Double; let bytes: Double; let threats: Double }
        struct Uniq: Decodable { let uniques: Double }
    }

    private func fetchAnalytics(days: Int) async throws -> Totals {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = TimeZone(identifier: "UTC")
        let since = formatter.string(from: Calendar.current.date(byAdding: .day, value: -days, to: Date()) ?? Date())
        let limit = min(max(days, 7), 90)

        let query = """
        query Helm($zone: String!, $since: String!, $limit: Int!) {
          viewer {
            zones(filter: { zoneTag: $zone }) {
              httpRequests1dGroups(limit: $limit, orderBy: [date_ASC], filter: { date_geq: $since }) {
                dimensions { date }
                sum { requests bytes threats }
                uniq { uniques }
              }
            }
          }
        }
        """
        let payload: [String: Any] = [
            "query": query,
            "variables": ["zone": credentials.zoneId, "since": since, "limit": limit]
        ]
        let body = try JSONSerialization.data(withJSONObject: payload)
        let url = base.appendingPathComponent("graphql")
        let response = try await client.post(GraphQLResponse.self, url: url, body: body, headers: authHeaders)

        var totals = Totals()
        let parser = DateFormatter()
        parser.dateFormat = "yyyy-MM-dd"
        let groups = response.data?.viewer.zones.first?.httpRequests1dGroups ?? []
        let splitIndex = max(0, groups.count - 7)

        for (index, group) in groups.enumerated() {
            if index >= splitIndex {
                totals.requests += group.sum.requests
                totals.threats += group.sum.threats
                totals.uniques += group.uniq.uniques
                totals.bytes += group.sum.bytes
            } else {
                totals.priorRequests += group.sum.requests
                totals.priorThreats += group.sum.threats
                totals.priorUniques += group.uniq.uniques
            }
            if let date = parser.date(from: group.dimensions.date) {
                totals.series.append(SeriesPoint(date: date, value: group.sum.requests))
                totals.uniqueSeries.append(SeriesPoint(date: date, value: group.uniq.uniques))
                totals.bandwidthSeries.append(SeriesPoint(date: date, value: group.sum.bytes))
                totals.threatSeries.append(SeriesPoint(date: date, value: group.sum.threats))
            }
        }
        return totals
    }
}
