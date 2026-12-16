import SwiftUI

/// A single action button. Each carries a real action closure.
struct ActionButton: Identifiable {
    let id = UUID()
    var title: String
    var symbol: String
    var style: Style = .secondary
    var action: () -> Void = {}

    enum Style { case primary, secondary, destructive }
}

/// Horizontal row of action buttons shown at the top of each service section.
struct ActionBar: View {
    var actions: [ActionButton]
    var tint: Color

    var body: some View {
        GlassCard(padding: 14) {
            VStack(alignment: .leading, spacing: 10) {
                Text(FlavourText.States.actionBarHeader)
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(0.6)
                    .foregroundStyle(Theme.secondaryText)

                HStack(spacing: 10) {
                    ForEach(actions) { action in
                        Button(action: action.action) { Text(action.title) }
                            .buttonStyle(ActionButtonStyle(style: action.style, tint: tint, symbol: action.symbol))
                    }
                    Spacer(minLength: 0)
                }
            }
        }
    }
}

private struct ActionButtonStyle: ButtonStyle {
    var style: ActionButton.Style
    var tint: Color
    var symbol: String

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .semibold))
            configuration.label
                .font(.system(size: 12, weight: .medium))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(backgroundColor(configuration), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .foregroundStyle(foreground)
        .opacity(configuration.isPressed ? 0.7 : 1)
    }

    private var foreground: Color {
        switch style {
        case .primary: return .white
        case .secondary: return tint
        case .destructive: return Color.negative
        }
    }

    private func backgroundColor(_ configuration: Configuration) -> Color {
        switch style {
        case .primary:
            return tint.opacity(configuration.isPressed ? 0.75 : 0.9)
        case .secondary:
            return tint.opacity(configuration.isPressed ? 0.12 : 0.16)
        case .destructive:
            return Color.negative.opacity(configuration.isPressed ? 0.12 : 0.16)
        }
    }
}

