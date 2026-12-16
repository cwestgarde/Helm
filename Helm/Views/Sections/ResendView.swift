import SwiftUI

@MainActor
@Observable
final class ResendViewModel {
    var state: LoadState<ResendSummary> = .idle

    func load(_ creds: ResendCredentials) async {
        guard creds.isConfigured else { state = .needsSetup; return }
        state = .loading
        do {
            state = .loaded(try await ResendService(credentials: creds).summary())
        } catch {
            state = .failed(CloudflareViewModel.describe(error))
        }
    }
}

struct ResendView: View {
    @Environment(CredentialStore.self) private var store
    @Environment(\.openSettings) private var openSettings
    @Environment(\.openURL) private var openURL
    @State private var model = ResendViewModel()
    @State private var defaultFromEmail: String?

    private func actions() -> [ActionButton] {
        ServiceActions.buttons(for: .resend, store: store) { openURL($0) }
    }

    var body: some View {
        SectionScaffold(
            kind: .resend,
            subtitle: FlavourText.sectionSubtitle(for: .resend),
            status: status,
            isLoading: model.state.isLoading,
            onRefresh: refresh
        ) {
            content
        }
        .task(id: store.resend) { await model.load(store.resend) }
    }

    @ViewBuilder
    private var content: some View {
        switch model.state {
        case .idle, .loading:
            LoadingView()
        case .needsSetup:
            NeedsSetupView(kind: .resend) { openSettings() }
        case let .failed(message):
            FailureView(message: message, retry: refresh)
        case let .loaded(summary):
            VStack(alignment: .leading, spacing: Theme.cardSpacing) {
                ActionBar(actions: actions(), tint: ServiceKind.resend.tint)
                EmailComposerPanel(defaultFrom: defaultFromEmail) { from, to, subject, body in
                    let result = try await ResendService(credentials: store.resend)
                        .sendEmail(from: from, to: to, subject: subject, body: body)
                    _ = result
                }
                .task {
                    defaultFromEmail = await ResendService(credentials: store.resend).defaultFromAddress()
                }
                MetricGrid(items: [
                    MetricItem(title: "Domains", value: "\(summary.domains.count)",
                               caption: FlavourText.Metrics.sendingDomains, systemImage: "globe"),
                    MetricItem(title: "Audiences", value: "\(summary.audienceCount)",
                               caption: FlavourText.Metrics.contactLists, systemImage: "person.3.fill"),
                    MetricItem(title: "Broadcasts", value: "\(summary.broadcastCount)",
                               caption: FlavourText.Metrics.campaigns, systemImage: "megaphone.fill")
                ], tint: ServiceKind.resend.tint)

                domainList(summary)
            }
        }
    }

    private func domainList(_ s: ResendSummary) -> some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("DOMAINS")
                    .font(.system(size: 10, weight: .semibold)).tracking(0.6)
                    .foregroundStyle(Theme.secondaryText)
                if s.domains.isEmpty {
                    Text(FlavourText.States.noDomains)
                        .font(.subheadline).foregroundStyle(Theme.tertiaryText)
                } else {
                    ForEach(s.domains) { domain in
                        HStack {
                            Image(systemName: "globe").foregroundStyle(ServiceKind.resend.tint)
                            Text(domain.name).font(.callout)
                            Spacer()
                            StatusPill(text: domain.status.capitalized,
                                       kind: domain.status == "verified" ? .good : .warn)
                        }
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

    private func refresh() { Task { await model.load(store.resend) } }
}
