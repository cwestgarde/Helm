import SwiftUI

struct EmailComposerPanel: View {
    var defaultFrom: String?
    var prefillTo: String
    var prefillSubject: String
    var prefillBody: String
    var onSend: (String, String, String, String) async throws -> Void

    @State private var fromAddress: String
    @State private var toAddress: String
    @State private var subject: String
    @State private var bodyText: String
    @State private var isSending = false
    @State private var message: String?
    @State private var sent = false

    init(defaultFrom: String?,
         prefillTo: String = "",
         prefillSubject: String = "",
         prefillBody: String = "",
         onSend: @escaping (String, String, String, String) async throws -> Void) {
        self.defaultFrom = defaultFrom
        self.prefillTo = prefillTo
        self.prefillSubject = prefillSubject
        self.prefillBody = prefillBody
        self.onSend = onSend
        _fromAddress = State(initialValue: defaultFrom ?? "")
        _toAddress = State(initialValue: prefillTo)
        _subject = State(initialValue: prefillSubject)
        _bodyText = State(initialValue: prefillBody)
    }

    var body: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                Label("SEND EMAIL", systemImage: "paperplane.fill")
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(0.6)
                    .foregroundStyle(Theme.secondaryText)

                field("From", text: $fromAddress)
                field("To", text: $toAddress)
                field("Subject", text: $subject)

                Text("Body")
                    .font(.caption)
                    .foregroundStyle(Theme.tertiaryText)
                TextEditor(text: $bodyText)
                    .font(.body)
                    .frame(minHeight: 100)
                    .scrollContentBackground(.hidden)
                    .padding(8)
                    .background(Color.black.opacity(0.15), in: RoundedRectangle(cornerRadius: 8))

                HStack {
                    Button(isSending ? "Sending…" : sent ? "Sent ✓" : "Send") { send() }
                        .buttonStyle(.borderedProminent)
                        .tint(ServiceKind.resend.tint)
                        .disabled(isSending || !canSend)

                    if let message {
                        Text(message)
                            .font(.caption)
                            .foregroundStyle(sent ? Color.positive : Color.negative)
                    }
                }
            }
        }
        .onChange(of: defaultFrom) { _, new in
            if fromAddress.isEmpty, let new { fromAddress = new }
        }
    }

    private var canSend: Bool {
        !fromAddress.trimmingCharacters(in: .whitespaces).isEmpty
            && !toAddress.trimmingCharacters(in: .whitespaces).isEmpty
            && !subject.trimmingCharacters(in: .whitespaces).isEmpty
            && !bodyText.trimmingCharacters(in: .whitespaces).isEmpty
    }

    private func field(_ title: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(Theme.tertiaryText)
            TextField(title, text: text)
                .textFieldStyle(.roundedBorder)
        }
    }

    private func send() {
        isSending = true
        message = nil
        sent = false
        let from = fromAddress.trimmingCharacters(in: .whitespaces)
        let to = toAddress.trimmingCharacters(in: .whitespaces)
        let subj = subject.trimmingCharacters(in: .whitespaces)
        let body = bodyText.trimmingCharacters(in: .whitespaces)
        Task {
            do {
                try await onSend(from, to, subj, body)
                sent = true
                message = "Delivered via Resend"
            } catch {
                message = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            }
            isSending = false
        }
    }
}
