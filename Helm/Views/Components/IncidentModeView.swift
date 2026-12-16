import SwiftUI
import AppKit

struct IncidentModeView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    var probes: [HealthProbe]
    var isPinging: Bool
    var reportText: String
    var store: CredentialStore
    var onPing: () async -> Void
    var onPurge: () async throws -> Void

    @State private var copied = false
    @State private var purgeConfirm = false
    @State private var statusMessage: String?
    @State private var isPurging = false

    private var redCount: Int { probes.filter { !$0.ok }.count }
    private var isOnFire: Bool { redCount > 0 }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider().opacity(0.3)
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.cardSpacing) {
                    statusBanner
                    healthSection
                    actionsSection
                    linksSection
                }
                .padding(20)
            }
        }
        .frame(width: 520, height: 560)
        .background(.ultraThinMaterial)
        .confirmationDialog("Purge entire Cloudflare cache?",
                            isPresented: $purgeConfirm, titleVisibility: .visible) {
            Button("Purge Everything", role: .destructive) { runPurge() }
            Button("Cancel", role: .cancel) {}
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Label("INCIDENT MODE", systemImage: "flame.fill")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(isOnFire ? Color.negative : Color.positive)
                Text(isOnFire ? "\(redCount) probe\(redCount == 1 ? "" : "s") failing" : "All probes green")
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryText)
            }
            Spacer()
            Button("Close") { dismiss() }
                .keyboardShortcut(.cancelAction)
        }
        .padding(20)
    }

    private var statusBanner: some View {
        HStack(spacing: 12) {
            Image(systemName: isOnFire ? "exclamationmark.triangle.fill" : "checkmark.shield.fill")
                .font(.title2)
                .foregroundStyle(isOnFire ? Color.negative : Color.positive)
            VStack(alignment: .leading, spacing: 2) {
                Text(isOnFire ? "Something's on fire" : "Stack looks healthy")
                    .font(.headline)
                Text(isOnFire
                     ? "Run probes, copy the report, and use quick actions below."
                     : "Proactive check — no fires detected right now.")
                    .font(.caption)
                    .foregroundStyle(Theme.secondaryText)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background((isOnFire ? Color.negative : Color.positive).opacity(0.12),
                    in: RoundedRectangle(cornerRadius: 12))
    }

    private var healthSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("STACK HEALTH")
                    .hudLabel()
                    .foregroundStyle(Theme.secondaryText)
                Spacer()
                Button(isPinging ? "Pinging…" : "Re-run Probes") {
                    Task { await onPing() }
                }
                .buttonStyle(.bordered)
                .tint(.skylCyan)
                .disabled(isPinging)
            }
            HealthCheckPanel(probes: probes, isRunning: isPinging) {
                Task { await onPing() }
            }
        }
        .consolePanel()
        .padding(14)
    }

    private var actionsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("QUICK ACTIONS")
                .hudLabel()
                .foregroundStyle(Theme.secondaryText)

            HStack(spacing: 10) {
                incidentButton("Copy Incident Report", "doc.on.doc", .primary) { copyReport() }
                if store.cloudflare.isConfigured {
                    incidentButton("Purge Cache", "trash", .destructive) { purgeConfirm = true }
                        .disabled(isPurging)
                }
            }

            if copied {
                Text("Report copied to clipboard")
                    .font(.caption)
                    .foregroundStyle(Color.positive)
            }
            if let statusMessage {
                Text(statusMessage)
                    .font(.caption)
                    .foregroundStyle(Theme.secondaryText)
            }
        }
        .padding(14)
        .consolePanel()
    }

    private var linksSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("OPEN CONSOLES")
                .hudLabel()
                .foregroundStyle(Theme.secondaryText)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 8)], spacing: 8) {
                if let url = ServiceLinks.supabaseProject(store) {
                    linkButton("Supabase", "cylinder.split.1x2.fill", url)
                }
                if let url = ServiceLinks.cloudflare() {
                    linkButton("Cloudflare", "cloud.fill", url)
                }
                if let url = ServiceLinks.resend() {
                    linkButton("Resend", "envelope.fill", url)
                }
                if let url = ServiceLinks.appStore() {
                    linkButton("App Store", "app.badge.fill", url)
                }
            }
        }
        .padding(14)
        .consolePanel()
    }

    private func incidentButton(_ title: String, _ symbol: String, _ style: ActionButton.Style, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: symbol)
                Text(title)
            }
            .font(.system(size: 12, weight: .medium))
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                style == .destructive ? Color.negative.opacity(0.2)
                    : style == .primary ? Color.skylCyan.opacity(0.9) : Color.skylCyan.opacity(0.16),
                in: RoundedRectangle(cornerRadius: 8)
            )
            .foregroundStyle(style == .primary ? Color.black : style == .destructive ? Color.negative : Color.skylCyan)
        }
        .buttonStyle(.plain)
    }

    private func linkButton(_ title: String, _ symbol: String, _ url: URL) -> some View {
        Button { openURL(url) } label: {
            HStack(spacing: 6) {
                Image(systemName: symbol).font(.caption)
                Text(title).font(.caption.weight(.medium))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity)
            .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
    }

    private func copyReport() {
        var lines = [
            "═══ INCIDENT REPORT ═══",
            reportText,
            "",
            "─── Health Probes ───"
        ]
        for probe in probes {
            let mark = probe.ok ? "✓" : "✗"
            lines.append("\(mark) \(probe.name): \(probe.detail) (\(probe.latencyMs)ms)")
        }
        lines.append("═══════════════════════")
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(lines.joined(separator: "\n"), forType: .string)
        withAnimation { copied = true }
        Task {
            try? await Task.sleep(for: .seconds(2.5))
            withAnimation { copied = false }
        }
    }

    private func runPurge() {
        isPurging = true
        statusMessage = "Purging cache…"
        Task {
            do {
                try await onPurge()
                statusMessage = "Cache purged."
            } catch {
                statusMessage = "Purge failed: \((error as? LocalizedError)?.errorDescription ?? error.localizedDescription)"
            }
            isPurging = false
        }
    }
}
