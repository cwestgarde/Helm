import SwiftUI

struct UserSegmentsPanel: View {
    var onLoad: (UserSegment) async -> UserSegmentResult
    var onSelectUser: (SegmentUser) -> Void

    @State private var selected: UserSegment?
    @State private var result: UserSegmentResult?
    @State private var isLoading = false

    var body: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Label("USER SEGMENTS", systemImage: "person.3.sequence.fill")
                        .font(.system(size: 10, weight: .semibold))
                        .tracking(0.6)
                        .foregroundStyle(Theme.secondaryText)
                    Spacer()
                    if isLoading {
                        ProgressView().controlSize(.small)
                    }
                }

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 8)], spacing: 8) {
                    ForEach(UserSegment.allCases) { segment in
                        Button { load(segment) } label: {
                            segmentChip(segment)
                        }
                        .buttonStyle(.plain)
                    }
                }

                if let result {
                    segmentResults(result)
                }
            }
        }
    }

    private func segmentChip(_ segment: UserSegment) -> some View {
        let active = selected == segment
        return HStack(spacing: 8) {
            Image(systemName: segment.symbol)
                .font(.caption)
                .foregroundStyle(active ? Color.black : ServiceKind.supabase.tint)
            VStack(alignment: .leading, spacing: 2) {
                Text(segment.title)
                    .font(.caption.weight(.semibold))
                Text(segment.subtitle)
                    .font(.system(size: 9))
                    .foregroundStyle(active ? Color.black.opacity(0.7) : Theme.tertiaryText)
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            active ? ServiceKind.supabase.tint : ServiceKind.supabase.tint.opacity(0.1),
            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
        )
        .foregroundStyle(active ? Color.black : Color.primary)
    }

    private func segmentResults(_ result: UserSegmentResult) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("\(result.count) user\(result.count == 1 ? "" : "s") · \(result.segment.title)")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.secondaryText)

            if result.users.isEmpty {
                Text("No users in this segment.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.tertiaryText)
            } else {
                ForEach(result.users.prefix(25)) { user in
                    Button { onSelectUser(user) } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(user.displayName).font(.callout)
                                Text(user.detail).font(.caption).foregroundStyle(Theme.tertiaryText)
                            }
                            Spacer()
                            Image(systemName: "arrow.right.circle")
                                .font(.caption)
                                .foregroundStyle(ServiceKind.supabase.tint)
                        }
                        .padding(.vertical, 4)
                    }
                    .buttonStyle(.plain)
                }
                if result.users.count > 25 {
                    Text("+ \(result.users.count - 25) more")
                        .font(.caption)
                        .foregroundStyle(Theme.tertiaryText)
                }
            }
        }
        .padding(10)
        .background(ServiceKind.supabase.tint.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
    }

    private func load(_ segment: UserSegment) {
        selected = segment
        isLoading = true
        result = nil
        Task {
            result = await onLoad(segment)
            isLoading = false
        }
    }
}
