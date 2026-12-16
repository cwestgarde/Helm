import SwiftUI
import Charts

struct MetricTile: View {
    var item: MetricItem
    var tint: Color = .info

    var body: some View {
        GlassCard(padding: 16) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    if let symbol = item.systemImage {
                        Image(systemName: symbol)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(tint)
                    }
                    Text(item.title.uppercased())
                        .font(.system(size: 10, weight: .semibold))
                        .tracking(0.6)
                        .foregroundStyle(Theme.secondaryText)
                    Spacer()
                }

                Text(item.value)
                    .font(.system(size: 30, weight: .semibold, design: .rounded))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)

                HStack(spacing: 8) {
                    if let trend = item.trend, let trendText = item.trendText {
                        Label(trendText, systemImage: trend.symbol)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(color(for: trend))
                    }
                    if let caption = item.caption {
                        Text(caption)
                            .font(.caption)
                            .foregroundStyle(Theme.tertiaryText)
                    }
                    Spacer()
                }

                if let series = item.series, series.count > 1 {
                    Sparkline(points: series, tint: tint)
                        .frame(height: 34)
                }
            }
        }
    }

    private func color(for trend: Trend) -> Color {
        switch trend {
        case .up: return .positive
        case .down: return .negative
        case .flat: return .secondary
        }
    }
}

struct Sparkline: View {
    var points: [SeriesPoint]
    var tint: Color

    var body: some View {
        Chart(points) { point in
            AreaMark(x: .value("Date", point.date), y: .value("Value", point.value))
                .interpolationMethod(.catmullRom)
                .foregroundStyle(LinearGradient(colors: [tint.opacity(0.35), tint.opacity(0.02)],
                                                startPoint: .top, endPoint: .bottom))
            LineMark(x: .value("Date", point.date), y: .value("Value", point.value))
                .interpolationMethod(.catmullRom)
                .foregroundStyle(tint)
                .lineStyle(StrokeStyle(lineWidth: 2))
        }
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .chartLegend(.hidden)
    }
}
