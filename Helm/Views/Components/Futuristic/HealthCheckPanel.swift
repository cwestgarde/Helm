import SwiftUI

struct HealthCheckPanel: View {
    var probes: [HealthProbe]
    var isRunning: Bool
    var onPing: () -> Void

    private var allOK: Bool { !probes.isEmpty && probes.allSatisfy(\.ok) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("STACK HEALTH", systemImage: "waveform.path.ecg")
                    .hudLabel()
                    .foregroundStyle(Theme.secondaryText)
                Spacer()
                if allOK {
                    Text("ALL GREEN")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundStyle(Color.positive)
                }
                Button(action: onPing) {
                    HStack(spacing: 5) {
                        Image(systemName: "bolt.fill")
                            .rotationEffect(.degrees(isRunning ? 360 : 0))
                            .animation(isRunning ? .linear(duration: 0.8).repeatForever(autoreverses: false) : .default,
                                       value: isRunning)
                        Text("Ping Stack")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(Color.skylCyan.opacity(0.16), in: Capsule())
                    .foregroundStyle(Color.skylCyan)
                }
                .buttonStyle(.plain)
                .disabled(isRunning)
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 10)], spacing: 10) {
                ForEach(probes) { probe in
                    probeRow(probe)
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity)
        .consolePanel(tint: allOK ? .positive : .warning)
    }

    private func probeRow(_ probe: HealthProbe) -> some View {
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(probe.ok ? Color.positive.opacity(0.18) : Color.negative.opacity(0.14))
                    .frame(width: 32, height: 32)
                Image(systemName: probe.symbol)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(probe.ok ? Color.positive : Color.negative)
            }
            .glow(probe.ok ? .positive : .negative, radius: probe.ok ? 4 : 0, intensity: 0.4)

            VStack(alignment: .leading, spacing: 2) {
                Text(probe.name)
                    .font(.system(size: 12, weight: .semibold))
                Text(probe.detail)
                    .font(.system(size: 9, weight: .medium, design: .monospaced))
                    .foregroundStyle(Theme.secondaryText)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            Text(probe.ok ? "OK" : "DOWN")
                .font(.system(size: 8, weight: .bold, design: .monospaced))
                .foregroundStyle(probe.ok ? Color.positive : Color.negative)
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(probe.ok ? Color.positive.opacity(0.06) : Color.negative.opacity(0.06))
        )
    }
}
