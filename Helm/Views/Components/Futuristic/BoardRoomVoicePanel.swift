import SwiftUI

/// Right-rail customer sentiment — large rating + latest review over the portrait zone.
struct BoardRoomVoicePanel: View {
    var appStore: AppStoreBusinessDetail

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionHeader

            VStack(alignment: .leading, spacing: 18) {
                if let rating = appStore.averageRating, rating > 0 {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(String(format: "%.1f", rating))
                            .font(.system(size: 56, weight: .bold, design: .rounded))
                            .foregroundStyle(Color.boardGoldBright)
                        Text("★")
                            .font(.system(size: 36, weight: .bold))
                            .foregroundStyle(Color.boardGold)
                            .offset(y: -4)
                    }

                    if let count = appStore.reviewCount {
                        Text("\(count) reviews · App Store")
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundStyle(Theme.secondaryText)
                    }
                } else {
                    Text("—")
                        .font(.system(size: 48, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.boardGoldBright.opacity(0.5))
                    Text("No App Store rating yet")
                        .font(.caption)
                        .foregroundStyle(Theme.tertiaryText)
                }

                Rectangle()
                    .fill(Color.boardGold.opacity(0.2))
                    .frame(height: 1)

                reviewBlock
            }
            .padding(22)
        }
        .frame(width: 340)
        .boardRoomVoiceStyle()
    }

    private var sectionHeader: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: "quote.bubble.fill")
                    .font(.caption)
                    .foregroundStyle(Color.boardGold)
                Text("VOICE OF THE CUSTOMER")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .tracking(1.6)
                    .foregroundStyle(Color.boardGold.opacity(0.9))
            }
            Text("What users are saying this week")
                .font(.system(size: 12, weight: .medium, design: .serif))
                .italic()
                .foregroundStyle(Theme.secondaryText)
        }
        .padding(.horizontal, 22)
        .padding(.top, 20)
        .padding(.bottom, 4)
    }

    @ViewBuilder
    private var reviewBlock: some View {
        if let title = appStore.latestReviewTitle, let stars = appStore.latestReviewRating {
            VStack(alignment: .leading, spacing: 10) {
                Text("LATEST REVIEW")
                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                    .tracking(1.2)
                    .foregroundStyle(Theme.tertiaryText)

                Text(starLine(stars))
                    .font(.system(size: 14))
                    .foregroundStyle(Color.boardGold)

                Text("\"\(title)\"")
                    .font(.system(size: 17, weight: .medium, design: .serif))
                    .foregroundStyle(.primary)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } else if appStore.appName != nil {
            VStack(alignment: .leading, spacing: 8) {
                Text("NO RECENT REVIEW")
                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(Theme.tertiaryText)
                Text("App Store is connected — waiting on the next customer review to surface here.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } else {
            VStack(alignment: .leading, spacing: 8) {
                Text("NOT CONNECTED")
                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(Theme.tertiaryText)
                Text("Link App Store Connect in Settings to hear from your users.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func starLine(_ stars: Int) -> String {
        String(repeating: "★", count: stars) + String(repeating: "☆", count: max(0, 5 - stars))
    }
}

private extension View {
    func boardRoomVoiceStyle() -> some View {
        background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.black.opacity(0.28))
        )
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(.ultraThinMaterial.opacity(0.4))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [Color.boardGold.opacity(0.5), Color.boardGold.opacity(0.12)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        )
        .shadow(color: Color.boardGold.opacity(0.1), radius: 20, y: 8)
    }
}
