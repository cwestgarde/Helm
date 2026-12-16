import SwiftUI

/// Falling green glyphs — Matrix / mainframe aesthetic.
struct MatrixRainView: View {
    private let glyphs = Array("ｱｲｳｴｵｶｷｸｹｺｻｼｽｾｿ0123456789ABCDEFSKYLアイウエオハヒフヘホマミムメモ")

    @State private var columns: [RainColumn] = []

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30)) { timeline in
            Canvas { context, size in
                let t = timeline.date.timeIntervalSinceReferenceDate
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.black))

                for col in columns {
                    let x = col.x * size.width
                    let headY = (col.offset(t) * size.height).truncatingRemainder(dividingBy: size.height + 200) - 100

                    for row in 0..<col.length {
                        let y = headY - CGFloat(row) * col.fontSize * 1.15
                        guard y > -20, y < size.height + 20 else { continue }

                        let ch = col.chars[row % col.chars.count]
                        let fade = max(0, 1 - Double(row) / Double(col.length))
                        let isHead = row == 0
                        let color = Color(
                            red: isHead ? 0.75 : 0.0,
                            green: isHead ? 1.0 : 0.55 + fade * 0.4,
                            blue: isHead ? 0.85 : 0.1
                        ).opacity(isHead ? 1 : fade * 0.85)

                        context.draw(
                            Text(String(ch))
                                .font(.system(size: col.fontSize, weight: .bold, design: .monospaced))
                                .foregroundColor(color),
                            at: CGPoint(x: x, y: y),
                            anchor: .top
                        )
                    }
                }
            }
        }
        .onAppear { seedColumns() }
        .background(Color.black)
    }

    private func seedColumns() {
        columns = (0..<48).map { i in
            RainColumn(
                x: CGFloat(i) / 47,
                fontSize: CGFloat.random(in: 11...16),
                speed: Double.random(in: 0.08...0.22),
                length: Int.random(in: 12...28),
                phase: Double.random(in: 0...2),
                chars: (0..<30).map { _ in glyphs.randomElement()! }
            )
        }
    }
}

private struct RainColumn {
    var x: CGFloat
    var fontSize: CGFloat
    var speed: Double
    var length: Int
    var phase: Double
    var chars: [Character]

    func offset(_ time: TimeInterval) -> CGFloat {
        CGFloat(fmod(time * speed + phase, 1.4) / 1.4)
    }
}

/// CRT scanlines + vignette.
struct CRTOverlay: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [.clear, .black.opacity(0.35)],
                startPoint: .center,
                endPoint: .bottom
            )
            Canvas { context, size in
                var path = Path()
                for y in stride(from: 0, to: size.height, by: 3) {
                    path.addRect(CGRect(x: 0, y: y, width: size.width, height: 1))
                }
                context.fill(path, with: .color(.black.opacity(0.12)))
            }
            .blendMode(.multiply)
        }
        .allowsHitTesting(false)
    }
}
