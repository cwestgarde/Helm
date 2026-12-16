import SwiftUI
import AppKit

struct OverviewView: View {
    @Environment(CredentialStore.self) private var store
    @Environment(AppModel.self) private var app
    @Environment(ActionLog.self) private var log
    @Environment(\.openSettings) private var openSettings
    @Environment(\.openURL) private var openURL

    @State private var model = OverviewModel()
    @State private var copied = false
    @State private var showIncidentMode = false

    private var signature: String {
        let loaded = store.isKeychainLoaded ? "1" : "0"
        let configured = ServiceKind.services.map { store.isConfigured($0) ? "1" : "0" }.joined()
        return "\(loaded)\(configured)-\(app.overviewRefreshNonce)"
    }

    var body: some View {
        HStack(alignment: .top, spacing: Theme.cardSpacing) {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.cardSpacing) {
                    commandHeader
                    constellationPanel
                    telemetryPanel
                    healthPanel
                    controlDeck
                }
            }
            .frame(maxWidth: .infinity)

            serviceRail
                .frame(width: 236)
        }
        .padding(Theme.gutter)
        .task(id: signature) {
            let skipHealthPing = app.overviewRefreshNonce > 0
            await model.loadAll(store, includeHealthPing: !skipHealthPing)
            if app.overviewRefreshNonce > 0 {
                log.log("Overview metrics refreshed", symbol: "arrow.clockwise", level: .success)
            }
        }
        .onChange(of: app.triggerIncidentMode) { _, trigger in
            if trigger {
                showIncidentMode = true
                app.triggerIncidentMode = false
            }
        }
        .onChange(of: app.triggerCopyReport) { _, trigger in
            if trigger {
                copyReport()
                app.triggerCopyReport = false
            }
        }
        .sheet(isPresented: $showIncidentMode) {
            IncidentModeView(
                probes: model.healthProbes,
                isPinging: model.isPinging,
                reportText: model.reportText(),
                store: store,
                onPing: { await model.pingHealth(store) },
                onPurge: {
                    try await CloudflareService(credentials: store.cloudflare).purgeEverything()
                    log.log("Cache purged via Incident Mode", symbol: "trash", level: .destructive)
                }
            )
        }
    }

    private func reload() { Task { await model.loadAll(store) } }

    // MARK: Command header

    private var commandHeader: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Circle().fill(Color.skylCyan).frame(width: 7, height: 7).glow(.skylCyan, radius: 4)
                    Text(FlavourText.Overview.greeting.uppercased())
                        .hudLabel()
                        .foregroundStyle(Color.skylCyan)
                }
                Text(AppInfo.name)
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                Text(FlavourText.Overview.tagline)
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryText)
            }
            Spacer()
            BoardRoomButton { app.showBoardRoom = true }
            VStack(alignment: .trailing, spacing: 4) {
                LiveClock()
                Text(lastUpdatedText)
                    .font(.system(size: 9, weight: .medium, design: .monospaced))
                    .foregroundStyle(Theme.tertiaryText)
                refreshButton
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity)
        .consolePanel(glow: false)
    }

    private var lastUpdatedText: String {
        guard let date = model.lastUpdated else { return "SYNCING…" }
        return "SYNCED \(date.formatted(date: .omitted, time: .shortened))".uppercased()
    }

    private var refreshButton: some View {
        Button(action: reload) {
            HStack(spacing: 6) {
                Image(systemName: "arrow.clockwise")
                    .rotationEffect(.degrees(model.isLoading ? 360 : 0))
                    .animation(model.isLoading ? .linear(duration: 1).repeatForever(autoreverses: false) : .default,
                               value: model.isLoading)
                Text("Refresh All").font(.system(size: 11, weight: .semibold))
            }
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(Color.skylCyan.opacity(0.18), in: Capsule())
            .foregroundStyle(Color.skylCyan)
        }
        .buttonStyle(.plain)
        .disabled(model.isLoading)
    }

    // MARK: Constellation

    private var constellationPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("DATALINK ARRAY", systemImage: "antenna.radiowaves.left.and.right")
                .hudLabel()
                .foregroundStyle(Theme.secondaryText)
            ConnectionConstellation(statuses: model.status,
                                    onlineCount: model.onlineCount) { kind in
                app.selection = kind
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity)
        .consolePanel(glow: false)
    }

    // MARK: Telemetry gauges

    private var telemetryPanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("LIVE TELEMETRY", systemImage: "gauge.with.dots.needle.67percent")
                .hudLabel()
                .foregroundStyle(Theme.secondaryText)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 18)], spacing: 18) {
                TelemetryGaugeTile(title: "Traffic", value: model.metrics.requests7d,
                                   maxValue: niceMax(model.metrics.requests7d),
                                   tint: ServiceKind.cloudflare.tint, systemImage: "arrow.left.arrow.right",
                                   format: { $0.compact }, enabled: model.state(.cloudflare) == .online,
                                   priorValue: model.metrics.requestsPrior7d,
                                   series: model.metrics.requestSeries)
                TelemetryGaugeTile(title: "Visitors", value: model.metrics.uniques7d,
                                   maxValue: niceMax(model.metrics.uniques7d),
                                   tint: .skylCyan, systemImage: "person.2.fill",
                                   format: { $0.compact }, enabled: model.state(.cloudflare) == .online,
                                   priorValue: model.metrics.uniquesPrior7d,
                                   series: model.metrics.uniqueSeries)
                TelemetryGaugeTile(title: "New Users", value: Double(model.metrics.newUsers7d),
                                   maxValue: niceMax(Double(max(model.metrics.newUsers7d, model.metrics.newUsersPrior7d, 1))),
                                   tint: ServiceKind.supabase.tint, systemImage: "person.badge.plus",
                                   format: { String(Int($0)) }, enabled: model.state(.supabase) == .online,
                                   priorValue: Double(model.metrics.newUsersPrior7d),
                                   series: model.metrics.signupSeries)
                TelemetryGaugeTile(title: "Total Users", value: Double(model.metrics.users),
                                   maxValue: niceMax(Double(model.metrics.users)),
                                   tint: ServiceKind.supabase.tint.opacity(0.7), systemImage: "person.crop.circle.fill",
                                   format: { String(Int($0)) }, enabled: model.state(.supabase) == .online,
                                   priorValue: nil, series: nil)
                TelemetryGaugeTile(title: "Threats", value: model.metrics.threats7d,
                                   maxValue: niceMax(model.metrics.threats7d),
                                   tint: .warning, systemImage: "shield.lefthalf.filled",
                                   format: { $0.compact }, enabled: model.state(.cloudflare) == .online,
                                   priorValue: model.metrics.threatsPrior7d,
                                   series: nil)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity)
        .consolePanel(glow: false)
    }

    private func niceMax(_ value: Double) -> Double { value <= 0 ? 1 : value * 1.3 }

    // MARK: Health

    private var healthPanel: some View {
        HealthCheckPanel(probes: model.healthProbes, isRunning: model.isPinging) {
            Task { await model.pingHealth(store) }
        }
    }

    // MARK: Control deck

    private var controlDeck: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("CONTROL DECK", systemImage: "slider.horizontal.3")
                    .hudLabel()
                    .foregroundStyle(Theme.secondaryText)
                Spacer()
                if copied {
                    Text("REPORT COPIED")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundStyle(Color.positive)
                        .transition(.opacity)
                }
            }
            HStack(spacing: 10) {
                deckButton("Refresh All", "arrow.clockwise", .primary, action: reload)
                deckButton("Incident Mode", "flame.fill", .secondary) {
                    showIncidentMode = true
                    log.log("Incident Mode opened", symbol: "exclamationmark.triangle.fill", level: .warn)
                }
                deckButton("Copy Report", "doc.on.doc", .secondary, action: copyReport)
                deckButton("Settings", "gearshape", .secondary) { openSettings() }
                Spacer(minLength: 0)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .consolePanel(glow: false)
    }

    private func deckButton(_ title: String, _ symbol: String, _ style: ActionButton.Style, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: symbol).font(.system(size: 11, weight: .semibold))
                Text(title).font(.system(size: 12, weight: .medium))
            }
            .padding(.horizontal, 12).padding(.vertical, 7)
            .background((style == .primary ? Color.skylCyan.opacity(0.9) : Color.skylCyan.opacity(0.16)),
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .foregroundStyle(style == .primary ? Color.black : Color.skylCyan)
        }
        .buttonStyle(.plain)
    }

    private func copyReport() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(model.reportText(), forType: .string)
        log.log("Stack report copied to clipboard", symbol: "doc.on.doc", level: .success)
        withAnimation { copied = true }
        Task {
            try? await Task.sleep(for: .seconds(2))
            withAnimation { copied = false }
        }
    }

    // MARK: Right rail

    private var serviceRail: some View {
        ServiceStatusRail(statuses: model.status, detail: detail(for:)) { kind in
            app.selection = kind
        }
    }

    private func detail(for kind: ServiceKind) -> String {
        let m = model.metrics
        guard model.state(kind) == .online else { return FlavourText.serviceCardBlurb(for: kind) }
        switch kind {
        case .cloudflare: return "\(m.requests7d.compact) requests · 7d"
        case .supabase:   return "\(m.users)\(m.usersApprox ? "+" : "") users · \(m.tables) tables"
        case .appStore:   return m.latestBuild.map { "build \($0) · \(String(format: "%.1f", m.avgRating))★" } ?? "\(m.apps) apps"
        case .eas:        return m.easConnected ? m.easAccount : "linked"
        case .resend:     return "\(m.domainsVerified)/\(m.domainsTotal) domains verified"
        default:          return ""
        }
    }
}

/// Isolated 1 Hz clock — lives in its own tiny view so the 1-second tick only
/// invalidates this Text, not the entire commandHeader or OverviewView body.
private struct LiveClock: View {
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            Text(context.date.formatted(date: .omitted, time: .standard))
                .font(.system(size: 15, weight: .semibold, design: .monospaced))
                .foregroundStyle(.primary)
        }
    }
}
