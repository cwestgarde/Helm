import SwiftUI

/// Obnoxious Matrix-style mainframe boot — plays once per app launch.
struct MainframeBootView: View {
    var onComplete: () -> Void

    @State private var revealedLines = 0
    @State private var typedChars = 0
    @State private var bootOpacity: Double = 1
    @State private var flicker = false
    @State private var glitchActive = false
    @State private var titleScale: CGFloat = 0.92
    @State private var showTitle = false
    @State private var canSkip = false
    @State private var progress: Double = 0

    private let lines = FlavourText.Boot.lines
    private let matrixGreen = Color(red: 0.0, green: 0.95, blue: 0.35)
    private let matrixBright = Color(red: 0.65, green: 1.0, blue: 0.75)

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            MatrixRainView()
                .opacity(0.55)

            CRTOverlay()

            RadialGradient(
                colors: [.clear, .black.opacity(0.5)],
                center: .center,
                startRadius: 120,
                endRadius: 520
            )
            .allowsHitTesting(false)

            VStack(spacing: 0) {
                header
                terminal
                Spacer(minLength: 0)
                progressBar
                footer
            }
            .padding(32)

            if glitchActive {
                glitchFlash
            }
        }
        .opacity(bootOpacity)
        .contentShape(Rectangle())
        .onTapGesture { skipIfAllowed() }
        .focusable()
        .onAppear { runBoot() }
        .onExitCommand { skipIfAllowed() }
        .onKeyPress(.escape) { skipIfAllowed(); return .handled }
    }

    // MARK: - Sections

    private var header: some View {
        VStack(spacing: 8) {
            if showTitle {
                ZStack {
                    Text(AppInfo.name.uppercased())
                        .font(.system(size: 28, weight: .black, design: .monospaced))
                        .foregroundStyle(matrixGreen)
                        .offset(x: glitchActive ? -3 : 0)
                    Text(AppInfo.name.uppercased())
                        .font(.system(size: 28, weight: .black, design: .monospaced))
                        .foregroundStyle(Color.cyan.opacity(glitchActive ? 0.6 : 0))
                        .offset(x: glitchActive ? 3 : 0)
                        .blendMode(.screen)
                }
                .scaleEffect(titleScale)
                .shadow(color: matrixGreen.opacity(0.8), radius: glitchActive ? 18 : 8)
                .transition(.scale.combined(with: .opacity))
            }

            Text("SKYL MAINFRAME INTERFACE")
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .tracking(3)
                .foregroundStyle(matrixGreen.opacity(0.6))
        }
        .padding(.bottom, 24)
    }

    private var terminal: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                if index < revealedLines {
                    bootLine(line, isCurrent: index == revealedLines - 1 && typedChars < line.count)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.black.opacity(0.72))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(matrixGreen.opacity(0.35), lineWidth: 1)
                )
        )
        .shadow(color: matrixGreen.opacity(0.25), radius: 12)
    }

    private func bootLine(_ full: String, isCurrent: Bool) -> some View {
        let text: String = {
            if isCurrent { return String(full.prefix(typedChars)) }
            return full
        }()
        let suffix = isCurrent && typedChars < full.count ? "▌" : ""

        return HStack(spacing: 0) {
            Text(text + suffix)
                .font(.system(size: 12, weight: .medium, design: .monospaced))
                .foregroundStyle(lineColor(for: full))
            Spacer(minLength: 0)
        }
        .opacity(flicker && isCurrent ? 0.85 : 1)
    }

    private func lineColor(for line: String) -> Color {
        if line.contains("OK") || line.contains("ONLINE") { return matrixBright }
        if line.contains("FAIL") || line.contains("WARN") { return .orange }
        if line.hasPrefix(">>>") { return matrixGreen }
        return matrixGreen.opacity(0.85)
    }

    private var progressBar: some View {
        VStack(spacing: 6) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(matrixGreen.opacity(0.12))
                    Capsule()
                        .fill(LinearGradient(
                            colors: [matrixGreen.opacity(0.5), matrixBright],
                            startPoint: .leading,
                            endPoint: .trailing
                        ))
                        .frame(width: geo.size.width * progress)
                        .shadow(color: matrixGreen.opacity(0.6), radius: 6)
                }
            }
            .frame(height: 4)

            Text("SYSTEM BOOT \(Int(progress * 100))%")
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundStyle(matrixGreen.opacity(0.5))
        }
        .padding(.top, 20)
    }

    private var footer: some View {
        HStack {
            Text(canSkip ? "CLICK OR ESC TO SKIP" : "INITIALIZING…")
                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                .foregroundStyle(matrixGreen.opacity(canSkip ? 0.45 : 0.25))
            Spacer()
            Text(FlavourText.Boot.footer)
                .font(.system(size: 9, design: .monospaced))
                .foregroundStyle(matrixGreen.opacity(0.3))
        }
        .padding(.top, 10)
    }

    private var glitchFlash: some View {
        Rectangle()
            .fill(matrixBright.opacity(0.08))
            .ignoresSafeArea()
            .allowsHitTesting(false)
    }

    // MARK: - Boot sequence

    private func runBoot() {
        MainframeSoundscape.shared.playBootSequence()

        Task {
            try? await Task.sleep(for: .milliseconds(800))
            canSkip = true
        }

        Task {
            withAnimation(.easeIn(duration: 0.4)) { showTitle = true }
            pulseGlitch()
        }

        Task {
            for index in lines.indices {
                revealedLines = index + 1
                typedChars = 0
                let line = lines[index]
                for _ in line {
                    typedChars += 1
                    progress = Double(index) / Double(lines.count) + Double(typedChars) / Double(line.count * lines.count)
                    if typedChars % 4 == 0 { flicker.toggle() }
                    try? await Task.sleep(for: .milliseconds(bootDelay(for: line)))
                }
                if line.contains("OK") || line.contains("ONLINE") {
                    pulseGlitch()
                }
                try? await Task.sleep(for: .milliseconds(60))
            }

            progress = 1
            withAnimation(.spring(response: 0.5, dampingFraction: 0.7)) { titleScale = 1.05 }
            try? await Task.sleep(for: .milliseconds(500))
            withAnimation(.easeIn(duration: 0.55)) {
                bootOpacity = 0
                titleScale = 1.15
            }
            try? await Task.sleep(for: .milliseconds(600))
            MainframeSoundscape.shared.stop()
            onComplete()
        }
    }

    private func bootDelay(for line: String) -> Int {
        if line.hasPrefix(">>>") { return 28 }
        if line.contains("....") { return 12 }
        return 18
    }

    private func pulseGlitch() {
        glitchActive = true
        Task {
            try? await Task.sleep(for: .milliseconds(80))
            glitchActive = false
        }
    }

    private func skipIfAllowed() {
        guard canSkip else { return }
        MainframeSoundscape.shared.stop()
        withAnimation(.easeOut(duration: 0.25)) { bootOpacity = 0 }
        Task {
            try? await Task.sleep(for: .milliseconds(280))
            onComplete()
        }
    }
}
