import SwiftUI
import AppKit

enum BoardRoomAssets {
    static var stevePortrait: NSImage? {
        guard let url = Bundle.main.url(forResource: "steve", withExtension: "jpg") else { return nil }
        return NSImage(contentsOf: url)
    }
}

/// Executive backdrop — Steve portrait anchored right, metrics readable on the left.
struct BoardRoomBackdrop: View {
    var body: some View {
        ZStack {
            portraitLayer
            readabilityScrim
            goldWash
            bottomVignette
        }
    }

    private var portraitLayer: some View {
        Group {
            if let portrait = BoardRoomAssets.stevePortrait {
                GeometryReader { geo in
                    Image(nsImage: portrait)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .saturation(0.94)
                        .contrast(1.02)
                        .frame(width: geo.size.width * 1.1, height: geo.size.height)
                        .offset(x: geo.size.width * 0.08)
                        .frame(width: geo.size.width, height: geo.size.height, alignment: .trailing)
                        .clipped()
                }
            } else {
                Theme.canvas
            }
        }
        .ignoresSafeArea()
    }

    private var readabilityScrim: some View {
        ZStack {
            Color.black.opacity(0.14)

            LinearGradient(
                colors: [
                    Color.black.opacity(0.48),
                    Color.black.opacity(0.22),
                    Color.clear
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
        }
        .ignoresSafeArea()
    }

    private var goldWash: some View {
        RadialGradient(
            colors: [
                Color.boardGold.opacity(0.16),
                Color.boardGold.opacity(0.04),
                .clear
            ],
            center: .topTrailing,
            startRadius: 40,
            endRadius: 720
        )
        .ignoresSafeArea()
    }

    private var bottomVignette: some View {
        LinearGradient(
            colors: [.clear, Color.black.opacity(0.22)],
            startPoint: UnitPoint(x: 0.5, y: 0.6),
            endPoint: .bottom
        )
        .ignoresSafeArea()
    }
}
