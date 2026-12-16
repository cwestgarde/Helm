import SwiftUI

@MainActor
@Observable
final class CloudflareViewModel {
    var state: LoadState<CloudflareSummary> = .idle

    func load(_ creds: CloudflareCredentials) async {
        guard creds.isConfigured else { state = .needsSetup; return }
        state = .loading
        do {
            state = .loaded(try await CloudflareService(credentials: creds).summary())
        } catch {
            state = .failed(Self.describe(error))
        }
    }

    static func describe(_ error: Error) -> String {
        (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
    }
}

struct CloudflareView: View {
    @Environment(CredentialStore.self) private var store
    @Environment(ActionLog.self) private var log
    @Environment(\.openSettings) private var openSettings
    @Environment(\.openURL) private var openURL
    @State private var model = CloudflareViewModel()
    @State private var showPurgeConfirm = false
    @State private var purgeMessage: String?

    var body: some View {
        SectionScaffold(
            kind: .cloudflare,
            subtitle: FlavourText.sectionSubtitle(for: .cloudflare),
            status: status,
            isLoading: model.state.isLoading,
            onRefresh: refresh
        ) {
            content
        }
        .task(id: store.cloudflare) { await model.load(store.cloudflare) }
        .confirmationDialog("Purge the entire Cloudflare cache?",
                            isPresented: $showPurgeConfirm, titleVisibility: .visible) {
            Button("Purge Everything", role: .destructive) { purge() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This clears all cached assets for the zone. Visitors will hit your origin until the cache rebuilds.")
        }
    }

    private func actions() -> [ActionButton] {
        var list = ServiceActions.buttons(for: .cloudflare, store: store) { openURL($0) }
        list.insert(ActionButton(title: "Purge Cache", symbol: "trash", style: .destructive) {
            showPurgeConfirm = true
        }, at: 0)
        return list
    }

    private func purge() {
        purgeMessage = "Purging cache…"
        Task {
            do {
                try await CloudflareService(credentials: store.cloudflare).purgeEverything()
                log.log("Cloudflare cache purged (full zone)", symbol: "trash", level: .destructive)
                purgeMessage = "Cache purged successfully."
            } catch {
                purgeMessage = "Purge failed: \(CloudflareViewModel.describe(error))"
            }
            try? await Task.sleep(for: .seconds(4))
            purgeMessage = nil
        }
    }

    @ViewBuilder
    private var content: some View {
        switch model.state {
        case .idle, .loading:
            LoadingView()
        case .needsSetup:
            NeedsSetupView(kind: .cloudflare) { openSettings() }
        case let .failed(message):
            FailureView(message: message, retry: refresh)
        case let .loaded(summary):
            VStack(alignment: .leading, spacing: Theme.cardSpacing) {
                ActionBar(actions: actions(), tint: ServiceKind.cloudflare.tint)
                if let purgeMessage {
                    Label(purgeMessage, systemImage: "trash")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Theme.secondaryText)
                        .padding(.horizontal, 4)
                }
                MetricGrid(items: tiles(summary), tint: ServiceKind.cloudflare.tint)
            }
        }
    }

    private func tiles(_ s: CloudflareSummary) -> [MetricItem] {
        [
            MetricItem(title: "Requests", value: s.requests7d.compact, caption: "last 7 days",
                       systemImage: "arrow.left.arrow.right", series: s.dailyRequests),
            MetricItem(title: "Bandwidth", value: ByteCountFormatter.string(fromByteCount: Int64(s.bandwidth7d), countStyle: .binary),
                       caption: "last 7 days", systemImage: "speedometer"),
            MetricItem(title: "Unique Visitors", value: s.uniques7d.compact, caption: "last 7 days",
                       systemImage: "person.2.fill"),
            MetricItem(title: "Threats Blocked", value: s.threats7d.compact, caption: FlavourText.Metrics.threatsBlocked,
                       systemImage: "shield.lefthalf.filled")
        ]
    }

    private var status: (String, StatusPill.Kind)? {
        switch model.state {
        case let .loaded(s):
            return (s.status.capitalized, s.status == "active" ? .good : .warn)
        case .failed: return ("Error", .bad)
        default: return nil
        }
    }

    private func refresh() { Task { await model.load(store.cloudflare) } }
}
