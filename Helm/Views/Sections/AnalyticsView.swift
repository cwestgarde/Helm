import SwiftUI

struct AnalyticsView: View {
    @Environment(CredentialStore.self) private var store
    @Environment(ActionLog.self) private var log

    @State private var model = AnalyticsModel()

    private var signature: String {
        "\(model.period.rawValue)-\(store.isKeychainLoaded)"
    }

    var body: some View {
        SectionScaffold(
            kind: .analytics,
            subtitle: FlavourText.sectionSubtitle(for: .analytics),
            status: statusPill,
            isLoading: model.isLoading,
            onRefresh: reload
        ) {
            VStack(alignment: .leading, spacing: Theme.cardSpacing) {
                controls
                summaryStrip
                chartsGrid
            }
        }
        .task(id: signature) { await model.load(store) }
        .onChange(of: model.period) { _, _ in model.rebucket() }
    }

    private var statusPill: (text: String, kind: StatusPill.Kind)? {
        if model.isLoading { return ("Loading…", .neutral) }
        if let err = model.loadError { return (err, .bad) }
        guard let d = model.lastUpdated else { return ("Not synced", .neutral) }
        return ("Updated \(d.formatted(date: .omitted, time: .shortened))", .good)
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("TIME RANGE")
                    .hudLabel()
                    .foregroundStyle(Theme.tertiaryText)
                Spacer()
                Picker("Period", selection: $model.period) {
                    ForEach(AnalyticsPeriod.allCases) { p in
                        Text(p.label).tag(p)
                    }
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 320)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(AnalyticsCategory.allCases) { cat in
                        categoryChip(cat)
                    }
                }
            }
        }
        .padding(16)
        .consolePanel(tint: .skylCyan, glow: false)
    }

    private func categoryChip(_ cat: AnalyticsCategory) -> some View {
        let selected = model.category == cat
        return Button {
            withAnimation(.easeOut(duration: 0.15)) { model.category = cat }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: cat.symbol)
                    .font(.system(size: 10, weight: .semibold))
                Text(cat.label)
                    .font(.system(size: 11, weight: .semibold))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(
                selected ? Color.skylCyan.opacity(0.22) : Color.white.opacity(0.05),
                in: Capsule()
            )
            .foregroundStyle(selected ? Color.skylCyan : Theme.secondaryText)
            .overlay(
                Capsule()
                    .strokeBorder(selected ? Color.skylCyan.opacity(0.5) : Color.clear, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private var summaryStrip: some View {
        let visible = model.visibleMetrics.filter(\.configured)
        let totalVisitors = visible.first { $0.id == "visitors" }?.total ?? 0
        let totalSignups = visible.first { $0.id == "signups" }?.total ?? 0
        let dau = visible.first { $0.id == "dau" }?.average ?? 0
        let conversion = visible.first { $0.id == "signup-rate" }?.average ?? 0
        let engagement = visible.first { $0.id == "engagement" }?.total ?? 0

        return HStack(spacing: 0) {
            summaryCell("Visitors", totalVisitors.compact, "person.2.fill", ServiceKind.cloudflare.tint, showDivider: true)
            summaryCell("Sign-ups", totalSignups.compact, "person.badge.plus", ServiceKind.supabase.tint, showDivider: true)
            summaryCell("Avg DAU", dau.compact, "person.crop.circle.badge.checkmark", .positive, showDivider: true)
            summaryCell("Conversion", String(format: "%.1f%%", conversion), "percent", .positive, showDivider: true)
            summaryCell("Engagement", engagement.compact, "waveform.path.ecg", ServiceKind.supabase.tint, showDivider: false)
        }
        .consolePanel(tint: .skylCyan, glow: false)
    }

    private func summaryCell(_ label: String, _ value: String, _ symbol: String, _ tint: Color, showDivider: Bool) -> some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 4) {
                    Image(systemName: symbol).font(.caption2).foregroundStyle(tint)
                    Text(label.uppercased())
                        .font(.system(size: 8, weight: .bold, design: .monospaced))
                        .foregroundStyle(Theme.tertiaryText)
                }
                Text(value)
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)
                Text("\(model.period.label) window")
                    .font(.caption2)
                    .foregroundStyle(Theme.tertiaryText)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)

            if showDivider {
                Rectangle().fill(Color.skylCyan.opacity(0.15)).frame(width: 1)
            }
        }
    }

    private var chartsGrid: some View {
        LazyVGrid(
            columns: [GridItem(.flexible(), spacing: Theme.cardSpacing), GridItem(.flexible(), spacing: Theme.cardSpacing)],
            spacing: Theme.cardSpacing
        ) {
            ForEach(model.visibleMetrics) { metric in
                AnalyticsChartCard(metric: metric, period: model.period)
            }
        }
    }

    private func reload() {
        Task {
            await model.load(store)
            log.log("Analytics refreshed (\(model.period.label))", symbol: "chart.xyaxis.line", level: .success)
        }
    }
}
