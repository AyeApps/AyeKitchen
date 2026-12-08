import SwiftUI

@main
struct AyeKitchenApp: App {
    @State private var session = SessionStore()
    @AppStorage(AppTheme.storageKey) private var themeRaw = AppTheme.system.rawValue
    @Environment(\.scenePhase) private var scenePhase

    init() {
        KitchenTips.configure()
        NotificationService.shared.configure()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(session)
                .fontDesign(.rounded)
                .foregroundStyle(.inkPrimary)
                .onAppear {
                    AppTheme.apply(AppTheme(storedValue: themeRaw), animated: false)
                    NotificationService.shared.refreshNow()
                }
                .onChange(of: LocalStore.shared.state) { _, newState in
                    if newState == .ready { NotificationService.shared.refreshNow() }
                }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active || phase == .background {
                        NotificationService.shared.refreshNow()
                    }
                }
                .onChange(of: themeRaw) { _, newValue in
                    AppTheme.apply(AppTheme(storedValue: newValue), animated: true)
                }
        }
    }
}
