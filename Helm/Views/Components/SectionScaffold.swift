import SwiftUI

/// Shared chrome for every section: a large translucent header with title,
/// subtitle, status, and a refresh button, plus the scrollable body.
struct SectionScaffold<Content: View>: View {
    var kind: ServiceKind
    var subtitle: String
    var status: (text: String, kind: StatusPill.Kind)?
    var isLoading: Bool
    var onRefresh: () -> Void
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider().opacity(0.4)
            ScrollView {
                content
                    .padding(Theme.gutter)
            }
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(kind.tint.opacity(0.18))
                    .frame(width: 42, height: 42)
                Image(systemName: kind.symbol)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(kind.tint)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(kind.title)
                    .font(.system(size: 20, weight: .semibold))
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryText)
            }

            Spacer()

            if let status {
                StatusPill(text: status.text, kind: status.kind)
            }

            Button(action: onRefresh) {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 13, weight: .semibold))
            }
            .buttonStyle(.borderless)
            .disabled(isLoading)
            .opacity(isLoading ? 0.4 : 1)
            .help("Refresh")
        }
        .padding(.horizontal, Theme.gutter)
        .padding(.vertical, 16)
    }
}
