import SwiftUI

/// Gauge + sparkline + week-over-week delta — the full telemetry tile.
struct TelemetryGaugeTile: View {
    var title: String
    var value: Double
    var maxValue: Double
    var tint: Color
    var systemImage: String
    var format: (Double) -> String
    var enabled: Bool
    var priorValue: Double?
    var series: [SeriesPoint]?

    private var delta: (Trend, String)? {
        guard let prior = priorValue else { return nil }
        return value.deltaText(comparedTo: prior)
    }

    var body: some View {
        VStack(spacing: 8) {
            GaugeView(title: title, value: value, maxValue: maxValue, tint: tint,
                      systemImage: systemImage, format: format, enabled: enabled)

            if let series, series.count > 1, enabled {
                Sparkline(points: series, tint: tint)
                    .frame(height: 28)
                    .padding(.horizontal, 4)
            }

            if let delta, enabled {
                Label(delta.1, systemImage: delta.0.symbol)
                    .font(.system(size: 9, weight: .semibold, design: .monospaced))
                    .foregroundStyle(deltaColor(delta.0))
            }
        }
    }

    private func deltaColor(_ trend: Trend) -> Color {
        switch trend {
        case .up: return .positive
        case .down: return .negative
        case .flat: return Theme.tertiaryText
        }
    }
}
