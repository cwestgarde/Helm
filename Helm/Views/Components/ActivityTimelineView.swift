import SwiftUI

/// Scrollable per-user activity feed — posts, likes, comments, follows.
struct ActivityTimelineView: View {
    var events: [ActivityEvent]
    var isLoading: Bool

    private let accent = Color(red: 0.2, green: 0.95, blue: 0.45)

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("ACTIVITY TIMELINE", systemImage: "clock.arrow.circlepath")
                    .font(.system(size: 9, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Theme.tertiaryText)
                Spacer()
                if isLoading {
                    ProgressView().controlSize(.small)
                } else {
                    Text("\(events.count) events")
                        .font(.system(size: 9, design: .monospaced))
                        .foregroundStyle(Theme.tertiaryText)
                }
            }

            if isLoading && events.isEmpty {
                Text("Loading timeline…")
                    .font(.caption)
                    .foregroundStyle(Theme.tertiaryText)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 8)
            } else if events.isEmpty {
                Text("No recorded activity yet.")
                    .font(.caption)
                    .foregroundStyle(Theme.tertiaryText)
                    .padding(.vertical, 8)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(events.enumerated()), id: \.element.id) { index, event in
                            timelineRow(event, isLast: index == events.count - 1)
                        }
                    }
                }
                .frame(maxHeight: 200)
                .background(Color.black.opacity(0.35), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(accent.opacity(0.2), lineWidth: 1)
                )
            }
        }
    }

    private func timelineRow(_ event: ActivityEvent, isLast: Bool) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 0) {
                ZStack {
                    Circle()
                        .fill(ServiceKind.supabase.tint.opacity(0.2))
                        .frame(width: 28, height: 28)
                    Image(systemName: event.symbol)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(ServiceKind.supabase.tint)
                }
                if !isLast {
                    Rectangle()
                        .fill(accent.opacity(0.2))
                        .frame(width: 2)
                        .frame(maxHeight: .infinity)
                }
            }
            .frame(width: 28)

            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(event.kind.uppercased())
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundStyle(accent.opacity(0.8))
                    Spacer()
                    Text(event.relativeTime)
                        .font(.system(size: 9, design: .monospaced))
                        .foregroundStyle(Theme.tertiaryText)
                }
                Text(event.summary)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.primary)
                Text(event.date.formatted(date: .abbreviated, time: .shortened))
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(Theme.tertiaryText)
            }
            .padding(.bottom, isLast ? 10 : 14)
        }
        .padding(.horizontal, 12)
        .padding(.top, 10)
    }
}
