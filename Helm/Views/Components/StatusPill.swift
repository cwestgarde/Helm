import SwiftUI

struct StatusPill: View {
    enum Kind { case good, warn, bad, neutral

        var color: Color {
            switch self {
            case .good: return .positive
            case .warn: return .warning
            case .bad: return .negative
            case .neutral: return .secondary
            }
        }
    }

    var text: String
    var kind: Kind

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(kind.color)
                .frame(width: 7, height: 7)
            Text(text)
                .font(.caption.weight(.medium))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(kind.color.opacity(0.14), in: Capsule())
        .foregroundStyle(kind.color)
    }
}
