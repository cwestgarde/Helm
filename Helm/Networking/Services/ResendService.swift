import Foundation

struct ResendSummary {
    var domains: [DomainStatus]
    var broadcastCount: Int
    var audienceCount: Int

    struct DomainStatus: Identifiable {
        let id = UUID()
        var name: String
        var status: String
    }
}

/// Reads sending domains, audiences and broadcasts from the Resend API.
struct ResendService {
    let credentials: ResendCredentials
    private let client = APIClient()
    private let base = URL(string: "https://api.resend.com")!

    private var headers: [String: String] {
        ["Authorization": "Bearer \(credentials.apiKey)"]
    }

    func summary() async throws -> ResendSummary {
        async let domains = fetchDomains()
        async let broadcasts = fetchCount(path: "broadcasts")
        async let audiences = fetchCount(path: "audiences")
        return try await ResendSummary(
            domains: domains,
            broadcastCount: broadcasts,
            audienceCount: audiences
        )
    }

    private struct DomainsEnvelope: Decodable {
        let data: [Domain]
        struct Domain: Decodable { let name: String; let status: String }
    }

    private func fetchDomains() async throws -> [ResendSummary.DomainStatus] {
        let url = base.appendingPathComponent("domains")
        let env = try await client.get(DomainsEnvelope.self, url: url, headers: headers)
        return env.data.map { .init(name: $0.name, status: $0.status) }
    }

    private struct CountEnvelope: Decodable { let data: [Item]; struct Item: Decodable {} }

    private func fetchCount(path: String) async -> Int {
        let url = base.appendingPathComponent(path)
        guard let env = try? await client.get(CountEnvelope.self, url: url, headers: headers) else { return 0 }
        return env.data.count
    }

    // MARK: Send

    struct SendResult {
        var id: String
    }

    func defaultFromAddress() async -> String? {
        guard let domains = try? await fetchDomains() else { return nil }
        guard let verified = domains.first(where: { $0.status.lowercased() == "verified" }) else { return nil }
        return "hello@\(verified.name)"
    }

    func sendEmail(from: String, to: String, subject: String, body: String) async throws -> SendResult {
        let url = base.appendingPathComponent("emails")
        var h = headers
        h["Content-Type"] = "application/json"
        let payload: [String: Any] = [
            "from": from,
            "to": [to],
            "subject": subject,
            "text": body
        ]
        let data = try JSONSerialization.data(withJSONObject: payload)
        struct Envelope: Decodable { let id: String }
        let env = try await client.post(Envelope.self, url: url, body: data, headers: h)
        return SendResult(id: env.id)
    }
}
