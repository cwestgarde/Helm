import SwiftUI

struct SidebarView: View {
    @Binding var selection: ServiceKind
    var onWarRoom: () -> Void
    @Environment(CredentialStore.self) private var store

    var body: some View {
        VStack(spacing: 0) {
            brand
                .padding(.horizontal, 14)
                .padding(.top, 14)
                .padding(.bottom, 10)

            ScrollView {
                VStack(spacing: 6) {
                    navItem(.overview)
                    navItem(.analytics)

                    sectionLabel("The Gang")
                    ForEach(ServiceKind.services) { kind in
                        navItem(kind)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 8)
            }

            Divider().opacity(0.25)
                .padding(.horizontal, 14)

            WarRoomButton(action: onWarRoom)
                .padding(.horizontal, 10)
                .padding(.bottom, 8)

            navItem(.settings)
                .padding(.horizontal, 10)
                .padding(.vertical, 12)
        }
        .background {
            ZStack {
                Theme.canvas
                VisualEffectView(material: .sidebar, blending: .behindWindow)
                    .opacity(0.22)
                Color.black.opacity(Theme.sidebarScrim)
            }
            .ignoresSafeArea()
        }
    }

    // MARK: Brand

    private var brand: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color.skylCyan.opacity(0.35), Color.skylViolet.opacity(0.2)],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 36, height: 36)
                Image(systemName: "scope")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Color.skylCyan)
            }
            .glow(.skylCyan, radius: 6, intensity: 0.4)

            VStack(alignment: .leading, spacing: 2) {
                Text(AppInfo.name)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                Text("COMMAND DECK")
                    .font(.system(size: 8, weight: .semibold, design: .monospaced))
                    .tracking(1.2)
                    .foregroundStyle(Theme.tertiaryText)
            }
            Spacer(minLength: 0)
        }
    }

    private func sectionLabel(_ title: String) -> some View {
        Text(title.uppercased())
            .font(.system(size: 9, weight: .semibold, design: .monospaced))
            .tracking(1.2)
            .foregroundStyle(Theme.tertiaryText)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 6)
            .padding(.top, 10)
            .padding(.bottom, 2)
    }

    // MARK: Nav item

    private func navItem(_ kind: ServiceKind) -> some View {
        let selected = selection == kind
        let configured = ServiceKind.services.contains(kind) && store.isConfigured(kind)

        return Button {
            withAnimation(.easeOut(duration: 0.18)) { selection = kind }
        } label: {
            HStack(spacing: 11) {
                ZStack {
                    Circle()
                        .fill(kind.tint.opacity(selected ? 0.24 : 0.12))
                        .frame(width: 32, height: 32)
                    Image(systemName: kind.symbol)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(kind.tint)
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text(kind.title)
                        .font(.system(size: 13, weight: selected ? .semibold : .medium))
                        .foregroundStyle(.primary)
                    if ServiceKind.services.contains(kind) {
                        Text(configured ? "Connected" : "Not set up")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(configured ? Color.positive.opacity(0.85) : Theme.tertiaryText)
                    }
                }

                Spacer(minLength: 0)

                if ServiceKind.services.contains(kind) {
                    Circle()
                        .fill(configured ? Color.positive : Color.secondary.opacity(0.35))
                        .frame(width: 6, height: 6)
                        .glow(.positive, radius: configured ? 4 : 0, intensity: 0.5)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background {
                if selected {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(kind.tint.opacity(0.14))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(
                                    LinearGradient(
                                        colors: [kind.tint.opacity(0.55), kind.tint.opacity(0.18)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    lineWidth: 1
                                )
                        )
                        .shadow(color: kind.tint.opacity(0.2), radius: 8, x: 0, y: 3)
                }
            }
            .overlay(alignment: .leading) {
                if selected {
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [kind.tint, kind.tint.opacity(0.4)],
                                startPoint: .top, endPoint: .bottom
                            )
                        )
                        .frame(width: 3)
                        .padding(.vertical, 7)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(SidebarButtonStyle())
    }
}

private struct SidebarButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.75 : 1)
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
