import SwiftUI
import AppKit

enum GoTimeSettings {
    static let recipientKey = "goTimeRecipient"
}

/// War Room — live telemetry, mission-control health, and the GO TIME button.
struct WarRoomView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(CredentialStore.self) private var store
    @Environment(ActionLog.self) private var log

    @State private var model = OverviewModel()
    @State private var copied = false
    @State private var pulse = false
    @State private var goTimeSending = false
    @State private var goTimeSent = false
    @State private var goTimeError: String?
    @State private var goTimePulse = false

    @AppStorage(GoTimeSettings.recipientKey) private var goTimeRecipientSetting = ""
    private let goTimeMessage = "ITS GO TIME"
    private let opsDeckWidth: CGFloat = 920

    private var signature: String {
        let configured = ServiceKind.services.map { store.isConfigured($0) ? "1" : "0" }.joined()
        return configured
    }

    var body: some View {
        ZStack {
            WarRoomBackdrop()

            VStack(spacing: 0) {
                warHeader
                Divider().overlay(Color.negative.opacity(0.45))

                HStack(alignment: .top, spacing: 0) {
                    ScrollView {
                        opsDeck
                            .frame(maxWidth: opsDeckWidth, alignment: .leading)
                    }
                    .frame(maxWidth: opsDeckWidth)

                    Spacer(minLength: 0)
                }
                .padding(.leading, Theme.gutter)
                .padding(.top, Theme.gutter)
                .padding(.bottom, Theme.gutter)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .overlay(alignment: .topTrailing) {
            WarRoomQuoteTicker()
                .padding(.top, 58)
                .padding(.trailing, 20)
                .allowsHitTesting(false)
        }
        .overlay {
            Rectangle()
                .strokeBorder(
                    LinearGradient(
                        colors: [Color.negative.opacity(0.55), Color.negative.opacity(0.12), Color.negative.opacity(0.4)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        }
        .executiveRoomFrame()
        .task(id: signature) { await model.loadAll(store) }
        .onAppear {
            withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) { pulse = true }
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { goTimePulse = true }
        }
    }

    private var warHeader: some View {
        HStack(spacing: 16) {
            HStack(spacing: 10) {
                Image(systemName: "flame.fill")
                    .font(.title2)
                    .foregroundStyle(Color.negative)
                    .symbolEffect(.pulse, options: .repeating, value: pulse)
                VStack(alignment: .leading, spacing: 2) {
                    Text("WAR ROOM")
                        .font(.system(size: 22, weight: .black, design: .monospaced))
                        .foregroundStyle(Color.negative)
                    Text("LIVE TELEMETRY · \(model.onlineCount)/\(ServiceKind.services.count) ONLINE")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundStyle(Theme.secondaryText)
                    Text("Good.")
                        .font(.system(size: 11, weight: .black, design: .monospaced))
                        .foregroundStyle(Color.negative.opacity(0.8))
                }
            }

            Spacer()

            if copied {
                Text("REPORT COPIED")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundStyle(Color.positive)
            }

            Button { Task { await model.loadAll(store) } } label: {
                Label("Refresh", systemImage: "arrow.clockwise")
            }
            .buttonStyle(.bordered)
            .tint(.negative)
            .disabled(model.isLoading)

            Button { copyReport() } label: {
                Label("Copy Report", systemImage: "doc.on.doc")
            }
            .buttonStyle(.bordered)
            .tint(.negative)

            Button("Exit War Room") { dismiss() }
                .buttonStyle(.borderedProminent)
                .tint(.negative)
                .keyboardShortcut(.cancelAction)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .background {
            Rectangle()
                .fill(.ultraThinMaterial.opacity(0.38))
                .background(Color.black.opacity(0.28))
                .overlay(alignment: .bottom) {
                    Rectangle()
                        .fill(
                            LinearGradient(
                                colors: [Color.negative.opacity(0.55), Color.negative.opacity(0.08)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(height: 1)
                }
        }
    }

    private var opsDeck: some View {
        VStack(alignment: .leading, spacing: Theme.cardSpacing) {
            telemetryPanel
            WarRoomHealthStrip(
                probes: model.healthProbes,
                isRunning: model.isPinging
            ) {
                Task { await model.pingHealth(store) }
            }
            goTimeButton
        }
        .warRoomBinder()
    }

    private var telemetryPanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            warSectionLabel("LIVE TELEMETRY", symbol: "gauge.with.dots.needle.67percent")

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
                                   maxValue: niceMax(Double(max(model.metrics.newUsers7d, 1))),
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
        .warRoomPanel()
    }

    private var goTimeButton: some View {
        Button {
            Task { await sendGoTime() }
        } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color.negative,
                                Color(red: 0.72, green: 0.08, blue: 0.08),
                                Color.negative.opacity(0.85)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .shadow(color: Color.negative.opacity(goTimePulse ? 0.65 : 0.35), radius: goTimePulse ? 28 : 14)
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.22), lineWidth: 1.5)
                    )

                VStack(spacing: 10) {
                    Image(systemName: goTimeSent ? "checkmark.circle.fill" : "paperplane.fill")
                        .font(.system(size: 36, weight: .bold))
                    Text(goTimeLabel)
                        .font(.system(size: 44, weight: .black, design: .monospaced))
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                    Text(goTimeSubtext)
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(Color.white.opacity(0.82))
                }
                .foregroundStyle(.white)
                .padding(.vertical, 36)
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: 180)
        }
        .buttonStyle(.plain)
        .disabled(!goTimeReady || goTimeSending)
        .opacity(goTimeReady ? 1 : 0.45)
        .help(goTimeReady ? "Send GO TIME email via Resend" : "Configure Resend and a GO TIME recipient in Settings")
        .padding(18)
    }

    private func warSectionLabel(_ title: String, symbol: String) -> some View {
        Label(title, systemImage: symbol)
            .hudLabel()
            .foregroundStyle(Theme.secondaryText)
    }

    private var goTimeLabel: String {
        if goTimeSending { return "SENDING…" }
        if goTimeSent { return "SENT" }
        return goTimeMessage
    }

    private var goTimeRecipient: String {
        goTimeRecipientSetting.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var goTimeReady: Bool {
        store.resend.isConfigured && !goTimeRecipient.isEmpty
    }

    private var goTimeSubtext: String {
        if let goTimeError { return goTimeError.uppercased() }
        if goTimeSent { return "DELIVERED TO \(goTimeRecipient)" }
        if !store.resend.isConfigured { return "RESEND NOT CONFIGURED" }
        if goTimeRecipient.isEmpty { return "SET A RECIPIENT IN SETTINGS" }
        return "TAP TO EMAIL \(goTimeRecipient)"
    }

    private func niceMax(_ value: Double) -> Double { value <= 0 ? 1 : value * 1.3 }

    private func copyReport() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(model.reportText(), forType: .string)
        log.log("War Room report copied", symbol: "doc.on.doc", level: .success)
        withAnimation { copied = true }
        Task {
            try? await Task.sleep(for: .seconds(2))
            withAnimation { copied = false }
        }
    }

    private func sendGoTime() async {
        guard goTimeReady else { return }
        goTimeSending = true
        goTimeSent = false
        goTimeError = nil

        do {
            let service = ResendService(credentials: store.resend)
            guard let from = await service.defaultFromAddress() else {
                goTimeError = "No verified sending domain"
                goTimeSending = false
                return
            }
            let result = try await service.sendEmail(
                from: from,
                to: goTimeRecipient,
                subject: goTimeMessage,
                body: goTimeMessage
            )
            log.log("ITS GO TIME email sent to \(goTimeRecipient) · \(result.id)", symbol: "flame.fill", level: .destructive)
            goTimeSent = true
            Task {
                try? await Task.sleep(for: .seconds(4))
                withAnimation { goTimeSent = false }
            }
        } catch {
            goTimeError = error.localizedDescription
            log.log("GO TIME email failed: \(error.localizedDescription)", symbol: "exclamationmark.triangle.fill", level: .warn)
        }

        goTimeSending = false
    }
}

private extension View {
    func warRoomBinder() -> some View {
        background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.black.opacity(0.32))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [Color.negative.opacity(0.5), Color.negative.opacity(0.12), Color.negative.opacity(0.35)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        )
        .shadow(color: Color.negative.opacity(0.14), radius: 24, y: 10)
    }

    func warRoomPanel() -> some View {
        background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.black.opacity(0.22))
        )
        .consolePanel(tint: .negative, glow: true)
    }
}
