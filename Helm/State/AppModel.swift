import SwiftUI
import Observation

/// Lightweight UI-level state: current selection and last refresh time.
@MainActor
@Observable
final class AppModel {
    var selection: ServiceKind = .overview
    var lastRefresh: Date?
    var bootSequenceComplete = false

    var showCommandPalette = false
    var showWarRoom = false
    var showBoardRoom = false
    var showIncidentMode = false
    var terminalOpen = false
    var terminalExpanded = true

    func toggleTerminal() { terminalOpen.toggle() }
    var pendingUserLookup: String?
    var overviewRefreshNonce = 0
    var triggerIncidentMode = false
    var triggerCopyReport = false

    func markRefreshed() { lastRefresh = Date() }
    func finishBootSequence() { bootSequenceComplete = true }

    func requestOverviewRefresh() { overviewRefreshNonce += 1 }

    func openUserLookup(_ query: String) {
        selection = .supabase
        pendingUserLookup = query
    }
}
