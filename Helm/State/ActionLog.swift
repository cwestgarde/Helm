import SwiftUI
import Observation

enum ActionLogLevel {
    case info, success, warn, action, destructive

    var color: Color {
        switch self {
        case .info: return .skylCyan
        case .success: return .positive
        case .warn: return .warning
        case .action: return .skylCyan
        case .destructive: return .negative
        }
    }

    var prefix: String {
        switch self {
        case .info: return "INF"
        case .success: return " OK"
        case .warn: return "WRN"
        case .action: return "ACT"
        case .destructive: return "!!!"
        }
    }
}

struct ActionLogEntry: Identifiable, Equatable {
    let id = UUID()
    let date: Date
    let symbol: String
    let text: String
    let level: ActionLogLevel
}

/// Session audit trail — feeds the bottom action terminal.
@MainActor
@Observable
final class ActionLog {
    private(set) var entries: [ActionLogEntry] = []
    private let maxEntries = 200

    func log(_ text: String, symbol: String = "terminal", level: ActionLogLevel = .action) {
        let entry = ActionLogEntry(date: Date(), symbol: symbol, text: text, level: level)
        entries.insert(entry, at: 0)
        if entries.count > maxEntries { entries.removeLast(entries.count - maxEntries) }
    }

    func clear() {
        entries.removeAll()
        log("Terminal cleared", symbol: "trash", level: .info)
    }
}
