import SwiftUI
import AppKit

/// Bridges `NSVisualEffectView` so SwiftUI surfaces get true macOS vibrancy /
/// translucency (the frosted-glass look used by Finder, Music, etc.).
struct VisualEffectView: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .sidebar
    var blending: NSVisualEffectView.BlendingMode = .behindWindow
    var emphasized: Bool = false

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blending
        view.state = .active
        view.isEmphasized = emphasized
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {
        view.material = material
        view.blendingMode = blending
        view.isEmphasized = emphasized
    }
}

/// Dark frosted fill — vibrancy texture with a heavy black scrim on top.
struct DarkFrostedFill: View {
    var material: NSVisualEffectView.Material = .hudWindow
    var scrim: Double = Theme.panelScrim
    var cornerRadius: CGFloat = 14

    var body: some View {
        ZStack {
            VisualEffectView(material: material, blending: .withinWindow)
            Color.black.opacity(scrim)
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}

/// Full-window dark backing. Wallpaper still peeks through slightly; borders glow harder against it.
struct WindowBackground: View {
    var body: some View {
        ZStack {
            Theme.canvas

            VisualEffectView(material: .hudWindow, blending: .behindWindow)
                .opacity(0.28)

            LinearGradient(
                colors: [
                    Color.black.opacity(Theme.windowScrim),
                    Color(red: 0.02, green: 0.07, blue: 0.09).opacity(0.88),
                    Color.black.opacity(0.92)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            // Faint cyan wash — ties into console border glow.
            RadialGradient(
                colors: [Color.skylCyan.opacity(0.04), .clear],
                center: .topTrailing,
                startRadius: 40,
                endRadius: 480
            )
        }
        .ignoresSafeArea()
    }
}

extension View {
    /// Dark frosted card with a glowing hairline border.
    func glassSurface(material: NSVisualEffectView.Material = .hudWindow,
                      cornerRadius: CGFloat = 14,
                      tint: Color = .skylCyan) -> some View {
        self.background(
            DarkFrostedFill(material: material, scrim: Theme.panelScrim, cornerRadius: cornerRadius)
        )
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            tint.opacity(0.52),
                            tint.opacity(0.14),
                            Color.white.opacity(0.06)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        )
        .shadow(color: tint.opacity(0.22), radius: 12, x: 0, y: 5)
    }
}
