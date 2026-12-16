import SwiftUI

/// A `Text` whose displayed number interpolates smoothly when its value changes.
struct AnimatedNumber: View, Animatable {
    var value: Double
    var format: (Double) -> String

    var animatableData: Double {
        get { value }
        set { value = newValue }
    }

    var body: some View {
        Text(format(value))
    }
}

/// Counts up from 0 to `target` on appear, and animates to new targets on change.
/// Gives the "instrument spinning up" feel of a car dashboard.
struct CountUpNumber: View {
    var target: Double
    var format: (Double) -> String
    var duration: Double = 0.55

    @State private var shown: Double = 0

    var body: some View {
        AnimatedNumber(value: shown, format: format)
            .onAppear {
                shown = 0
                withAnimation(.easeOut(duration: duration)) { shown = target }
            }
            .onChange(of: target) { _, newValue in
                withAnimation(.easeOut(duration: 0.45)) { shown = newValue }
            }
    }
}
