import SwiftUI
import AppKit

struct RootView: View {
    @Environment(AppModel.self) private var app
    @Environment(CredentialStore.self) private var store
    @Environment(ActionLog.self) private var log
    @Environment(\.openSettings) private var openSettings

    @State private var paletteQuery = ""

    var body: some View {
        @Bindable var app = app
        VStack(spacing: 0) {
            ZStack {
                NavigationSplitView {
                    SidebarView(selection: $app.selection, onWarRoom: openWarRoom)
                        .navigationSplitViewColumnWidth(min: 230, ideal: 252, max: 290)
                } detail: {
                    detail
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(.clear)
                }

                if app.showCommandPalette {
                    CommandPaletteView(
                        query: $paletteQuery,
                        commands: paletteCommands(),
                        onRun: { cmd in
                            cmd.action()
                            app.showCommandPalette = false
                        },
                        onDismiss: { app.showCommandPalette = false }
                    )
                    .zIndex(900)
                    .transition(.opacity)
                }

                if !app.bootSequenceComplete {
                    MainframeBootView {
                        withAnimation(.easeOut(duration: 0.3)) {
                            app.finishBootSequence()
                            log.log("Mainframe boot complete — systems online", symbol: "power", level: .success)
                        }
                    }
                    .transition(.opacity)
                    .zIndex(1000)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            ActionTerminalView()
        }
        .animation(.easeOut(duration: 0.2), value: app.showCommandPalette)
        .sheet(isPresented: $app.showWarRoom) {
            WarRoomView()
        }
        .sheet(isPresented: $app.showBoardRoom) {
            BoardRoomView()
        }
        .background {
            Group {
                Button("") { app.showCommandPalette.toggle() }
                    .keyboardShortcut("k", modifiers: .command)
                Button("") { app.toggleTerminal() }
                    .keyboardShortcut("j", modifiers: .command)
                Button("") { openBoardRoom() }
                    .keyboardShortcut("b", modifiers: .command)
            }
            .hidden()
        }
    }

    @ViewBuilder
    private var detail: some View {
        switch app.selection {
        case .overview:   OverviewView()
        case .analytics:  AnalyticsView()
        case .appStore:   AppStoreView()
        case .supabase:   SupabaseView()
        case .cloudflare: CloudflareView()
        case .eas:        EASView()
        case .resend:     ResendView()
        case .settings:   SettingsView()
        }
    }

    private func openWarRoom() {
        app.showWarRoom = true
        log.log("WAR ROOM engaged — fullscreen overview", symbol: "flame.fill", level: .warn)
    }

    private func openBoardRoom() {
        app.showBoardRoom = true
        log.log("BOARD ROOM opened — executive briefing", symbol: "chart.line.uptrend.xyaxis", level: .info)
    }

    private func paletteCommands() -> [CommandItem] {
        let q = paletteQuery.trimmingCharacters(in: .whitespaces)

        var items: [CommandItem] = [
            CommandItem(id: "palette", title: "Command Palette", subtitle: "You're already here", symbol: "command", shortcut: "⌘K") {},
            CommandItem(id: "terminal", title: app.terminalOpen ? "Close Action Terminal" : "Open Action Terminal",
                          subtitle: "Toggle audit log at bottom", symbol: "terminal.fill", shortcut: "⌘J") {
                app.toggleTerminal()
            },
            CommandItem(id: "warroom", title: "War Room", subtitle: "Fullscreen ops & stack health", symbol: "flame.fill", shortcut: nil) {
                openWarRoom()
            },
            CommandItem(id: "boardroom", title: "Board Room", subtitle: "Executive briefing — users, growth, App Store", symbol: "chart.line.uptrend.xyaxis", shortcut: "⌘B") {
                openBoardRoom()
            },
            CommandItem(id: "incident", title: "Incident Mode", subtitle: "Firefighting panel + health probes", symbol: "exclamationmark.triangle.fill", shortcut: nil) {
                app.selection = .overview
                app.triggerIncidentMode = true
                log.log("Incident Mode opened via palette", symbol: "flame.fill", level: .warn)
            },
            CommandItem(id: "refresh", title: "Refresh All", subtitle: "Reload every service metric", symbol: "arrow.clockwise", shortcut: nil) {
                app.requestOverviewRefresh()
                log.log("Refresh All triggered", symbol: "arrow.clockwise", level: .action)
            },
            CommandItem(id: "copy", title: "Copy Stack Report", subtitle: "Go to Overview and copy report", symbol: "doc.on.doc", shortcut: nil) {
                app.selection = .overview
                app.triggerCopyReport = true
            },
            CommandItem(id: "overview", title: "Go to Overview", subtitle: "Command centre dashboard", symbol: "square.grid.2x2.fill", shortcut: nil) {
                app.selection = .overview
                log.log("Navigated to Overview", symbol: "square.grid.2x2.fill", level: .info)
            },
            CommandItem(id: "analytics", title: "Go to Analytics", subtitle: "Traffic, engagement, sign-ups, reviews", symbol: "chart.xyaxis.line", shortcut: nil) {
                app.selection = .analytics
                log.log("Navigated to Analytics", symbol: "chart.xyaxis.line", level: .info)
            },
            CommandItem(id: "supabase", title: "Go to Supabase", subtitle: "User lookup and segments", symbol: "cylinder.split.1x2.fill", shortcut: nil) {
                app.selection = .supabase
                log.log("Navigated to Supabase", symbol: "cylinder.split.1x2.fill", level: .info)
            },
            CommandItem(id: "cloudflare", title: "Go to Cloudflare", subtitle: "Traffic and cache", symbol: "cloud.fill", shortcut: nil) {
                app.selection = .cloudflare
            },
            CommandItem(id: "settings", title: "Open Settings", subtitle: "API keys and configuration", symbol: "gearshape", shortcut: "⌘,") {
                openSettings()
                log.log("Settings opened", symbol: "gearshape", level: .info)
            },
        ]

        if q.lowercased().hasPrefix("find ") {
            let target = String(q.dropFirst(5)).trimmingCharacters(in: .whitespaces)
            if !target.isEmpty {
                items.insert(CommandItem(id: "find", title: "Find User: \(target)", subtitle: "Open Supabase lookup", symbol: "person.crop.circle.badge.magnifyingglass", shortcut: nil) {
                    app.openUserLookup(target)
                    log.log("Lookup initiated: \(target)", symbol: "magnifyingglass", level: .action)
                }, at: 0)
            }
        } else if !q.isEmpty && (q.contains("@") || (!q.contains(" ") && q.count >= 3)) {
            items.insert(CommandItem(id: "findraw", title: "Find User: \(q)", subtitle: "Open Supabase lookup", symbol: "person.crop.circle.badge.magnifyingglass", shortcut: nil) {
                app.openUserLookup(q)
                log.log("Lookup initiated: \(q)", symbol: "magnifyingglass", level: .action)
            }, at: 0)
        }

        return items
    }
}
