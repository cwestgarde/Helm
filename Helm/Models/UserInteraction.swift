import Foundation

enum FollowDirection: String, CaseIterable, Identifiable {
    case followers
    case following

    var id: String { rawValue }

    var title: String {
        switch self {
        case .followers: return "Followers"
        case .following: return "Following"
        }
    }
}

struct FollowEdge: Identifiable, Equatable {
    let id: String
    var username: String?
    var email: String?
    var fullName: String?

    var displayName: String {
        if let username, !username.isEmpty { return "@\(username)" }
        if let fullName, !fullName.isEmpty { return fullName }
        return email ?? id
    }
}

enum UserSegment: String, CaseIterable, Identifiable {
    case newThisWeek
    case suspended
    case ghostAccounts

    var id: String { rawValue }

    var title: String {
        switch self {
        case .newThisWeek: return "New This Week"
        case .suspended: return "Suspended"
        case .ghostAccounts: return "Ghost Accounts"
        }
    }

    var subtitle: String {
        switch self {
        case .newThisWeek: return "Signed up in the last 7 days"
        case .suspended: return "moderation_status ≠ active"
        case .ghostAccounts: return "Recent signups with zero posts"
        }
    }

    var symbol: String {
        switch self {
        case .newThisWeek: return "person.badge.plus"
        case .suspended: return "hand.raised.fill"
        case .ghostAccounts: return "figure.walk"
        }
    }
}

struct SegmentUser: Identifiable, Equatable {
    let id: String
    var username: String?
    var email: String?
    var detail: String

    var displayName: String {
        if let username, !username.isEmpty { return "@\(username)" }
        return email ?? id
    }
}

struct UserSegmentResult: Equatable {
    var segment: UserSegment
    var count: Int
    var users: [SegmentUser]
}

struct ActivityEvent: Identifiable, Equatable {
    let id: String
    let date: Date
    let kind: String
    let symbol: String
    let summary: String

    var relativeTime: String {
        RelativeDateTimeFormatter().localizedString(for: date, relativeTo: Date())
    }
}

extension UserLookupResult {
    func supportBundleText() -> String {
        let df = DateFormatter()
        df.dateStyle = .medium
        df.timeStyle = .short

        var lines = [
            "─── Support Bundle ───",
            "App: \(AppInfo.name)",
            "Generated: \(df.string(from: Date()))",
            "",
            "User ID: \(id)",
            "Email: \(email)",
        ]
        if let username { lines.append("Username: @\(username)") }
        if let fullName, !fullName.isEmpty { lines.append("Name: \(fullName)") }
        if let trade, !trade.isEmpty { lines.append("Trade: \(trade)") }
        if let status = moderationStatus { lines.append("Moderation: \(status)") }
        if let coins = coinBalance { lines.append("Coins: \(coins)") }
        if let created = createdAt { lines.append("Joined: \(df.string(from: created))") }
        if let lastSignIn { lines.append("Last sign-in: \(df.string(from: lastSignIn))") }
        if let lastActivityAt { lines.append("Last activity: \(df.string(from: lastActivityAt))") }

        lines += [
            "",
            "Activity",
            "  Posts: \(postCount)",
            "  Likes: \(likeCount)",
            "  Comments: \(commentCount)",
            "  Saved: \(favouriteCount)",
            "  Followers: \(followerCount)",
            "  Following: \(followingCount)",
        ]

        if !activitySummary.isEmpty {
            lines.append("")
            lines.append("Recent")
            activitySummary.forEach { lines.append("  · \($0)") }
        }

        lines.append("─────────────────────")
        return lines.joined(separator: "\n")
    }
}
