import SwiftUI

struct SettingsView: View {
    @Environment(CredentialStore.self) private var store
    @AppStorage(GoTimeSettings.recipientKey) private var goTimeRecipient = ""

    var body: some View {
        @Bindable var store = store
        VStack(spacing: 0) {
            if store.isKeychainLoaded && !store.hasAnyConfigured {
                keychainTrustBanner
            }
            TabView {
                supabaseTab(store).tabItem { Label("Supabase", systemImage: ServiceKind.supabase.symbol) }
                cloudflareTab(store).tabItem { Label("Cloudflare", systemImage: ServiceKind.cloudflare.symbol) }
                appStoreTab(store).tabItem { Label("App Store", systemImage: ServiceKind.appStore.symbol) }
                easTab(store).tabItem { Label("EAS", systemImage: ServiceKind.eas.symbol) }
                resendTab(store).tabItem { Label("Resend", systemImage: ServiceKind.resend.symbol) }
            }
        }
        .frame(minWidth: 600, minHeight: 520)
        .onAppear { store.loadFromKeychain() }
        .onDisappear { store.saveAll() }
    }

    private var keychainTrustBanner: some View {
        HStack(spacing: 12) {
            Image(systemName: "key.fill")
                .foregroundStyle(Color.warning)
            VStack(alignment: .leading, spacing: 2) {
                Text("Credentials didn't load.")
                    .font(.caption.weight(.semibold))
                Text(store.lastKeychainStatus ?? "Tap Retry — this uses the system security tool which actually shows the macOS prompt.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button("Retry") {
                DispatchQueue.main.async { store.retryKeychainLoad() }
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
        }
        .padding(12)
        .background(Color.warning.opacity(0.12))
    }

    private func supabaseTab(_ store: CredentialStore) -> some View {
        Form {
            Section {
                TextField("Project URL", text: Binding(get: { store.supabase.projectURL }, set: { store.supabase.projectURL = $0 }))
                    .textContentType(.URL)
                SecureField("Service Role Key", text: Binding(get: { store.supabase.serviceKey }, set: { store.supabase.serviceKey = $0 }))
                TextField("Project Ref (optional)", text: Binding(get: { store.supabase.projectRef }, set: { store.supabase.projectRef = $0 }))
                SecureField("Management Token (optional)", text: Binding(get: { store.supabase.managementToken }, set: { store.supabase.managementToken = $0 }))
                TextField("App Health URL (optional)", text: Binding(get: { store.supabase.healthCheckURL }, set: { store.supabase.healthCheckURL = $0 }))
                    .textContentType(.URL)
            } header: {
                Text("Supabase")
            } footer: {
                Text("Health URL is pinged on Overview (e.g. https://api.yourapp.com/health). Service role key powers user lookup.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section {
                TextField("Users table", text: Binding(get: { store.supabase.schema.profilesTable }, set: { store.supabase.schema.profilesTable = $0 }))
                TextField("Posts table", text: Binding(get: { store.supabase.schema.postsTable }, set: { store.supabase.schema.postsTable = $0 }))
                TextField("Likes table", text: Binding(get: { store.supabase.schema.likesTable }, set: { store.supabase.schema.likesTable = $0 }))
                TextField("Comments table", text: Binding(get: { store.supabase.schema.commentsTable }, set: { store.supabase.schema.commentsTable = $0 }))
                TextField("Favourites table", text: Binding(get: { store.supabase.schema.favouritesTable }, set: { store.supabase.schema.favouritesTable = $0 }))
                TextField("Follows table", text: Binding(get: { store.supabase.schema.followsTable }, set: { store.supabase.schema.followsTable = $0 }))
            } header: {
                Text("Activity tables (optional)")
            } footer: {
                Text("Auto-detects users, posts, likes, comments, favourites, follows. Override only if needed.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .padding()
    }

    private func cloudflareTab(_ store: CredentialStore) -> some View {
        Form {
            Section {
                SecureField("API Token", text: Binding(get: { store.cloudflare.apiToken }, set: { store.cloudflare.apiToken = $0 }))
                TextField("Account ID", text: Binding(get: { store.cloudflare.accountId }, set: { store.cloudflare.accountId = $0 }))
                TextField("Zone ID", text: Binding(get: { store.cloudflare.zoneId }, set: { store.cloudflare.zoneId = $0 }))
            } header: {
                Text("Cloudflare")
            } footer: {
                Text("Create a token with Zone → Analytics → Read. Account & Zone IDs are on the zone Overview page.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .padding()
    }

    private func appStoreTab(_ store: CredentialStore) -> some View {
        Form {
            Section {
                TextField("Issuer ID", text: Binding(get: { store.appStore.issuerId }, set: { store.appStore.issuerId = $0 }))
                TextField("Key ID", text: Binding(get: { store.appStore.keyId }, set: { store.appStore.keyId = $0 }))
                TextField("App Apple ID (optional)", text: Binding(get: { store.appStore.appAppleId }, set: { store.appStore.appAppleId = $0 }))
                VStack(alignment: .leading, spacing: 4) {
                    Text("Private Key (.p8 contents)").font(.caption).foregroundStyle(.secondary)
                    TextEditor(text: Binding(get: { store.appStore.privateKeyP8 }, set: { store.appStore.privateKeyP8 = $0 }))
                        .font(.system(.caption, design: .monospaced))
                        .frame(height: 120)
                        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(.separator))
                }
            } header: {
                Text("App Store Connect")
            } footer: {
                Text("Generate an API key in App Store Connect → Users and Access → Integrations. Paste the entire AuthKey_XXXX.p8 file contents.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .padding()
    }

    private func easTab(_ store: CredentialStore) -> some View {
        Form {
            Section {
                SecureField("Access Token", text: Binding(get: { store.eas.token }, set: { store.eas.token = $0 }))
                TextField("Account / Owner (optional)", text: Binding(get: { store.eas.accountName }, set: { store.eas.accountName = $0 }))
            } header: {
                Text("Expo / EAS")
            } footer: {
                Text("Create a token at expo.dev → Account Settings → Access Tokens.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .padding()
    }

    private func resendTab(_ store: CredentialStore) -> some View {
        Form {
            Section {
                SecureField("API Key", text: Binding(get: { store.resend.apiKey }, set: { store.resend.apiKey = $0 }))
            } header: {
                Text("Resend")
            } footer: {
                Text("Create an API key at resend.com → API Keys (read access is enough).")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section {
                TextField("Recipient email", text: $goTimeRecipient)
            } header: {
                Text("War Room · GO TIME")
            } footer: {
                Text("Where the GO TIME button sends its email.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .padding()
    }
}
