import SwiftUI

/// The Overview's hero: a central core wired to each service node. Links carry
/// flowing energy when online, a radar sweeps the field, and online nodes pulse.
/// Tapping a node navigates to that service.
struct ConnectionConstellation: View {
    var statuses: [ServiceKind: ServiceState]
    var onlineCount: Int
    var onTap: (ServiceKind) -> Void
    var height: CGFloat = 300

    private let services = ServiceKind.services
    /// 12 Hz — low enough to stay smooth without hammering the compositor.
    private let frameInterval: TimeInterval = 1.0 / 12.0

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let radius = min(size.width, size.height) / 2 - 64

            ZStack {
                // Single Canvas handles all animation — no drawingGroup needed
                // (Canvas already renders into its own compositing layer).
                TimelineView(.animation(minimumInterval: frameInterval)) { timeline in
                    let t = timeline.date.timeIntervalSinceReferenceDate
                    Canvas { context, canvasSize in
                        let c = CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2)
                        let r = min(canvasSize.width, canvasSize.height) / 2 - 64
                        drawField(context, center: c, radius: r, t: t)
                        for (index, kind) in services.enumerated() {
                            let p = nodePoint(index: index, count: services.count, center: c, radius: r)
                            drawLink(context, from: c, to: p, state: statuses[kind] ?? .offline, t: t)
                            // Draw pulsing halo in Canvas so no extra SwiftUI animation layer
                            drawNodeHalo(context, at: p, state: statuses[kind] ?? .offline, t: t)
                        }
                        drawCore(context, center: c, t: t)
                    }
                }

                ForEach(Array(services.enumerated()), id: \.element) { index, kind in
                    let p = nodePoint(index: index, count: services.count, center: center, radius: radius)
                    ConstellationNode(kind: kind, state: statuses[kind] ?? .offline) { onTap(kind) }
                        .position(p)
                }

                coreLabel.position(center)
            }
        }
        .frame(height: height)
    }

    private var coreLabel: some View {
        VStack(spacing: 2) {
            Image(systemName: "scope")
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(.white)
                .shadow(color: Color.skylCyan.opacity(0.6), radius: 6)
            Text("\(onlineCount)/\(services.count)")
                .font(.system(size: 13, weight: .bold, design: .monospaced))
                .foregroundStyle(Color.skylCyan)
            Text("LINKED")
                .font(.system(size: 8, weight: .semibold, design: .monospaced))
                .tracking(2)
                .foregroundStyle(Theme.tertiaryText)
        }
    }

    // MARK: Geometry

    private func nodePoint(index: Int, count: Int, center: CGPoint, radius: CGFloat) -> CGPoint {
        let angle = Angle(degrees: -90 + Double(index) / Double(count) * 360).radians
        return CGPoint(x: center.x + CGFloat(cos(angle)) * radius,
                       y: center.y + CGFloat(sin(angle)) * radius)
    }

    // MARK: Canvas drawing

    private func drawField(_ context: GraphicsContext, center: CGPoint, radius: CGFloat, t: TimeInterval) {
        for ring in 1...3 {
            let rr = radius * CGFloat(ring) / 3
            let rect = CGRect(x: center.x - rr, y: center.y - rr, width: rr * 2, height: rr * 2)
            context.stroke(Path(ellipseIn: rect), with: .color(.skylGrid), lineWidth: 1)
        }

        let sweepAngle = (t.truncatingRemainder(dividingBy: 6) / 6) * 2 * .pi
        var sweep = Path()
        sweep.move(to: center)
        sweep.addLine(to: CGPoint(x: center.x + CGFloat(cos(sweepAngle)) * radius,
                                  y: center.y + CGFloat(sin(sweepAngle)) * radius))
        context.stroke(sweep, with: .color(Color.skylCyan.opacity(0.3)), lineWidth: 1.5)

        var wedge = Path()
        wedge.move(to: center)
        wedge.addArc(center: center, radius: radius,
                     startAngle: .radians(sweepAngle - 0.5),
                     endAngle: .radians(sweepAngle),
                     clockwise: false)
        wedge.closeSubpath()
        context.fill(wedge, with: .color(Color.skylCyan.opacity(0.04)))
    }

    private func drawNodeHalo(_ context: GraphicsContext, at point: CGPoint, state: ServiceState, t: TimeInterval) {
        guard state == .online else { return }
        // Outward pulse ring — replaces the SwiftUI repeatForever on each node
        let phase = t.truncatingRemainder(dividingBy: 2.0) / 2.0
        let scale = 26 + 18 * phase
        let opacity = 0.35 * (1 - phase)
        let rect = CGRect(x: point.x - scale, y: point.y - scale, width: scale * 2, height: scale * 2)
        context.stroke(Path(ellipseIn: rect), with: .color(state.color.opacity(opacity)), lineWidth: 1.5)
    }

    private func drawLink(_ context: GraphicsContext, from: CGPoint, to: CGPoint, state: ServiceState, t: TimeInterval) {
        var line = Path()
        line.move(to: from)
        line.addLine(to: to)

        switch state {
        case .online:
            context.stroke(line, with: .color(state.color.opacity(0.2)), lineWidth: 1)
            context.stroke(line, with: .color(state.color.opacity(0.85)),
                           style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [3, 9], dashPhase: -t * 20))
        case .connecting:
            let pulse = 0.4 + 0.4 * sin(t * 4)
            context.stroke(line, with: .color(state.color.opacity(pulse)),
                           style: StrokeStyle(lineWidth: 1.5, dash: [2, 8], dashPhase: -t * 36))
        case .error:
            context.stroke(line, with: .color(state.color.opacity(0.45)),
                           style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
        case .offline:
            context.stroke(line, with: .color(.white.opacity(0.05)), lineWidth: 1)
        }
    }

    private func drawCore(_ context: GraphicsContext, center: CGPoint, t: TimeInterval) {
        let pulse = 1 + 0.1 * sin(t * 2)
        let coreR: CGFloat = 28 * pulse
        let rect = CGRect(x: center.x - coreR, y: center.y - coreR, width: coreR * 2, height: coreR * 2)
        context.fill(
            Path(ellipseIn: rect),
            with: .radialGradient(
                Gradient(colors: [Color.skylCyan.opacity(0.45), Color.skylCyan.opacity(0)]),
                center: center, startRadius: 0, endRadius: coreR
            )
        )
        let innerR: CGFloat = 22
        let innerRect = CGRect(x: center.x - innerR, y: center.y - innerR, width: innerR * 2, height: innerR * 2)
        context.fill(Path(ellipseIn: innerRect), with: .color(Color.black.opacity(0.3)))
        context.stroke(Path(ellipseIn: innerRect), with: .color(.skylCyan.opacity(0.75)), lineWidth: 1.5)
    }
}

/// A tappable service node — visual chrome only, no animation state.
/// All pulsing is drawn by the parent Canvas.
struct ConstellationNode: View {
    let kind: ServiceKind
    let state: ServiceState
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(state.color.opacity(0.15))
                    .frame(width: 52, height: 52)
                Circle()
                    .strokeBorder(state.color.opacity(0.65), lineWidth: 1.5)
                    .frame(width: 52, height: 52)
                Image(systemName: kind.symbol)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(state.color)
            }
            .overlay(alignment: .top) {
                VStack(spacing: 2) {
                    Text(kind.title.uppercased())
                        .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                        .tracking(1)
                        .foregroundStyle(.primary)
                    Text(state.label)
                        .font(.system(size: 7.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(state.color)
                }
                .offset(y: 58)
                .fixedSize()
            }
        }
        .buttonStyle(.plain)
    }
}
