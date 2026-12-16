import Foundation

/// Maps Supabase table/column names for user activity lookups.
/// Tuned for the Skyl schema: users, posts, comments, likes, favourites, follows.
struct AppSchemaConfig: Codable, Equatable {
    /// The public `users` profile table (not auth.users).
    var profilesTable: String = ""
    var postsTable: String = ""
    var likesTable: String = ""
    var commentsTable: String = ""
    var favouritesTable: String = ""
    var followsTable: String = ""
    var userIdColumn: String = "user_id"
    var createdAtColumn: String = "created_at"
    var emailColumn: String = "email"
    var usernameColumn: String = "username"

    static func autoDetect(from tables: [String]) -> AppSchemaConfig {
        var config = AppSchemaConfig()
        config.profilesTable = pick(tables, candidates: ["users", "profiles", "user_profiles"])
        config.postsTable = pick(tables, candidates: ["posts"])
        config.likesTable = pick(tables, candidates: ["likes"])
        config.commentsTable = pick(tables, candidates: ["comments"])
        config.favouritesTable = pick(tables, candidates: ["favourites", "favorites"])
        config.followsTable = pick(tables, candidates: ["follows"])
        return config
    }

    private static func pick(_ tables: [String], candidates: [String]) -> String {
        tables.first { candidates.contains($0) } ?? ""
    }

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        profilesTable = try c.decodeIfPresent(String.self, forKey: .profilesTable) ?? ""
        postsTable = try c.decodeIfPresent(String.self, forKey: .postsTable) ?? ""
        likesTable = try c.decodeIfPresent(String.self, forKey: .likesTable) ?? ""
        commentsTable = try c.decodeIfPresent(String.self, forKey: .commentsTable) ?? ""
        favouritesTable = try c.decodeIfPresent(String.self, forKey: .favouritesTable) ?? ""
        followsTable = try c.decodeIfPresent(String.self, forKey: .followsTable) ?? ""
        userIdColumn = try c.decodeIfPresent(String.self, forKey: .userIdColumn) ?? "user_id"
        createdAtColumn = try c.decodeIfPresent(String.self, forKey: .createdAtColumn) ?? "created_at"
        emailColumn = try c.decodeIfPresent(String.self, forKey: .emailColumn) ?? "email"
        usernameColumn = try c.decodeIfPresent(String.self, forKey: .usernameColumn) ?? "username"
    }
}
