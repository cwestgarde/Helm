import Foundation

enum AnalyticsPeriod: String, CaseIterable, Identifiable {
    case daily, weekly, monthly

    var id: String { rawValue }

    var label: String {
        switch self {
        case .daily:   return "Daily"
        case .weekly:  return "Weekly"
        case .monthly: return "Monthly"
        }
    }

    /// Always fetch enough raw daily points for the longest view.
    static let maxFetchDays = 180

    /// How many buckets to show in the chart.
    var displayBuckets: Int {
        switch self {
        case .daily:   return 14
        case .weekly:  return 12
        case .monthly: return 6
        }
    }
}

enum AnalyticsCategory: String, CaseIterable, Identifiable {
    case all, visitors, resources, userActivity, signups, reviews

    var id: String { rawValue }

    var label: String {
        switch self {
        case .all:          return "All"
        case .visitors:     return "Visitors"
        case .resources:    return "Resources"
        case .userActivity: return "User Activity"
        case .signups:      return "Sign-ups"
        case .reviews:      return "Reviews"
        }
    }

    var symbol: String {
        switch self {
        case .all:          return "square.grid.2x2"
        case .visitors:     return "person.2.fill"
        case .resources:    return "server.rack"
        case .userActivity: return "waveform.path.ecg"
        case .signups:      return "person.badge.plus"
        case .reviews:      return "star.fill"
        }
    }
}

enum SeriesAggregation {
    static func bucket(_ points: [SeriesPoint], period: AnalyticsPeriod) -> [SeriesPoint] {
        switch period {
        case .daily:   return normalizeDaily(points, count: period.displayBuckets)
        case .weekly:  return normalizeWeekly(points, count: period.displayBuckets, reducer: .sum)
        case .monthly: return normalizeMonthly(points, count: period.displayBuckets, reducer: .sum)
        }
    }

    static func averageBucket(_ points: [SeriesPoint], period: AnalyticsPeriod) -> [SeriesPoint] {
        switch period {
        case .daily:   return normalizeDaily(points, count: period.displayBuckets)
        case .weekly:  return normalizeWeekly(points, count: period.displayBuckets, reducer: .average)
        case .monthly: return normalizeMonthly(points, count: period.displayBuckets, reducer: .average)
        }
    }

    static func ratioSeries(numerator: [SeriesPoint],
                            denominator: [SeriesPoint],
                            period: AnalyticsPeriod) -> [SeriesPoint] {
        let num = bucket(numerator, period: period)
        let denMap = Dictionary(uniqueKeysWithValues: bucket(denominator, period: period).map { ($0.date, $0.value) })
        return num.map { pt in
            let d = denMap[pt.date] ?? 0
            let ratio = d > 0 ? pt.value / d : 0
            return SeriesPoint(date: pt.date, value: ratio)
        }
    }

    static func total(_ points: [SeriesPoint]) -> Double {
        points.reduce(0) { $0 + $1.value }
    }

    static func average(_ points: [SeriesPoint]) -> Double {
        guard !points.isEmpty else { return 0 }
        return total(points) / Double(points.count)
    }

    static func niceUpperBound(_ value: Double) -> Double {
        guard value > 0 else { return 1 }
        let exp = floor(log10(value))
        let magnitude = pow(10, exp)
        let normalized = value / magnitude
        let nice: Double
        if normalized <= 1 { nice = 1 }
        else if normalized <= 2 { nice = 2 }
        else if normalized <= 5 { nice = 5 }
        else { nice = 10 }
        return nice * magnitude
    }

    static func yStride(for maxValue: Double, divisions: Int = 4) -> Double {
        let upper = niceUpperBound(maxValue)
        return max(upper / Double(divisions), 0.001)
    }

    // MARK: - Normalization

    private enum Reducer { case sum, average }

    private static func normalizeDaily(_ points: [SeriesPoint], count: Int) -> [SeriesPoint] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        guard let start = cal.date(byAdding: .day, value: -(count - 1), to: today) else { return [] }

        var map: [Date: Double] = [:]
        for pt in points {
            let day = cal.startOfDay(for: pt.date)
            map[day, default: 0] += pt.value
        }

        return (0..<count).compactMap { offset in
            guard let day = cal.date(byAdding: .day, value: offset, to: start) else { return nil }
            return SeriesPoint(date: day, value: map[day] ?? 0)
        }
    }

    private static func normalizeWeekly(_ points: [SeriesPoint], count: Int, reducer: Reducer) -> [SeriesPoint] {
        let cal = Calendar.current
        let anchor = cal.dateInterval(of: .weekOfYear, for: Date())?.start ?? cal.startOfDay(for: Date())
        guard let start = cal.date(byAdding: .weekOfYear, value: -(count - 1), to: anchor) else { return [] }

        var buckets: [Date: (sum: Double, count: Int)] = [:]
        for pt in points {
            let key = cal.dateInterval(of: .weekOfYear, for: pt.date)?.start ?? cal.startOfDay(for: pt.date)
            var b = buckets[key] ?? (0, 0)
            b.sum += pt.value
            b.count += 1
            buckets[key] = b
        }

        return (0..<count).compactMap { offset in
            guard let week = cal.date(byAdding: .weekOfYear, value: offset, to: start) else { return nil }
            let key = cal.dateInterval(of: .weekOfYear, for: week)?.start ?? week
            let b = buckets[key] ?? (0, 0)
            let value: Double
            switch reducer {
            case .sum: value = b.sum
            case .average: value = b.count > 0 ? b.sum / Double(b.count) : 0
            }
            return SeriesPoint(date: key, value: value)
        }
    }

    private static func normalizeMonthly(_ points: [SeriesPoint], count: Int, reducer: Reducer) -> [SeriesPoint] {
        let cal = Calendar.current
        let anchor = cal.dateInterval(of: .month, for: Date())?.start ?? cal.startOfDay(for: Date())
        guard let start = cal.date(byAdding: .month, value: -(count - 1), to: anchor) else { return [] }

        var buckets: [Date: (sum: Double, count: Int)] = [:]
        for pt in points {
            let key = cal.dateInterval(of: .month, for: pt.date)?.start ?? cal.startOfDay(for: pt.date)
            var b = buckets[key] ?? (0, 0)
            b.sum += pt.value
            b.count += 1
            buckets[key] = b
        }

        return (0..<count).compactMap { offset in
            guard let month = cal.date(byAdding: .month, value: offset, to: start) else { return nil }
            let key = cal.dateInterval(of: .month, for: month)?.start ?? month
            let b = buckets[key] ?? (0, 0)
            let value: Double
            switch reducer {
            case .sum: value = b.sum
            case .average: value = b.count > 0 ? b.sum / Double(b.count) : 0
            }
            return SeriesPoint(date: key, value: value)
        }
    }
}
