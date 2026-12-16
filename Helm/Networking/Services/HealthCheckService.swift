import Foundation

struct HealthProbe: Identifiable {
    let id = UUID()
    var name: String
    var symbol: String
    var ok: Bool
    var latencyMs: Int
    var detail: String
}

/// Pings each layer of the stack and reports green/red with latency.
struct HealthCheckService {
    var supabase: SupabaseCredentials
    var cloudflare: CloudflareCredentials
    var resend: ResendCredentials
    private let client = APIClient()

    init(supabase: SupabaseCredentials, cloudflare: CloudflareCredentials, resend: ResendCredentials) {
        self.supabase = supabase
        self.cloudflare = cloudflare
        self.resend = resend
    }

    func runAll() async -> [HealthProbe] {
        async let a = pingSupabase()
        async let b = pingCloudflare()
        async let c = pingAppAPI()
        async let d = pingResend()
        return await [a, b, c, d]
    }

    private func pingSupabase() async -> HealthProbe {
        guard supabase.isConfigured, let base = URL(string: supabase.projectURL) else {
            return .init(name: "Supabase", symbol: "cylinder.split.1x2.fill", ok: false, latencyMs: 0, detail: "Not configured")
        }
        let url = base.appendingPathComponent("rest/v1/")
        let headers = [
            "apikey": supabase.serviceKey,
            "Authorization": "Bearer \(supabase.serviceKey)"
        ]
        let result = await client.ping(url: url, headers: headers)
        return .init(name: "Supabase", symbol: "cylinder.split.1x2.fill", ok: result.ok,
                     latencyMs: result.ms, detail: result.ok ? "PostgREST \(result.ms)ms" : "HTTP \(result.code)")
    }

    private func pingCloudflare() async -> HealthProbe {
        guard cloudflare.isConfigured else {
            return .init(name: "CDN", symbol: "cloud.fill", ok: false, latencyMs: 0, detail: "Not configured")
        }
        let url = URL(string: "https://api.cloudflare.com/client/v4/zones/\(cloudflare.zoneId)")!
        let headers = ["Authorization": "Bearer \(cloudflare.apiToken)"]
        let result = await client.ping(url: url, headers: headers)
        return .init(name: "CDN", symbol: "cloud.fill", ok: result.ok,
                     latencyMs: result.ms, detail: result.ok ? "Zone \(result.ms)ms" : "HTTP \(result.code)")
    }

    private func pingAppAPI() async -> HealthProbe {
        let raw = supabase.healthCheckURL.trimmingCharacters(in: .whitespaces)
        guard !raw.isEmpty, let url = URL(string: raw) else {
            return .init(name: "App API", symbol: "app.fill", ok: false, latencyMs: 0, detail: "Set health URL in Settings")
        }
        let result = await client.ping(url: url, method: "GET")
        return .init(name: "App API", symbol: "app.fill", ok: result.ok,
                     latencyMs: result.ms, detail: result.ok ? "\(result.ms)ms" : "HTTP \(result.code)")
    }

    private func pingResend() async -> HealthProbe {
        guard resend.isConfigured else {
            return .init(name: "Email", symbol: "envelope.fill", ok: false, latencyMs: 0, detail: "Not configured")
        }
        let url = URL(string: "https://api.resend.com/domains")!
        let headers = ["Authorization": "Bearer \(resend.apiKey)"]
        let result = await client.ping(url: url, headers: headers)
        return .init(name: "Email", symbol: "envelope.fill", ok: result.ok,
                     latencyMs: result.ms, detail: result.ok ? "Resend \(result.ms)ms" : "HTTP \(result.code)")
    }
}
