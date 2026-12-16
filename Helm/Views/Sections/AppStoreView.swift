import SwiftUI

@MainActor
@Observable
final class AppStoreViewModel {
    var state: LoadState<AppStoreSummary> = .idle

    func load(_ creds: AppStoreConnectCredentials) async {
        guard creds.isConfigured else { state = .needsSetup; return }
        state = .loading
        do {
            state = .loaded(try await AppStoreConnectService(credentials: creds).summary())
        } catch {
            state = .failed(CloudflareViewModel.describe(error))
        }
    }
}

struct AppStoreView: View {
    @Environment(CredentialStore.self) private var store
    @Environment(\.openSettings) private var openSettings
    @Environment(\.openURL) private var openURL
    @State private var model = AppStoreViewModel()

    private func actions() -> [ActionButton] {
        ServiceActions.buttons(for: .appStore, store: store) { openURL($0) }
    }

    var body: some View {
        SectionScaffold(
            kind: .appStore,
            subtitle: FlavourText.sectionSubtitle(for: .appStore),
            status: status,
            isLoading: model.state.isLoading,
            onRefresh: refresh
        ) {
            content
        }
        .task(id: store.appStore) { await model.load(store.appStore) }
    }

    @ViewBuilder
    private var content: some View {
        switch model.state {
        case .idle, .loading:
            LoadingView()
        case .needsSetup:
            NeedsSetupView(kind: .appStore) { openSettings() }
        case let .failed(message):
            FailureView(message: message, retry: refresh)
        case let .loaded(summary):
            VStack(alignment: .leading, spacing: Theme.cardSpacing) {
                ActionBar(actions: actions(), tint: ServiceKind.appStore.tint)
                MetricGrid(items: tiles(summary), tint: ServiceKind.appStore.tint)
                appList(summary)
            }
        }
    }

    private func tiles(_ s: AppStoreSummary) -> [MetricItem] {
        var items: [MetricItem] = [
            MetricItem(title: "Apps", value: "\(s.apps.count)", caption: FlavourText.Metrics.appsInAccount,
                       systemImage: "app.badge.fill")
        ]
        if let version = s.latestBuildVersion {
            items.append(MetricItem(title: "Latest Build", value: version,
                                    caption: s.latestBuildState?.capitalized, systemImage: "hammer.fill"))
        }
        if let rating = s.averageRating, rating > 0 {
            items.append(MetricItem(title: "Avg Rating", value: String(format: "%.2f", rating),
                                    caption: "\(s.reviewSampleCount ?? 0) \(FlavourText.Metrics.recentReviews)", systemImage: "star.fill"))
        }
        return items
    }

    private func appList(_ s: AppStoreSummary) -> some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("APPS")
                    .font(.system(size: 10, weight: .semibold)).tracking(0.6)
                    .foregroundStyle(Theme.secondaryText)
                ForEach(s.apps, id: \.self) { name in
                    HStack(spacing: 8) {
                        Image(systemName: "app.fill").foregroundStyle(ServiceKind.appStore.tint)
                        Text(name).font(.callout)
                    }
                }
            }
        }
    }

    private var status: (String, StatusPill.Kind)? {
        switch model.state {
        case .loaded: return ("Connected", .good)
        case .failed: return ("Error", .bad)
        default: return nil
        }
    }

    private func refresh() { Task { await model.load(store.appStore) } }
}
