import SwiftUI

/// Mission-control health readout — beacons and a runway bar, not the Overview grid.
struct WarRoomHealthStrip: View {
    var probes: [HealthProbe]
    var isRunning: Bool
    var onPing: () -> Void

    private var healthyCount: Int { probes.filter(\.ok).count }
    private var allOK: Bool { !probes.isEmpty && probes.allSatisfy(\.ok) }

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(statusHeadline)
                        .font(.system(size: 32, weight: .black, design: .monospaced))
                        .foregroundStyle(allOK ? Color.positive : Color.negative)
                    Text("\(healthyCount)/\(probes.count) probes green · stack health")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundStyle(Theme.secondaryText)
                }

                Spacer()

                Button(action: onPing) {
                    HStack(spacing: 8) {
                        Image(systemName: "bolt.circle.fill")
                            .font(.title3)
                            .rotationEffect(.degrees(isRunning ? 360 : 0))
                            .animation(isRunning ? .linear(duration: 0.8).repeatForever(autoreverses: false) : .default,
                                       value: isRunning)
                        Text(isRunning ? "PINGING…" : "RUN PROBES")
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(Color.negative.opacity(0.2), in: Capsule())
                    .foregroundStyle(Color.negative)
                }
                .buttonStyle(.plain)
                .disabled(isRunning)
            }

            HStack(spacing: 14) {
                ForEach(probes) { probe in
                    beacon(probe)
                        .frame(maxWidth: .infinity)
                }
            }

            runwayBar
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .consolePanel(tint: allOK ? .positive : .negative)
    }

    private var statusHeadline: String {
        if probes.isEmpty { return isRunning ? "SCANNING…" : "NO DATA" }
        if allOK { return "NOMINAL" }
        if healthyCount == 0 { return "CRITICAL" }
        return "DEGRADED"
    }

    private var runwayBar: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("RUNWAY")
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .tracking(2)
                .foregroundStyle(Theme.tertiaryText)

            HStack(spacing: 6) {
                ForEach(probes) { probe in
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(probe.ok ? Color.positive : Color.negative)
                        .frame(maxWidth: .infinity)
                        .frame(height: 10)
                        .overlay {
                            if probe.ok {
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .fill(Color.positive.opacity(0.55))
                                    .blur(radius: 4)
                            }
                        }
                }
            }
        }
    }

    private func beacon(_ probe: HealthProbe) -> some View {
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(probe.ok ? Color.positive.opacity(0.12) : Color.negative.opacity(0.14))
                    .frame(width: 88, height: 88)
                Circle()
                    .strokeBorder(probe.ok ? Color.positive.opacity(0.7) : Color.negative.opacity(0.8), lineWidth: 2)
                    .frame(width: 88, height: 88)
                Image(systemName: probe.symbol)
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(probe.ok ? Color.positive : Color.negative)
                    .glow(probe.ok ? .positive : .negative, radius: probe.ok ? 10 : 6, intensity: 0.75)
            }

            Text(probe.name.uppercased())
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundStyle(Theme.secondaryText)

            Text("\(probe.latencyMs)ms")
                .font(.system(size: 22, weight: .bold, design: .monospaced))
                .foregroundStyle(probe.ok ? Color.positive : Color.negative)

            Text(probe.ok ? "ONLINE" : "DOWN")
                .font(.system(size: 9, weight: .black, design: .monospaced))
                .foregroundStyle(probe.ok ? Color.positive.opacity(0.85) : Color.negative)
        }
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.white.opacity(0.03))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(
                            (probe.ok ? Color.positive : Color.negative).opacity(0.25),
                            lineWidth: 1
                        )
                )
        )
    }
}
