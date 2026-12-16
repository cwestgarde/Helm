import Foundation

struct EASSummary {
    var account: String
    var connected: Bool
}

/// Minimal Expo / EAS integration: validates the access token and resolves the
/// signed-in actor via the Expo GraphQL API. Build/update history is a Phase 3
/// expansion (the GraphQL schema for those is broad and account-shaped).
struct EASService {
    let credentials: EASCredentials
    private let client = APIClient()
    private let url = URL(string: "https://api.expo.dev/graphql")!

    private var headers: [String: String] {
        [
            "Authorization": "Bearer \(credentials.token)",
            "Content-Type": "application/json"
        ]
    }

    private struct ActorResponse: Decodable {
        let data: DataField?
        struct DataField: Decodable { let meActor: Actor? }
        struct Actor: Decodable {
            let __typename: String?
            let displayName: String?
            let firstName: String?
            let username: String?   // only returned on UserActor
        }
    }

    func summary() async throws -> EASSummary {
        // `username` lives on UserActor, not the Actor interface — inline fragments required.
        let query = """
        query Helm {
          meActor {
            __typename
            displayName
            ... on UserActor { username }
            ... on Robot { firstName }
          }
        }
        """
        let body = try JSONSerialization.data(withJSONObject: ["query": query])
        let response = try await client.post(ActorResponse.self, url: url, body: body, headers: headers)
        let actor = response.data?.meActor
        let name = actor?.displayName
            ?? actor?.username
            ?? actor?.firstName
            ?? credentials.accountName
        let resolved = name.isEmpty ? "Connected" : name
        return EASSummary(account: resolved, connected: actor != nil)
    }
}
