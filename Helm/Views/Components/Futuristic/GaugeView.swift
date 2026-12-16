import SwiftUI

/// A 270° arc the value sweep is drawn along.
struct GaugeArc: Shape {
    var progress: Double
    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) / 2
        path.addArc(
            center: center,
            radius: radius,
            startAngle: .degrees(135),
            endAngle: .degrees(135 + 270 * max(0, min(progress, 1))),
            clockwise: false
        )
        return path
    }
}

/// Car-dashboard style circular gauge: glowing value arc, a traveling knob, an
/// animated count-up readout, and an icon. Dims when its service is offline.
struct GaugeView: View {
    var title: String
    var value: Double
    var maxValue: Double
    var tint: Color
    var systemImage: String
    var format: (Double) -> String
    var enabled: Bool = true

    @State private var progress: Double = 0

    private var target: Double {
        guard enabled, maxValue > 0 else { return 0 }
        return min(max(value / maxValue, 0), 1)
    }

    var body: some View {
        VStack(spacing: 12) {
            GeometryReader { geo in
                let side = min(geo.size.width, geo.size.height)
                let lineWidth = side * 0.085
                ZStack {
                    GaugeArc(progress: 1)
                        .stroke(tint.opacity(0.12),
                                style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))

                    GaugeArc(progress: progress)
                        .stroke(
                            AngularGradient(
                                gradient: Gradient(colors: [tint.opacity(0.35), tint]),
                                center: .center,
                                startAngle: .degrees(135),
                                endAngle: .degrees(405)
                            ),
                            style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                        )
                        .shadow(color: enabled ? tint.opacity(0.3) : .clear, radius: 3)

                    knob(side: side, lineWidth: lineWidth)
                    readout
                }
                .frame(width: side, height: side)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(height: 116)

            Text(title.uppercased())
                .hudLabel()
                .foregroundStyle(Theme.secondaryText)
        }
        .onAppear { animate() }
        .onChange(of: value) { _, _ in animate() }
        .onChange(of: enabled) { _, _ in animate() }
    }

    private func animate() {
        withAnimation(.easeOut(duration: 0.6)) { progress = target }
    }

    private var readout: some View {
        VStack(spacing: 1) {
            Image(systemName: systemImage)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(enabled ? tint : tint.opacity(0.4))
            if enabled {
                CountUpNumber(target: value, format: format)
                    .font(.system(size: 21, weight: .semibold, design: .rounded))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
            } else {
                Text("—")
                    .font(.system(size: 21, weight: .semibold, design: .rounded))
                    .foregroundStyle(Theme.tertiaryText)
            }
        }
        .frame(maxWidth: 80)
    }

    private func knob(side: CGFloat, lineWidth: CGFloat) -> some View {
        let radius = side / 2 - lineWidth / 2
        let angle = Angle(degrees: 135 + 270 * progress).radians
        let x = side / 2 + CGFloat(cos(angle)) * radius
        let y = side / 2 + CGFloat(sin(angle)) * radius
        return Circle()
            .fill(tint)
            .frame(width: lineWidth * 0.85, height: lineWidth * 0.85)
            .shadow(color: tint.opacity(0.4), radius: 2)
            .position(x: x, y: y)
            .opacity(enabled ? 1 : 0.25)
    }
}
