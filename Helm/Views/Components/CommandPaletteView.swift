import SwiftUI

struct CommandItem: Identifiable {
    let id: String
    let title: String
    let subtitle: String
    let symbol: String
    let shortcut: String?
    let action: () -> Void
}

/// ⌘K fuzzy command launcher.
struct CommandPaletteView: View {
    @Binding var query: String
    var commands: [CommandItem]
    var onRun: (CommandItem) -> Void
    var onDismiss: () -> Void

    @FocusState private var fieldFocused: Bool

    private var filtered: [CommandItem] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return commands }
        return commands.filter {
            $0.title.lowercased().contains(q)
                || $0.subtitle.lowercased().contains(q)
                || $0.id.lowercased().contains(q)
        }
    }

    var body: some View {
        ZStack {
            // Backdrop — click outside to close
            Color.black.opacity(0.55)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { onDismiss() }

            paletteCard
        }
        .focusable()
        .focusEffectDisabled()
        .onKeyPress(.escape) { onDismiss(); return .handled }
        .onExitCommand { onDismiss() }
        .onAppear {
            query = ""
            DispatchQueue.main.async { fieldFocused = true }
        }
    }

    private var paletteCard: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "command")
                    .foregroundStyle(Color.skylCyan)
                TextField("Type a command…", text: $query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 16, weight: .medium))
                    .focused($fieldFocused)
                    .onSubmit { runFirst() }
                Button(action: onDismiss) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(Theme.tertiaryText)
                }
                .buttonStyle(.plain)
                .help("Close (Esc)")
            }
            .padding(16)

            Divider().opacity(0.3)

            // List scrolls reliably on macOS; ScrollView often eats wheel events here.
            List(filtered) { cmd in
                Button { onRun(cmd) } label: {
                    HStack(spacing: 12) {
                        Image(systemName: cmd.symbol)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Color.skylCyan)
                            .frame(width: 24)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(cmd.title)
                                .font(.system(size: 14, weight: .semibold))
                            Text(cmd.subtitle)
                                .font(.caption)
                                .foregroundStyle(Theme.secondaryText)
                        }
                        Spacer()
                        if let shortcut = cmd.shortcut {
                            Text(shortcut)
                                .font(.system(size: 10, weight: .medium, design: .monospaced))
                                .foregroundStyle(Theme.tertiaryText)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3)
                                .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 4))
                        }
                    }
                    .padding(.vertical, 4)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .listRowBackground(Color.clear)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .frame(height: 320)

            Text("↑↓ scroll  ·  ↵ run  ·  esc close")
                .font(.system(size: 9, design: .monospaced))
                .foregroundStyle(Theme.tertiaryText)
                .padding(.vertical, 8)
        }
        .frame(width: 520)
        .background(
            DarkFrostedFill(scrim: 0.75, cornerRadius: 14)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.skylCyan.opacity(0.45), lineWidth: 1)
        )
        .shadow(color: Color.skylCyan.opacity(0.25), radius: 24)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func runFirst() {
        guard let first = filtered.first else { return }
        onRun(first)
    }
}
