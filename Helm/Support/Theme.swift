import SwiftUI

enum AppInfo {
    static let name = "The Helm Of Skyl"
}

enum Theme {
    static let corner: CGFloat = 14
    static let gutter: CGFloat = 20
    static let cardSpacing: CGFloat = 16

    /// Deep canvas behind the whole window.
    static let canvas = Color(red: 0.03, green: 0.04, blue: 0.06)
    /// Scrim laid over vibrancy materials — higher = darker panels.
    static let panelScrim: Double = 0.58
    static let windowScrim: Double = 0.72
    static let sidebarScrim: Double = 0.65

    /// Soft secondary text used for labels and captions.
    static let secondaryText = Color.primary.opacity(0.62)
    static let tertiaryText = Color.primary.opacity(0.42)
}

extension Color {
    static let positive = Color(red: 0.20, green: 0.78, blue: 0.46)
    static let warning = Color(red: 0.98, green: 0.71, blue: 0.20)
    static let negative = Color(red: 0.95, green: 0.36, blue: 0.36)
    static let info = Color(red: 0.39, green: 0.55, blue: 0.96)
}
