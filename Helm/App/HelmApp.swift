import SwiftUI

@main
struct HelmApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var store = CredentialStore()
    @State private var appModel = AppModel()
    @State private var actionLog = ActionLog()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(appModel)
                .environment(actionLog)
                .frame(minWidth: 1040, minHeight: 760)
                .background(WindowBackground())
                .onAppear {
                    // Keychain trust dialogs only appear after the window is on screen.
                    DispatchQueue.main.async { store.loadFromKeychain() }
                }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .background || phase == .inactive { store.saveAll() }
                }
        }
        .windowStyle(.hiddenTitleBar)
        .windowToolbarStyle(.unified(showsTitle: false))
        .defaultSize(width: 1240, height: 800)

        Settings {
            SettingsView()
                .environment(store)
                .environment(appModel)
                .environment(actionLog)
                .frame(width: 620, height: 560)
        }
    }
}
