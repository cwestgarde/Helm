import SwiftUI
import AppKit

enum WarRoomAssets {
    static var jockoPortrait: NSImage? {
        guard let url = Bundle.main.url(forResource: "jocko", withExtension: "jpg") else { return nil }
        return NSImage(contentsOf: url)
    }
}

/// Combat backdrop — Jocko anchored left, ops panels readable, quote visible right.
struct WarRoomBackdrop: View {
    var body: some View {
        ZStack {
            portraitLayer
            readabilityScrim
            redWash
            bottomVignette
        }
    }

    private var portraitLayer: some View {
        Group {
            if let portrait = WarRoomAssets.jockoPortrait {
                GeometryReader { geo in
                    Image(nsImage: portrait)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .saturation(0.9)
                        .contrast(1.08)
                        .frame(width: geo.size.width * 1.08, height: geo.size.height)
                        .offset(x: -geo.size.width * 0.04)
                        .frame(width: geo.size.width, height: geo.size.height, alignment: .leading)
                        .clipped()
                }
            } else {
                Color.black
            }
        }
        .ignoresSafeArea()
    }

    private var readabilityScrim: some View {
        ZStack {
            Color.black.opacity(0.18)

            LinearGradient(
                colors: [
                    Color.black.opacity(0.55),
                    Color.black.opacity(0.28),
                    Color.black.opacity(0.08)
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
        }
        .ignoresSafeArea()
    }

    private var redWash: some View {
        RadialGradient(
            colors: [
                Color.negative.opacity(0.18),
                Color.negative.opacity(0.05),
                .clear
            ],
            center: .topLeading,
            startRadius: 40,
            endRadius: 680
        )
        .ignoresSafeArea()
    }

    private var bottomVignette: some View {
        LinearGradient(
            colors: [.clear, Color.black.opacity(0.35)],
            startPoint: UnitPoint(x: 0.5, y: 0.55),
            endPoint: .bottom
        )
        .ignoresSafeArea()
    }
}
