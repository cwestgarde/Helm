import SwiftUI

/// Pulsing red WAR ROOM entry — impossible to miss.
struct WarRoomButton: View {
    var action: () -> Void

    @State private var pulse = false
    @State private var shimmer = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: "flame.fill")
                    .font(.system(size: 13, weight: .bold))
                    .symbolEffect(.pulse, options: .repeating, value: pulse)
                Text("WAR ROOM")
                    .font(.system(size: 12, weight: .black, design: .monospaced))
                    .tracking(1.2)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color(red: 0.95, green: 0.12, blue: 0.18),
                                    Color(red: 0.72, green: 0.05, blue: 0.12)
                                ],
                                startPoint: shimmer ? .topLeading : .bottomTrailing,
                                endPoint: shimmer ? .bottomTrailing : .topLeading
                            )
                        )
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.25), lineWidth: 1)
                }
            )
            .shadow(color: Color.negative.opacity(pulse ? 0.65 : 0.35), radius: pulse ? 16 : 8, x: 0, y: 3)
            .scaleEffect(pulse ? 1.02 : 1.0)
        }
        .buttonStyle(.plain)
        .onAppear {
            withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) {
                pulse = true
            }
            withAnimation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true)) {
                shimmer = true
            }
        }
    }
}
