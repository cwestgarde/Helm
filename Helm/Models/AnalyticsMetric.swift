import SwiftUI

struct AnalyticsMetric: Identifiable {
    let id: String
    var title: String
    var category: AnalyticsCategory
    var symbol: String
    var tint: Color
    var series: [SeriesPoint]
    var total: Double
    var average: Double
    var unit: String
    var insight: String
    var source: String
    var configured: Bool

    var formattedTotal: String {
        switch unit {
        case "bytes": return ByteCountFormatter.string(fromByteCount: Int64(total), countStyle: .file)
        case "stars": return String(format: "%.2f★", average)
        case "ratio": return String(format: "%.1f×", average)
        case "percent": return String(format: "%.1f%%", average)
        case "count": return total.compact
        default: return total.compact
        }
    }

    var formattedAverage: String {
        switch unit {
        case "bytes": return "\(ByteCountFormatter.string(fromByteCount: Int64(average), countStyle: .file))/period"
        case "stars": return String(format: "%.1f avg rating", average)
        case "ratio": return String(format: "%.1f× avg/period", average)
        case "percent": return String(format: "%.1f%% avg/period", average)
        default: return "\(average.compact) avg/period"
        }
    }
}
