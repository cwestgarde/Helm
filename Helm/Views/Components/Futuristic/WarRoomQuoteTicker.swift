import SwiftUI

/// Tiny top-right war quote rotator — Jocko energy, ops humor.
struct WarRoomQuoteTicker: View {
    private static let quotes = [
        "Good.",
        "Discipline equals freedom.",
        "Default aggressive.",
        "If the metrics are down, that's good. Now you know.",
        "Don't get emotional. Ping the stack.",
        "When in doubt, ship it.",
        "The only easy day was yesterday.",
        "Prioritize and execute.",
        "Hold the line. Refresh the dashboard.",
        "No excuses. Just telemetry.",
        "Wake up early. Check the threats. Win.",
        "You already know what to do. You just gotta do it."
    ]

    @State private var index = 0
    @State private var visible = true

    private let interval: TimeInterval = 6.5

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "scope")
                .font(.system(size: 8, weight: .bold))
                .foregroundStyle(Color.negative.opacity(0.7))

            Text(Self.quotes[index])
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundStyle(Color.negative.opacity(0.9))
                .lineLimit(2)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: 300, alignment: .trailing)
                .opacity(visible ? 1 : 0)
                .animation(.easeInOut(duration: 0.45), value: visible)

            Text("GOOD")
                .font(.system(size: 8, weight: .black, design: .monospaced))
                .tracking(1.2)
                .foregroundStyle(Color.negative.opacity(0.35))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background {
            Capsule(style: .continuous)
                .fill(.ultraThinMaterial.opacity(0.32))
                .background(Capsule(style: .continuous).fill(Color.black.opacity(0.35)))
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(Color.negative.opacity(0.35), lineWidth: 0.5)
                )
        }
        .onAppear { startRotation() }
    }

    private func startRotation() {
        Task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(interval))
                withAnimation(.easeOut(duration: 0.35)) { visible = false }
                try? await Task.sleep(for: .milliseconds(400))
                index = (index + 1) % Self.quotes.count
                withAnimation(.easeIn(duration: 0.35)) { visible = true }
            }
        }
    }
}
