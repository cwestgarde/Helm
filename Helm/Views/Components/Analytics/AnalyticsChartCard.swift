import SwiftUI
import Charts

struct AnalyticsChartCard: View {
    var metric: AnalyticsMetric
    var period: AnalyticsPeriod

    private var yMax: Double {
        if metric.unit == "stars" { return 5 }
        if metric.unit == "percent" { return min(SeriesAggregation.niceUpperBound(metric.series.map(\.value).max() ?? 0), 100) }
        return SeriesAggregation.niceUpperBound(metric.series.map(\.value).max() ?? 0)
    }

    private var yStep: Double {
        if metric.unit == "stars" { return 1 }
        return SeriesAggregation.yStride(for: metric.series.map(\.value).max() ?? 0)
    }

    private var yTicks: [Double] {
        guard yStep > 0 else { return [0, 1] }
        var ticks: [Double] = []
        var v = 0.0
        while v <= yMax + 0.0001 {
            ticks.append(v)
            v += yStep
        }
        return ticks
    }

    private var xDomain: ClosedRange<Date> {
        guard let first = metric.series.first?.date,
              let last = metric.series.last?.date else {
            let now = Date()
            return now...now
        }
        let cal = Calendar.current
        let pad: DateComponents = switch period {
        case .daily:   DateComponents(hour: 12)
        case .weekly:  DateComponents(day: 3)
        case .monthly: DateComponents(day: 14)
        }
        let start = cal.date(byAdding: pad.negated, to: first) ?? first
        let end = cal.date(byAdding: pad, to: last) ?? last
        return start...end
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            if metric.configured && metric.series.count > 1 {
                chart
                    .frame(height: 200)
            } else if !metric.configured {
                emptyState("Connect \(metric.source) in Settings")
            } else {
                emptyState("Not enough data yet")
            }
            Text(metric.insight)
                .font(.caption)
                .foregroundStyle(Theme.tertiaryText)
                .lineLimit(2)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .consolePanel(tint: metric.tint, glow: false)
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: metric.symbol)
                        .font(.caption)
                        .foregroundStyle(metric.tint)
                    Text(metric.title.uppercased())
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .tracking(1.2)
                        .foregroundStyle(Theme.tertiaryText)
                    Text(metric.source.uppercased())
                        .font(.system(size: 8, weight: .semibold, design: .monospaced))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(metric.tint.opacity(0.15), in: Capsule())
                        .foregroundStyle(metric.tint)
                }
                Text(metric.formattedTotal)
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)
                Text("\(period.label) total · \(metric.formattedAverage)")
                    .font(.caption)
                    .foregroundStyle(Theme.secondaryText)
            }
            Spacer()
            trendBadge
        }
    }

    @ViewBuilder
    private var trendBadge: some View {
        if metric.series.count >= 2 {
            let first = metric.series.prefix(metric.series.count / 2).map(\.value).reduce(0, +)
            let second = metric.series.suffix(metric.series.count / 2).map(\.value).reduce(0, +)
            let delta = second - first
            let trend = Trend(delta: delta)
            Label(trendLabel(delta), systemImage: trend.symbol)
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundStyle(trendColor(trend))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(trendColor(trend).opacity(0.12), in: Capsule())
        }
    }

    private var chart: some View {
        Chart(metric.series) { point in
            AreaMark(
                x: .value("Date", point.date),
                y: .value("Value", point.value)
            )
            .interpolationMethod(.monotone)
            .foregroundStyle(
                LinearGradient(
                    colors: [metric.tint.opacity(0.35), metric.tint.opacity(0.02)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )

            LineMark(
                x: .value("Date", point.date),
                y: .value("Value", point.value)
            )
            .interpolationMethod(.monotone)
            .foregroundStyle(metric.tint)
            .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))

            PointMark(
                x: .value("Date", point.date),
                y: .value("Value", point.value)
            )
            .foregroundStyle(metric.tint)
            .symbolSize(period == .daily ? 14 : 22)
        }
        .id("\(metric.id)-\(period.rawValue)")
        .chartXScale(domain: xDomain)
        .chartYScale(domain: 0...yMax)
        .chartXAxis {
            AxisMarks(values: metric.series.map(\.date)) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [4, 4]))
                    .foregroundStyle(Color.white.opacity(0.1))
                AxisValueLabel(format: axisDateFormat, centered: true)
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(Theme.tertiaryText)
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: yTicks) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                    .foregroundStyle(Color.white.opacity(0.12))
                AxisValueLabel {
                    if let v = value.as(Double.self) {
                        Text(yLabel(v))
                            .font(.system(size: 9, design: .monospaced))
                            .foregroundStyle(Theme.tertiaryText)
                    }
                }
            }
        }
        .chartPlotStyle { plot in
            plot
                .background(Color.white.opacity(0.02))
                .border(Color.white.opacity(0.06), width: 0.5)
        }
    }

    private var axisDateFormat: Date.FormatStyle {
        switch period {
        case .daily:   return .dateTime.month(.abbreviated).day()
        case .weekly:  return .dateTime.month(.abbreviated).day()
        case .monthly: return .dateTime.month(.abbreviated).year(.twoDigits)
        }
    }

    private func yLabel(_ value: Double) -> String {
        switch metric.unit {
        case "bytes":
            return ByteCountFormatter.string(fromByteCount: Int64(value), countStyle: .file)
        case "stars":
            return String(format: "%.0f★", value)
        case "percent":
            return String(format: "%.0f%%", value)
        case "ratio":
            return String(format: "%.1f×", value)
        default:
            return value.compact
        }
    }

    private func trendLabel(_ delta: Double) -> String {
        if abs(delta) < 0.5 { return "FLAT" }
        return delta > 0 ? "UP" : "DOWN"
    }

    private func trendColor(_ trend: Trend) -> Color {
        switch trend {
        case .up: return .positive
        case .down: return .negative
        case .flat: return Theme.tertiaryText
        }
    }

    private func emptyState(_ message: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: "chart.line.dotted.uptrend.xyaxis")
                .font(.title2)
                .foregroundStyle(Theme.tertiaryText)
            Text(message)
                .font(.caption)
                .foregroundStyle(Theme.secondaryText)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 120)
    }
}

private extension DateComponents {
    var negated: DateComponents {
        DateComponents(
            era: era.map { -$0 },
            year: year.map { -$0 },
            month: month.map { -$0 },
            day: day.map { -$0 },
            hour: hour.map { -$0 },
            minute: minute.map { -$0 },
            second: second.map { -$0 },
            nanosecond: nanosecond.map { -$0 }
        )
    }
}
