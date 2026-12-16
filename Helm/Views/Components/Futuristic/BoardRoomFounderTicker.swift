import SwiftUI

/// Tiny top-right quote rotator — founder's frame without covering the portrait.
struct BoardRoomFounderTicker: View {
    private static let quotes = [
        "Stay hungry. Stay foolish.",
        "Innovation distinguishes between a leader and a follower.",
        "The people who are crazy enough to think they can change the world are the ones who do.",
        "Design is not just what it looks like and feels like. Design is how it works.",
        "Simple can be harder than complex.",
        "Real artists ship.",
        "Think different."
    ]

    @State private var index = 0
    @State private var visible = true

    private let interval: TimeInterval = 7

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "quote.opening")
                .font(.system(size: 8, weight: .bold))
                .foregroundStyle(Color.boardGold.opacity(0.55))

            Text(Self.quotes[index])
                .font(.system(size: 10, weight: .medium, design: .serif))
                .italic()
                .foregroundStyle(Color.boardGold.opacity(0.82))
                .lineLimit(2)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: 280, alignment: .trailing)
                .opacity(visible ? 1 : 0)
                .animation(.easeInOut(duration: 0.45), value: visible)

            Text("1955–2011")
                .font(.system(size: 8, weight: .medium, design: .monospaced))
                .tracking(1.2)
                .foregroundStyle(Color.boardGold.opacity(0.28))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background {
            Capsule(style: .continuous)
                .fill(.ultraThinMaterial.opacity(0.35))
                .background(Capsule(style: .continuous).fill(Color.black.opacity(0.22)))
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(Color.boardGold.opacity(0.22), lineWidth: 0.5)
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
