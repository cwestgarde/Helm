import SwiftUI
import AppKit

struct BoardRoomView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(CredentialStore.self) private var store
    @Environment(AppModel.self) private var app
    @Environment(ActionLog.self) private var log

    @State private var model = BoardRoomModel()
    @State private var copied = false

    private let briefingWidth: CGFloat = 940

    var body: some View {
        ZStack {
            BoardRoomBackdrop()

            VStack(spacing: 0) {
                header
                Divider().overlay(Color.boardGold.opacity(0.45))

                HStack(alignment: .top, spacing: Theme.cardSpacing) {
                    ScrollView {
                        briefingDeck
                            .frame(maxWidth: briefingWidth, alignment: .leading)
                    }
                    .frame(maxWidth: briefingWidth)

                    VStack {
                        Spacer(minLength: 100)
                        BoardRoomVoicePanel(appStore: model.appStore)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    .padding(.trailing, Theme.gutter)
                    .padding(.bottom, Theme.gutter)
                }
                .padding(.leading, Theme.gutter)
                .padding(.top, Theme.gutter)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .overlay(alignment: .topTrailing) {
            BoardRoomFounderTicker()
                .padding(.top, 58)
                .padding(.trailing, 20)
                .allowsHitTesting(false)
        }
        .overlay {
            Rectangle()
                .strokeBorder(
                    LinearGradient(
                        colors: [Color.boardGold.opacity(0.55), Color.boardGold.opacity(0.12), Color.boardGold.opacity(0.35)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        }
        .executiveRoomFrame()
        .task { await model.loadAll(store) }
    }

    // MARK: - Header (unchanged feel)

    private var header: some View {
        HStack(spacing: 16) {
            HStack(spacing: 10) {
                Image(systemName: "chart.line.uptrend.xyaxis")
                    .font(.title2)
                    .foregroundStyle(Color.boardGoldBright)
                VStack(alignment: .leading, spacing: 2) {
                    Text("BOARD ROOM")
                        .font(.system(size: 22, weight: .black, design: .monospaced))
                        .foregroundStyle(Color.boardGoldBright)
                    Text("EXECUTIVE BRIEFING · \(syncedText)")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundStyle(Theme.secondaryText)
                    Text("Stay hungry. Stay foolish.")
                        .font(.system(size: 11, weight: .medium, design: .serif))
                        .italic()
                        .foregroundStyle(Color.boardGold.opacity(0.75))
                }
            }
            Spacer()
            if copied {
                Text("BRIEF COPIED")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundStyle(Color.positive)
            }
            Button { Task { await model.loadAll(store) } } label: {
                Label("Refresh", systemImage: "arrow.clockwise")
            }
            .buttonStyle(.bordered)
            .tint(.boardGold)
            .disabled(model.isLoading)
            Button("Exit") { dismiss() }
                .buttonStyle(.borderedProminent)
                .tint(.boardGold)
                .keyboardShortcut(.cancelAction)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .background {
            Rectangle()
                .fill(.ultraThinMaterial.opacity(0.42))
                .background(Color.black.opacity(0.18))
                .overlay(alignment: .bottom) {
                    Rectangle()
                        .fill(
                            LinearGradient(
                                colors: [Color.boardGold.opacity(0.5), Color.boardGold.opacity(0.08)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(height: 1)
                }
        }
    }

    // MARK: - Briefing deck

    private var briefingDeck: some View {
        VStack(spacing: 0) {
            executivePulseBanner
            boardDivider

            sectionLabel("KEY METRICS")
            kpiStrip
            boardDivider

            HStack(alignment: .top, spacing: 0) {
                VStack(spacing: 0) {
                    sectionLabel("GROWTH")
                    growthPanel
                    boardDivider
                    sectionLabel("ENGAGEMENT")
                    engagementPanel
                }
                .frame(maxWidth: .infinity)

                Rectangle()
                    .fill(Color.boardGold.opacity(0.18))
                    .frame(width: 1)

                VStack(spacing: 0) {
                    sectionLabel("APP STORE")
                    appStorePanel
                    boardDivider
                    sectionLabel("STRATEGIC PRIORITIES")
                    prioritiesPanel
                }
                .frame(maxWidth: .infinity)
            }

            boardDivider
            sectionLabel("ATTENTION ITEMS")
            attentionPanel
            boardDivider
            sectionLabel("STACK READINESS")
            stackReadinessBar
            boardDivider
            footerToolbar
        }
        .boardRoomBinder()
    }

    private var executivePulseBanner: some View {
        HStack(spacing: 20) {
            pulseRing

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Image(systemName: model.executiveMood.symbol)
                        .foregroundStyle(moodColor)
                    Text(model.executiveMood.label)
                        .font(.system(size: 11, weight: .black, design: .monospaced))
                        .foregroundStyle(moodColor)
                    Text("EXECUTIVE PULSE")
                        .font(.system(size: 9, weight: .semibold, design: .monospaced))
                        .tracking(1.6)
                        .foregroundStyle(Theme.tertiaryText)
                }
                Text(model.executiveHeadline)
                    .font(.system(size: 20, weight: .semibold, design: .serif))
                    .foregroundStyle(.primary)
                Text(model.executiveSubline)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.secondaryText)
            }

            Spacer(minLength: 0)
        }
        .padding(20)
    }

    private var pulseRing: some View {
        let score = CGFloat(model.executivePulseScore) / 100
        return ZStack {
            Circle()
                .stroke(Color.boardGold.opacity(0.15), lineWidth: 6)
                .frame(width: 72, height: 72)
            Circle()
                .trim(from: 0, to: score)
                .stroke(
                    AngularGradient(
                        colors: [Color.boardGold.opacity(0.5), Color.boardGoldBright, Color.boardGold],
                        center: .center
                    ),
                    style: StrokeStyle(lineWidth: 6, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .frame(width: 72, height: 72)
            Text("\(model.executivePulseScore)")
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundStyle(Color.boardGoldBright)
        }
    }

    private var moodColor: Color {
        switch model.executiveMood {
        case .bullish: return .positive
        case .steady: return .boardGold
        case .caution: return .warning
        }
    }

    private var kpiStrip: some View {
        HStack(spacing: 0) {
            kpiCell("Total Users", value: "\(model.supabase.totalUsers)\(model.supabase.usersApprox ? "+" : "")",
                    sub: "registered", symbol: "person.crop.circle.fill", series: nil, showDivider: true)
            kpiCell("New This Week", value: "+\(model.supabase.newUsers7d)",
                    sub: Double(model.supabase.newUsers7d).deltaText(comparedTo: Double(model.supabase.newUsersPrior7d))?.1 ?? "signups",
                    symbol: "person.badge.plus", series: model.supabase.signupSeries, showDivider: true)
            kpiCell("Active", value: "\(model.supabase.activeUsers7d)",
                    sub: "7-day actives", symbol: "bolt.fill", series: nil, showDivider: true)
            kpiCell("App Rating", value: model.appStore.averageRating.map { String(format: "%.1f★", $0) } ?? "—",
                    sub: model.appStore.reviewCount.map { "\($0) reviews" } ?? "App Store",
                    symbol: "star.fill", series: nil, showDivider: false)
        }
    }

    private func kpiCell(_ title: String, value: String, sub: String, symbol: String,
                         series: [SeriesPoint]?, showDivider: Bool) -> some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 5) {
                    Image(systemName: symbol)
                        .font(.system(size: 10))
                        .foregroundStyle(Color.boardGold)
                    Text(title.uppercased())
                        .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(Theme.tertiaryText)
                }
                Text(value)
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.boardGoldBright)
                Text(sub)
                    .font(.caption2)
                    .foregroundStyle(Theme.secondaryText)
                    .lineLimit(1)
                if let series, !series.isEmpty {
                    MiniSparkline(points: series, tint: .boardGold)
                        .frame(height: 22)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)

            if showDivider {
                Rectangle()
                    .fill(Color.boardGold.opacity(0.15))
                    .frame(width: 1)
            }
        }
    }

    private var growthPanel: some View {
        deckPanel {
            Text(model.growthSummary)
                .font(.subheadline.weight(.medium))
            if !model.supabase.signupSeries.isEmpty {
                MiniSparkline(points: model.supabase.signupSeries, tint: .boardGold)
                    .frame(height: 52)
            }
            Text("Signup trend · last 7 days")
                .font(.caption2)
                .foregroundStyle(Theme.tertiaryText)
        }
    }

    private var appStorePanel: some View {
        deckPanel {
            if let name = model.appStore.appName {
                Text(name).font(.headline)
            }
            if let version = model.appStore.latestBuildVersion {
                Label("Build \(version)", systemImage: "hammer.fill")
                    .font(.subheadline)
                if let state = model.appStore.latestBuildState {
                    Text(state.capitalized)
                        .font(.caption)
                        .foregroundStyle(model.appStore.buildNeedsAttention ? Color.warning : Theme.secondaryText)
                }
            } else {
                Text("No build data").font(.subheadline).foregroundStyle(Theme.tertiaryText)
            }
            Text("Ratings & reviews → Voice of the Customer")
                .font(.caption2)
                .foregroundStyle(Color.boardGold.opacity(0.65))
        }
    }

    private var engagementPanel: some View {
        deckPanel {
            Text(model.engagementSummary)
                .font(.subheadline.weight(.medium))
                .lineLimit(2)
            HStack(spacing: 0) {
                engStat("Posts", model.supabase.posts7d, showDivider: true)
                engStat("Likes", model.supabase.likes7d, showDivider: true)
                engStat("Comments", model.supabase.comments7d, showDivider: false)
            }
            if !model.supabase.activitySeries.isEmpty {
                MiniSparkline(points: model.supabase.activitySeries, tint: .boardGold)
                    .frame(height: 44)
                Text("Daily posts · 14 days")
                    .font(.caption2)
                    .foregroundStyle(Theme.tertiaryText)
            }
        }
    }

    private func engStat(_ label: String, _ value: Int, showDivider: Bool) -> some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                Text(label.uppercased())
                    .font(.system(size: 8, weight: .bold, design: .monospaced))
                    .foregroundStyle(Theme.tertiaryText)
                Text("\(value)")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(Color.boardGoldBright)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if showDivider {
                Rectangle()
                    .fill(Color.boardGold.opacity(0.12))
                    .frame(width: 1)
                    .padding(.vertical, 2)
            }
        }
    }

    private var prioritiesPanel: some View {
        deckPanel {
            ForEach(Array(model.strategicPriorities.enumerated()), id: \.offset) { index, item in
                HStack(alignment: .top, spacing: 10) {
                    Text("\(index + 1)")
                        .font(.system(size: 11, weight: .black, design: .monospaced))
                        .foregroundStyle(Color.boardGold)
                        .frame(width: 16)
                    Text(item)
                        .font(.subheadline)
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if index < model.strategicPriorities.count - 1 {
                    Divider().overlay(Color.boardGold.opacity(0.12))
                }
            }
        }
    }

    private var attentionPanel: some View {
        VStack(spacing: 0) {
            ForEach(Array(model.attentionItems.enumerated()), id: \.element.id) { index, item in
                HStack(spacing: 12) {
                    Image(systemName: item.symbol)
                        .font(.body)
                        .foregroundStyle(attentionColor(item.severity))
                        .frame(width: 22)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.title)
                            .font(.subheadline.weight(.semibold))
                        Text(item.detail)
                            .font(.caption)
                            .foregroundStyle(Theme.secondaryText)
                    }
                    Spacer()
                    if item.id == "suspended" || item.id == "ghosts" {
                        Button("View") {
                            dismiss()
                            app.selection = .supabase
                        }
                        .font(.caption.weight(.semibold))
                        .buttonStyle(.borderless)
                        .foregroundStyle(Color.boardGold)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 12)

                if index < model.attentionItems.count - 1 {
                    Rectangle()
                        .fill(Color.boardGold.opacity(0.1))
                        .frame(height: 1)
                        .padding(.leading, 52)
                }
            }
        }
    }

    private var stackReadinessBar: some View {
        HStack(spacing: 0) {
            ForEach(Array(model.stackReadiness(resendConfigured: store.resend.isConfigured).enumerated()), id: \.element.id) { index, item in
                HStack(spacing: 0) {
                    HStack(spacing: 10) {
                        Circle()
                            .fill(item.online ? Color.positive : Color.warning.opacity(0.85))
                            .frame(width: 8, height: 8)
                        Image(systemName: item.symbol)
                            .font(.caption)
                            .foregroundStyle(Color.boardGold)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.name.uppercased())
                                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                .foregroundStyle(Theme.tertiaryText)
                            Text(item.detail)
                                .font(.caption)
                                .foregroundStyle(Theme.secondaryText)
                                .lineLimit(1)
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 14)
                    .frame(maxWidth: .infinity, alignment: .leading)

                    if index < 2 {
                        Rectangle()
                            .fill(Color.boardGold.opacity(0.15))
                            .frame(width: 1)
                    }
                }
            }
        }
    }

    private var footerToolbar: some View {
        HStack(spacing: 12) {
            Button { copyBrief() } label: {
                Label("Copy Executive Brief", systemImage: "doc.on.doc")
            }
            .buttonStyle(.borderedProminent)
            .tint(.boardGold)
            if let url = ServiceLinks.appStore() {
                Button { openURL(url) } label: {
                    Label("App Store Connect", systemImage: "safari")
                }
                .buttonStyle(.bordered)
                .tint(.boardGold)
            }
            Spacer()
            Text(Date().formatted(date: .abbreviated, time: .omitted).uppercased())
                .font(.system(size: 9, weight: .medium, design: .monospaced))
                .foregroundStyle(Theme.tertiaryText)
        }
        .padding(16)
    }

    // MARK: - Primitives

    private func deckPanel<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            content()
        }
        .padding(18)
        .frame(maxWidth: .infinity, minHeight: 148, alignment: .topLeading)
    }

    private func sectionLabel(_ title: String) -> some View {
        HStack(spacing: 10) {
            Text(title)
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .tracking(2)
                .foregroundStyle(Color.boardGold.opacity(0.85))
            Rectangle()
                .fill(Color.boardGold.opacity(0.2))
                .frame(height: 1)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .background(Color.black.opacity(0.08))
    }

    private var boardDivider: some View {
        Rectangle()
            .fill(Color.boardGold.opacity(0.18))
            .frame(height: 1)
    }

    private var syncedText: String {
        guard let d = model.lastUpdated else { return model.isLoading ? "SYNCING…" : "NOT SYNCED" }
        return "SYNCED \(d.formatted(date: .omitted, time: .shortened))".uppercased()
    }

    private func attentionColor(_ s: BoardAttentionItem.AttentionSeverity) -> Color {
        switch s {
        case .none: return .positive
        case .info: return .boardGold
        case .warn: return .warning
        }
    }

    private func copyBrief() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(model.executiveBrief(), forType: .string)
        log.log("Executive brief copied", symbol: "doc.on.doc", level: .success)
        withAnimation { copied = true }
        Task {
            try? await Task.sleep(for: .seconds(2))
            withAnimation { copied = false }
        }
    }
}

// MARK: - Styling

private extension View {
    func boardRoomBinder() -> some View {
        background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.black.opacity(0.22))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [Color.boardGold.opacity(0.55), Color.boardGold.opacity(0.15), Color.boardGold.opacity(0.35)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        )
        .shadow(color: Color.boardGold.opacity(0.12), radius: 24, y: 10)
    }
}

private struct MiniSparkline: View {
    var points: [SeriesPoint]
    var tint: Color

    var body: some View {
        GeometryReader { geo in
            let vals = points.map(\.value)
            let maxV = max(vals.max() ?? 1, 1)
            let minV = vals.min() ?? 0
            let range = max(maxV - minV, 1)
            Path { path in
                for (i, pt) in points.enumerated() {
                    let x = geo.size.width * CGFloat(i) / CGFloat(max(points.count - 1, 1))
                    let y = geo.size.height * (1 - CGFloat((pt.value - minV) / range))
                    if i == 0 { path.move(to: CGPoint(x: x, y: y)) }
                    else { path.addLine(to: CGPoint(x: x, y: y)) }
                }
            }
            .stroke(tint, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
        }
    }
}
