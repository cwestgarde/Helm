import SwiftUI

/// Pulsing gold BOARD ROOM entry.
struct BoardRoomButton: View {
    var action: () -> Void

    @State private var pulse = false
    @State private var shimmer = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: "chart.line.uptrend.xyaxis")
                    .font(.system(size: 13, weight: .bold))
                    .symbolEffect(.pulse, options: .repeating, value: pulse)
                Text("BOARD ROOM")
                    .font(.system(size: 12, weight: .black, design: .monospaced))
                    .tracking(1.2)
            }
            .foregroundStyle(Color(red: 0.12, green: 0.10, blue: 0.06))
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.boardGoldBright,
                                    Color.boardGold,
                                    Color(red: 0.72, green: 0.55, blue: 0.22)
                                ],
                                startPoint: shimmer ? .topLeading : .bottomTrailing,
                                endPoint: shimmer ? .bottomTrailing : .topLeading
                            )
                        )
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.35), lineWidth: 1)
                }
            )
            .shadow(color: Color.boardGold.opacity(pulse ? 0.55 : 0.28), radius: pulse ? 14 : 7, x: 0, y: 3)
            .scaleEffect(pulse ? 1.02 : 1.0)
        }
        .buttonStyle(.plain)
        .onAppear {
            withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) { pulse = true }
            withAnimation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true)) { shimmer = true }
        }
    }
}
