import SwiftUI

/// Futuristic "command console" palette + surface styling layered on top of the
/// existing translucent design. Used heavily on the Overview.
extension Color {
    static let skylCyan = Color(red: 0.36, green: 0.93, blue: 0.96)
    static let skylViolet = Color(red: 0.55, green: 0.52, blue: 0.98)
    static let skylGrid = Color(red: 0.36, green: 0.93, blue: 0.96).opacity(0.10)
    static let boardGold = Color(red: 0.88, green: 0.72, blue: 0.38)
    static let boardGoldBright = Color(red: 0.96, green: 0.84, blue: 0.52)
}

extension View {
    /// Dark frosted panel with a glowing hairline border — the core console look.
    func consolePanel(tint: Color = .skylCyan,
                      cornerRadius: CGFloat = 16,
                      glow: Bool = true) -> some View {
        self
            .background(
                DarkFrostedFill(material: .hudWindow, scrim: Theme.panelScrim + 0.06, cornerRadius: cornerRadius)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                tint.opacity(0.68),
                                tint.opacity(0.22),
                                Color.white.opacity(0.07)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            )
            .shadow(color: glow ? tint.opacity(0.34) : .clear, radius: 20, x: 0, y: 8)
            .shadow(color: glow ? tint.opacity(0.12) : .clear, radius: 4, x: 0, y: 0)
    }

    /// A soft outer glow, useful for active/online elements.
    func glow(_ color: Color, radius: CGFloat = 8, intensity: Double = 0.7) -> some View {
        self.shadow(color: color.opacity(intensity), radius: radius)
    }

    /// Monospaced technical label styling (HUD captions).
    func hudLabel() -> some View {
        self.font(.system(size: 10, weight: .semibold, design: .monospaced))
            .tracking(1.4)
    }
}
