import AppKit
import SwiftUI

/// Near-fullscreen dimensions for War Room / Board Room sheets.
enum ExecutiveRoomSizing {
    static var size: CGSize {
        let fallback = CGSize(width: 1520, height: 940)
        guard let screen = NSScreen.main?.visibleFrame else { return fallback }
        return CGSize(
            width: max(screen.width * 0.96, 1100),
            height: max(screen.height * 0.92, 720)
        )
    }
}

extension View {
    func executiveRoomFrame() -> some View {
        frame(width: ExecutiveRoomSizing.size.width, height: ExecutiveRoomSizing.size.height)
    }
}
