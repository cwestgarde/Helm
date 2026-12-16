import SwiftUI
import AppKit

struct UserLookupPanel: View {
    @Environment(ActionLog.self) private var log
    var schema: AppSchemaConfig
    var resendConfigured: Bool
    var onSearch: (String) async -> UserLookupResult?
    var onRefresh: (UserLookupResult) async -> UserLookupResult?
    var onSuspend: (UserLookupResult, Bool) async throws -> Void
    var onAdjustCoins: (UserLookupResult, Int) async throws -> Int
    var onDisableAuth: (UserLookupResult, Bool) async throws -> Void
    var onFetchFollowGraph: (String, FollowDirection) async -> [FollowEdge]
    var onFetchTimeline: (String) async -> [ActivityEvent]
    var onEmailUser: (UserLookupResult) -> Void
    var onOpenAuth: () -> Void
    var focusQuery: String?

    @State private var query = ""
    @State private var result: UserLookupResult?
    @State private var notFound = false
    @State private var isSearching = false
    @State private var actionMessage: String?
    @State private var actionError = false
    @State private var isActing = false
    @State private var copiedBundle = false
    @State private var followDirection: FollowDirection = .followers
    @State private var followGraph: [FollowEdge] = []
    @State private var isLoadingFollows = false
    @State private var showFollowGraph = false
    @State private var confirmDisable = false
    @State private var authDisabled = false
    @State private var timeline: [ActivityEvent] = []
    @State private var loadingTimeline = false

    var body: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Label("USER LOOKUP", systemImage: "person.crop.circle.badge.magnifyingglass")
                        .font(.system(size: 10, weight: .semibold))
                        .tracking(0.6)
                        .foregroundStyle(Theme.secondaryText)
                    Spacer()
                    Text("users · posts · likes · comments")
                        .font(.system(size: 9, design: .monospaced))
                        .foregroundStyle(Theme.tertiaryText)
                }

                HStack(spacing: 10) {
                    TextField("email or @username", text: $query)
                        .textFieldStyle(.roundedBorder)
                        .onSubmit { search() }
                    Button(isSearching ? "Searching…" : "Find") { search() }
                        .buttonStyle(.borderedProminent)
                        .tint(ServiceKind.supabase.tint)
                        .disabled(query.trimmingCharacters(in: .whitespaces).isEmpty || isSearching)
                }

                if notFound {
                    Text("No user found.")
                        .font(.subheadline).foregroundStyle(Theme.secondaryText)
                } else if let result {
                    resultCard(result)
                }
            }
        }
        .onChange(of: focusQuery) { _, new in
            guard let new, !new.trimmingCharacters(in: .whitespaces).isEmpty else { return }
            query = new.hasPrefix("@") ? String(new.dropFirst()) : new
            search()
        }
        .confirmationDialog("Disable sign-in for this user?",
                            isPresented: $confirmDisable, titleVisibility: .visible) {
            Button("Disable Auth", role: .destructive) {
                guard let result else { return }
                runAction("Disabling auth…") {
                    try await onDisableAuth(result, true)
                    authDisabled = true
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("They won't be able to sign in until you re-enable auth.")
        }
    }

    private func resultCard(_ user: UserLookupResult) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    if let name = user.fullName, !name.isEmpty {
                        Text(name).font(.headline)
                    }
                    if let username = user.username {
                        Text("@\(username)").font(.subheadline).foregroundStyle(Theme.secondaryText)
                    }
                    Text(user.email).font(.caption).foregroundStyle(Theme.tertiaryText)
                    if let trade = user.trade, !trade.isEmpty {
                        Text(trade).font(.caption.weight(.medium)).foregroundStyle(ServiceKind.supabase.tint)
                    }
                }
                Spacer()
                if let status = user.moderationStatus, !status.isEmpty {
                    StatusPill(text: status.uppercased(), kind: status == "active" ? .good : .warn)
                }
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 88), spacing: 8)], spacing: 8) {
                stat("Posts", "\(user.postCount)", "square.and.pencil")
                stat("Likes", "\(user.likeCount)", "heart.fill")
                stat("Comments", "\(user.commentCount)", "bubble.left")
                stat("Saved", "\(user.favouriteCount)", "bookmark.fill")
                stat("Followers", "\(user.followerCount)", "person.2")
                stat("Following", "\(user.followingCount)", "person.line.dotted.person")
                if let coins = user.coinBalance {
                    stat("Coins", "\(coins)", "bitcoinsign.circle")
                }
                if let created = user.createdAt {
                    stat("Joined", created.formatted(date: .abbreviated, time: .omitted), "calendar")
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("SUMMARY")
                    .font(.system(size: 9, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Theme.tertiaryText)
                ForEach(user.activitySummary, id: \.self) { line in
                    Label(line, systemImage: "bolt.fill")
                        .font(.caption)
                        .foregroundStyle(Theme.secondaryText)
                }
            }

            ActivityTimelineView(events: timeline, isLoading: loadingTimeline)

            actionBar(user)
            followGraphSection(user)

            HStack(spacing: 12) {
                Button("Open in Supabase Auth", action: onOpenAuth)
                    .font(.caption)
                    .buttonStyle(.borderless)
            }
        }
        .padding(12)
        .background(ServiceKind.supabase.tint.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func actionBar(_ user: UserLookupResult) -> some View {
        let suspended = (user.moderationStatus ?? "active") != "active"
        return VStack(alignment: .leading, spacing: 8) {
            Text("ACTIONS")
                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                .foregroundStyle(Theme.tertiaryText)

            FlowLayout(spacing: 8) {
                lookupAction(suspended ? "Restore" : "Suspend", suspended ? "checkmark.circle" : "hand.raised") {
                    runAction(suspended ? "Restoring…" : "Suspending…") {
                        try await onSuspend(user, !suspended)
                        await refreshUser(user)
                    }
                }
                lookupAction("+10 Coins", "plus.circle") {
                    runAction("Adding coins…") {
                        let next = try await onAdjustCoins(user, 10)
                        actionMessage = "Coins now \(next)"
                        await refreshUser(user)
                    }
                }
                lookupAction("−10 Coins", "minus.circle") {
                    runAction("Removing coins…") {
                        let next = try await onAdjustCoins(user, -10)
                        actionMessage = "Coins now \(next)"
                        await refreshUser(user)
                    }
                }
                if authDisabled {
                    lookupAction("Enable Auth", "lock.open") {
                        runAction("Re-enabling auth…") {
                            try await onDisableAuth(user, false)
                            authDisabled = false
                        }
                    }
                } else {
                    lookupAction("Disable Auth", "lock.slash", destructive: true) {
                        confirmDisable = true
                    }
                }
                lookupAction(copiedBundle ? "Copied ✓" : "Copy Bundle", "doc.on.doc") {
                    copyBundle(user)
                }
                if resendConfigured {
                    lookupAction("Email User", "envelope") {
                        onEmailUser(user)
                    }
                }
            }

            if let actionMessage {
                Text(actionMessage)
                    .font(.caption)
                    .foregroundStyle(actionError ? Color.negative : Color.positive)
            }
            if isActing {
                ProgressView().controlSize(.small)
            }
        }
    }

    private func followGraphSection(_ user: UserLookupResult) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("FOLLOW GRAPH")
                    .font(.system(size: 9, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Theme.tertiaryText)
                Spacer()
                Button(showFollowGraph ? "Hide" : "Show") {
                    showFollowGraph.toggle()
                    if showFollowGraph && followGraph.isEmpty { loadFollows(user) }
                }
                .font(.caption)
                .buttonStyle(.borderless)
            }

            if showFollowGraph {
                Picker("Direction", selection: $followDirection) {
                    ForEach(FollowDirection.allCases) { dir in
                        Text(dir.title).tag(dir)
                    }
                }
                .pickerStyle(.segmented)
                .onChange(of: followDirection) { _, _ in loadFollows(user) }

                if isLoadingFollows {
                    ProgressView().controlSize(.small)
                } else if followGraph.isEmpty {
                    Text("No \(followDirection.title.lowercased()) found.")
                        .font(.caption)
                        .foregroundStyle(Theme.tertiaryText)
                } else {
                    ForEach(followGraph.prefix(20)) { edge in
                        HStack {
                            Text(edge.displayName).font(.callout)
                            Spacer()
                            Button("Lookup") {
                                query = edge.username ?? edge.email ?? edge.id
                                search()
                            }
                            .font(.caption)
                            .buttonStyle(.borderless)
                        }
                    }
                    if followGraph.count > 20 {
                        Text("+ \(followGraph.count - 20) more")
                            .font(.caption)
                            .foregroundStyle(Theme.tertiaryText)
                    }
                }
            }
        }
    }

    private func lookupAction(_ title: String, _ symbol: String, destructive: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: symbol).font(.system(size: 10))
                Text(title).font(.system(size: 11, weight: .medium))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                destructive ? Color.negative.opacity(0.15) : ServiceKind.supabase.tint.opacity(0.18),
                in: Capsule()
            )
            .foregroundStyle(destructive ? Color.negative : ServiceKind.supabase.tint)
        }
        .buttonStyle(.plain)
        .disabled(isActing)
    }

    private func stat(_ title: String, _ value: String, _ symbol: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol).font(.caption2).foregroundStyle(ServiceKind.supabase.tint)
            VStack(alignment: .leading, spacing: 0) {
                Text(title).font(.system(size: 9, weight: .medium)).foregroundStyle(Theme.tertiaryText)
                Text(value).font(.caption.weight(.semibold))
            }
        }
    }

    private func search() {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return }
        isSearching = true
        notFound = false
        result = nil
        followGraph = []
        showFollowGraph = false
        authDisabled = false
        actionMessage = nil
        timeline = []
        Task {
            let found = await onSearch(q)
            result = found
            notFound = found == nil
            isSearching = false
            if let found { loadTimeline(found.id) }
        }
    }

    private func loadTimeline(_ userId: String) {
        loadingTimeline = true
        timeline = []
        Task {
            timeline = await onFetchTimeline(userId)
            loadingTimeline = false
        }
    }

    private func refreshUser(_ user: UserLookupResult) async {
        if let updated = await onRefresh(user) {
            result = updated
        }
    }

    private func loadFollows(_ user: UserLookupResult) {
        isLoadingFollows = true
        Task {
            followGraph = await onFetchFollowGraph(user.id, followDirection)
            isLoadingFollows = false
        }
    }

    private func copyBundle(_ user: UserLookupResult) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(user.supportBundleText(), forType: .string)
        let label = user.username.map { "@\($0)" } ?? user.email
        log.log("Support bundle copied for \(label)", symbol: "doc.on.doc", level: .success)
        copiedBundle = true
        actionMessage = "Support bundle copied"
        actionError = false
        Task {
            try? await Task.sleep(for: .seconds(2))
            copiedBundle = false
        }
    }

    private func runAction(_ progress: String, _ work: @escaping () async throws -> Void) {
        isActing = true
        actionMessage = progress
        actionError = false
        Task {
            do {
                try await work()
                if actionMessage == progress { actionMessage = "Done" }
            } catch {
                actionMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
                actionError = true
            }
            isActing = false
        }
    }
}

/// Simple wrapping layout for action chips.
private struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let result = arrange(proposal: proposal, subviews: subviews)
        return result.size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = arrange(proposal: proposal, subviews: subviews)
        for (index, position) in result.positions.enumerated() {
            subviews[index].place(at: CGPoint(x: bounds.minX + position.x, y: bounds.minY + position.y),
                                  proposal: .unspecified)
        }
    }

    private func arrange(proposal: ProposedViewSize, subviews: Subviews) -> (size: CGSize, positions: [CGPoint]) {
        let maxWidth = proposal.width ?? .infinity
        var positions: [CGPoint] = []
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > maxWidth, x > 0 {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            positions.append(CGPoint(x: x, y: y))
            rowHeight = max(rowHeight, size.height)
            x += size.width + spacing
        }

        return (CGSize(width: maxWidth, height: y + rowHeight), positions)
    }
}
