import SwiftUI

/// A single point in a time series chart.
struct SeriesPoint: Identifiable, Hashable {
    let id = UUID()
    var date: Date
    var value: Double
}

/// Direction of a metric's change, drives color + arrow in the UI.
enum Trend {
    case up, down, flat

    init(delta: Double) {
        if delta > 0.0001 { self = .up }
        else if delta < -0.0001 { self = .down }
        else { self = .flat }
    }

    var symbol: String {
        switch self {
        case .up: return "arrow.up.right"
        case .down: return "arrow.down.right"
        case .flat: return "arrow.right"
        }
    }
}

/// A headline metric tile (value + optional delta + optional sparkline).
struct MetricItem: Identifiable {
    let id = UUID()
    var title: String
    var value: String
    var caption: String?
    var trend: Trend?
    var trendText: String?
    var systemImage: String?
    var series: [SeriesPoint]?
}

extension Double {
    /// Week-over-week style delta label. Returns nil when there's no meaningful prior value.
    func deltaText(comparedTo prior: Double) -> (Trend, String)? {
        guard prior > 0 else { return nil }
        let pct = ((self - prior) / prior) * 100
        let trend = Trend(delta: pct)
        let text = String(format: "%+.0f%% vs last wk", pct)
        return (trend, text)
    }

    /// Compact human-readable formatting: 1.2K, 3.4M, etc.
    var compact: String {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        let abs = Swift.abs(self)
        switch abs {
        case 1_000_000_000...:
            return String(format: "%.1fB", self / 1_000_000_000)
        case 1_000_000...:
            return String(format: "%.1fM", self / 1_000_000)
        case 1_000...:
            return String(format: "%.1fK", self / 1_000)
        default:
            f.maximumFractionDigits = (self == rounded()) ? 0 : 1
            return f.string(from: NSNumber(value: self)) ?? "\(self)"
        }
    }
}
