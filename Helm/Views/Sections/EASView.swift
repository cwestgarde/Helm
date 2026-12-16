import SwiftUI

@MainActor
@Observable
final class EASViewModel {
    var state: LoadState<EASSummary> = .idle

    func load(_ creds: EASCredentials) async {
        guard creds.isConfigured else { state = .needsSetup; return }
        state = .loading
        do {
            state = .loaded(try await EASService(credentials: creds).summary())
        } catch {
            state = .failed(CloudflareViewModel.describe(error))
        }
    }
}

struct EASView: View {
    @Environment(CredentialStore.self) private var store
    @Environment(\.openSettings) private var openSettings
    @Environment(\.openURL) private var openURL
    @State private var model = EASViewModel()

    private func actions() -> [ActionButton] {
        ServiceActions.buttons(for: .eas, store: store) { openURL($0) }
    }

    var body: some View {
        SectionScaffold(
            kind: .eas,
            subtitle: FlavourText.sectionSubtitle(for: .eas),
            status: status,
            isLoading: model.state.isLoading,
            onRefresh: refresh
        ) {
            content
        }
        .task(id: store.eas) { await model.load(store.eas) }
    }

    @ViewBuilder
    private var content: some View {
        switch model.state {
        case .idle, .loading:
            LoadingView()
        case .needsSetup:
            NeedsSetupView(kind: .eas) { openSettings() }
        case let .failed(message):
            FailureView(message: message, retry: refresh)
        case let .loaded(summary):
            VStack(alignment: .leading, spacing: Theme.cardSpacing) {
                ActionBar(actions: actions(), tint: ServiceKind.eas.tint)
                MetricGrid(items: [
                    MetricItem(title: "Account", value: summary.account,
                               caption: FlavourText.Metrics.expoActor, systemImage: "person.badge.key.fill"),
                    MetricItem(title: "Token", value: summary.connected ? "Valid" : "Invalid",
                               caption: FlavourText.Metrics.easAccess, systemImage: "checkmark.seal.fill")
                ], tint: ServiceKind.eas.tint)

                GlassCard {
                    Label(FlavourText.States.easComingSoon, systemImage: "info.circle")
                        .font(.subheadline)
                        .foregroundStyle(Theme.secondaryText)
                }
            }
        }
    }

    private var status: (String, StatusPill.Kind)? {
        switch model.state {
        case let .loaded(s): return (s.connected ? "Connected" : "Token invalid", s.connected ? .good : .bad)
        case .failed: return ("Error", .bad)
        default: return nil
        }
    }

    private func refresh() { Task { await model.load(store.eas) } }
}
