import SwiftUI

@main
struct AyeKitchenApp: App {
    @State private var session = SessionStore()
    @AppStorage(AppTheme.storageKey) private var themeRaw = AppTheme.system.rawValue

    init() {
        KitchenTips.configure()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(session)
                .fontDesign(.rounded)
                .foregroundStyle(.inkPrimary)
                .onAppear { AppTheme.apply(AppTheme(storedValue: themeRaw), animated: false) }
                .onChange(of: themeRaw) { _, newValue in
                    AppTheme.apply(AppTheme(storedValue: newValue), animated: true)
                }
        }
    }
}
