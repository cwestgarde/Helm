import SwiftUI

/// Shown when a service has no credentials yet.
struct NeedsSetupView: View {
    var kind: ServiceKind
    var openSettings: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "key.horizontal.fill")
                .font(.system(size: 30))
                .foregroundStyle(kind.tint)
            Text("Connect \(kind.title)")
                .font(.title3.weight(.semibold))
            Text(FlavourText.States.needsSetupBody(for: kind))
                .font(.subheadline)
                .foregroundStyle(Theme.secondaryText)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 360)
            Button("Open Settings", action: openSettings)
                .buttonStyle(.borderedProminent)
                .tint(kind.tint)
        }
        .frame(maxWidth: .infinity, minHeight: 320)
    }
}

/// Shown when a request fails.
struct FailureView: View {
    var message: String
    var retry: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 28))
                .foregroundStyle(Color.warning)
            Text(FlavourText.States.failureHeadline)
                .font(.title3.weight(.semibold))
            Text(message)
                .font(.caption)
                .foregroundStyle(Theme.secondaryText)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)
            Button("Try Again", action: retry)
                .buttonStyle(.bordered)
        }
        .frame(maxWidth: .infinity, minHeight: 320)
    }
}

struct LoadingView: View {
    var body: some View {
        VStack(spacing: 12) {
            ProgressView()
            Text(FlavourText.States.loading)
                .font(.caption)
                .foregroundStyle(Theme.secondaryText)
        }
        .frame(maxWidth: .infinity, minHeight: 320)
    }
}

/// Responsive grid for metric tiles.
struct MetricGrid: View {
    var items: [MetricItem]
    var tint: Color

    private let columns = [GridItem(.adaptive(minimum: 220), spacing: Theme.cardSpacing)]

    var body: some View {
        LazyVGrid(columns: columns, spacing: Theme.cardSpacing) {
            ForEach(items) { item in
                MetricTile(item: item, tint: tint)
            }
        }
    }
}
