import SwiftUI

/// Vertical service list for the Overview's right rail. Each row is a button
/// into that service section, with live status and a one-line metric.
struct ServiceStatusRail: View {
    var statuses: [ServiceKind: ServiceState]
    var detail: (ServiceKind) -> String
    var onSelect: (ServiceKind) -> Void

    private let services = ServiceKind.services

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header

            VStack(spacing: 8) {
                ForEach(services) { kind in
                    row(kind)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxHeight: .infinity)
        .consolePanel(tint: .skylCyan, glow: false)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label("DATALINKS", systemImage: "point.3.connected.trianglepath.dotted")
                .hudLabel()
                .foregroundStyle(Theme.secondaryText)
            Text("\(onlineCount) online")
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .foregroundStyle(Color.skylCyan)
        }
    }

    private var onlineCount: Int {
        services.filter { statuses[$0] == .online }.count
    }

    private func row(_ kind: ServiceKind) -> some View {
        let state = statuses[kind] ?? .offline
        return Button { onSelect(kind) } label: {
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(kind.tint.opacity(0.16))
                        .frame(width: 34, height: 34)
                    Image(systemName: kind.symbol)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(kind.tint)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(kind.title)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    Text(detail(kind))
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(Theme.secondaryText)
                        .lineLimit(1)

                    HStack(spacing: 5) {
                        Circle()
                            .fill(state.color)
                            .frame(width: 5, height: 5)
                        Text(state.label)
                            .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(state.color)
                    }
                }

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(Theme.tertiaryText)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 9)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(kind.tint.opacity(state == .online ? 0.08 : 0.03))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(kind.tint.opacity(state == .online ? 0.42 : 0.1), lineWidth: 1)
            )
            .overlay(alignment: .leading) {
                if state == .online {
                    Capsule()
                        .fill(kind.tint)
                        .frame(width: 3)
                        .padding(.vertical, 8)
                }
            }
        }
        .buttonStyle(RailButtonStyle())
    }
}

private struct RailButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
