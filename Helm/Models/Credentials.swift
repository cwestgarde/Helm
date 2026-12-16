import Foundation

/// Per-service credential payloads. Stored as JSON in the macOS Keychain.

struct SupabaseCredentials: Codable, Equatable {
    var projectURL: String = ""        // https://xxxx.supabase.co
    var serviceKey: String = ""        // service_role or anon key (PostgREST)
    var projectRef: String = ""        // xxxx (for Management API)
    var managementToken: String = ""   // optional, sbp_... personal access token
    var healthCheckURL: String = ""    // optional app API health endpoint (e.g. https://api.yourapp.com/health)
    var schema: AppSchemaConfig = .init()

    var isConfigured: Bool { !projectURL.isEmpty && !serviceKey.isEmpty }

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        projectURL = try c.decodeIfPresent(String.self, forKey: .projectURL) ?? ""
        serviceKey = try c.decodeIfPresent(String.self, forKey: .serviceKey) ?? ""
        projectRef = try c.decodeIfPresent(String.self, forKey: .projectRef) ?? ""
        managementToken = try c.decodeIfPresent(String.self, forKey: .managementToken) ?? ""
        healthCheckURL = try c.decodeIfPresent(String.self, forKey: .healthCheckURL) ?? ""
        schema = try c.decodeIfPresent(AppSchemaConfig.self, forKey: .schema) ?? .init()
    }
}

struct CloudflareCredentials: Codable, Equatable {
    var apiToken: String = ""
    var accountId: String = ""
    var zoneId: String = ""

    var isConfigured: Bool { !apiToken.isEmpty && !zoneId.isEmpty }
}

struct AppStoreConnectCredentials: Codable, Equatable {
    var issuerId: String = ""
    var keyId: String = ""
    var privateKeyP8: String = ""      // contents of AuthKey_XXXX.p8
    var appAppleId: String = ""        // numeric App ID (optional, narrows queries)

    var isConfigured: Bool { !issuerId.isEmpty && !keyId.isEmpty && !privateKeyP8.isEmpty }
}

struct EASCredentials: Codable, Equatable {
    var token: String = ""             // Expo access token
    var accountName: String = ""       // Expo account / owner slug

    var isConfigured: Bool { !token.isEmpty }
}

struct ResendCredentials: Codable, Equatable {
    var apiKey: String = ""

    var isConfigured: Bool { !apiKey.isEmpty }
}
