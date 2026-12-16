import SwiftUI

/// Bottom audit terminal — scrollable session log in mainframe style.
struct ActionTerminalView: View {
    @Environment(ActionLog.self) private var log
    @Environment(AppModel.self) private var app

    private let matrixGreen = Color(red: 0.2, green: 0.95, blue: 0.45)

    var body: some View {
        Group {
            if app.terminalOpen {
                openTerminal
            } else {
                TerminalReopenBar()
            }
        }
        .animation(.easeOut(duration: 0.22), value: app.terminalOpen)
        .animation(.easeOut(duration: 0.22), value: app.terminalExpanded)
    }

    private var openTerminal: some View {
        @Bindable var app = app
        return VStack(spacing: 0) {
            terminalChrome
            if app.terminalExpanded {
                terminalBody
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .background(Color.black.opacity(0.92))
        .overlay(alignment: .top) {
            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [matrixGreen.opacity(0.55), matrixGreen.opacity(0.08)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .frame(height: 1)
        }
    }

    private var terminalChrome: some View {
        @Bindable var app = app
        return HStack(spacing: 10) {
            HStack(spacing: 6) {
                Circle().fill(Color.negative).frame(width: 7, height: 7)
                Circle().fill(Color.warning).frame(width: 7, height: 7)
                Circle().fill(Color.positive).frame(width: 7, height: 7)
            }
            Label("ACTION TERMINAL", systemImage: "terminal.fill")
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundStyle(matrixGreen.opacity(0.85))
            Text("audit trail · session")
                .font(.system(size: 9, design: .monospaced))
                .foregroundStyle(matrixGreen.opacity(0.35))

            Spacer()

            Text("\(log.entries.count) events")
                .font(.system(size: 9, weight: .medium, design: .monospaced))
                .foregroundStyle(matrixGreen.opacity(0.45))

            if app.terminalExpanded {
                Button("Clear") { log.clear() }
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .buttonStyle(.borderless)
                    .foregroundStyle(matrixGreen.opacity(0.6))
            }

            Button {
                app.terminalExpanded.toggle()
            } label: {
                Image(systemName: app.terminalExpanded ? "chevron.down" : "chevron.up")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(matrixGreen.opacity(0.7))
            }
            .buttonStyle(.plain)
            .help(app.terminalExpanded ? "Collapse log" : "Expand log")

            Button {
                app.terminalOpen = false
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(matrixGreen.opacity(0.55))
            }
            .buttonStyle(.plain)
            .help("Close terminal")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }

    private var terminalBody: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 3) {
                    if log.entries.isEmpty {
                        Text("> awaiting operator actions…")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(matrixGreen.opacity(0.4))
                            .padding(.vertical, 8)
                    } else {
                        ForEach(log.entries) { entry in
                            terminalLine(entry)
                                .id(entry.id)
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 10)
            }
            .frame(height: 118)
            .onChange(of: log.entries.first?.id) { _, id in
                if let id { proxy.scrollTo(id, anchor: .top) }
            }
        }
    }

    private func terminalLine(_ entry: ActionLogEntry) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text(entry.date.formatted(date: .omitted, time: .standard))
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(matrixGreen.opacity(0.35))
                .frame(width: 68, alignment: .leading)

            Text(entry.level.prefix)
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundStyle(entry.level.color.opacity(0.9))
                .frame(width: 28, alignment: .leading)

            Image(systemName: entry.symbol)
                .font(.system(size: 9))
                .foregroundStyle(entry.level.color.opacity(0.75))
                .frame(width: 14)

            Text(entry.text)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(matrixGreen.opacity(0.88))
                .lineLimit(2)
        }
    }
}

/// Slim tab shown when the terminal is fully closed.
struct TerminalReopenBar: View {
    @Environment(ActionLog.self) private var log
    @Environment(AppModel.self) private var app

    private let matrixGreen = Color(red: 0.2, green: 0.95, blue: 0.45)

    var body: some View {
        Button {
            app.terminalOpen = true
            app.terminalExpanded = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "terminal.fill")
                    .font(.system(size: 11, weight: .semibold))
                Text("ACTION TERMINAL")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                if log.entries.count > 0 {
                    Text("\(log.entries.count)")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(matrixGreen.opacity(0.2), in: Capsule())
                }
                Image(systemName: "chevron.up")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(matrixGreen.opacity(0.5))
            }
            .foregroundStyle(matrixGreen.opacity(0.8))
            .padding(.horizontal, 16)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity)
            .background(Color.black.opacity(0.88))
            .overlay(alignment: .top) {
                Rectangle()
                    .fill(matrixGreen.opacity(0.35))
                    .frame(height: 1)
            }
        }
        .buttonStyle(.plain)
        .help("Open action terminal")
    }
}
