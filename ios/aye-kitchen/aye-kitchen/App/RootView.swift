import SwiftUI

/// Decide entre entrar, la preparación de los datos locales, la app o el aviso de sin conexión.
struct RootView: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(OnboardingFlags.welcomeSeenKey) private var welcomeSeen = false
    /// Cuenta que ya terminó "Tu negocio" en esta sesión (para redibujar sin esperar a UserDefaults).
    @State private var setupFinishedFor: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var bootstrap: LocalBootstrap { .shared }

    var body: some View {
        Group {
            switch session.state {
            case .checking:
                ProgressView()
                    .controlSize(.large)
                    .kitchenScreenTransition()
            case .signedOut:
                if welcomeSeen {
                    LoginView()
                        .kitchenScreenTransition()
                } else {
                    WelcomeView { welcomeSeen = true }
                        .kitchenScreenTransition()
                }
            case .signedIn(let me):
                if welcomeSeen {
                    localContent
                        .id(AppReset.shared.generation)
                        .task(id: me.id) {
                            await bootstrap.prepare(accountId: me.id)
                        }
                } else {
                    // Solo pasa tras "Borrar mis datos": la app arranca de cero con sesión abierta.
                    WelcomeView { welcomeSeen = true }
                        .kitchenScreenTransition()
                }
            case .unavailable(let message):
                unavailable(title: "No pudimos conectarnos", message: message) {
                    Task { await session.start() }
                }
                .kitchenScreenTransition()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // Entrar, preparar datos y abrir la app ya no cambian de golpe (usuario, 2026-11-18).
        .animation(Motion.animation(Motion.screen, reduceMotion: reduceMotion), value: screenKey)
        .background(.canvasBackground)
        .task { await session.start() }
        .onChange(of: session.state) { _, newState in
            if case .signedOut = newState {
                LocalStore.shared.close()
                bootstrap.reset()
            }
        }
        .onChange(of: AppReset.shared.generation) {
            setupFinishedFor = nil
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background {
                BackupScheduler.shared.appDidEnterBackground()
            }
        }
    }

    @ViewBuilder
    private var localContent: some View {
        switch bootstrap.state {
        case .ready:
            if let me = session.me, needsBusinessSetup(accountId: me.id) {
                BusinessSetupView(store: .shared) {
                    OnboardingFlags.markBusinessSetupDone(accountId: me.id)
                    setupFinishedFor = me.id
                }
                .kitchenScreenTransition()
            } else {
                MainTabView()
                    .kitchenScreenTransition()
                    .onAppear {
                        // Una cuenta que llega con datos no ve "Tu negocio" nunca.
                        if let me = session.me {
                            OnboardingFlags.markBusinessSetupDone(accountId: me.id)
                        }
                    }
            }
        case .idle, .downloading:
            VStack(spacing: Spacing.lg) {
                ProgressView()
                    .controlSize(.large)
                Text("Preparando tus datos…")
                    .font(.headline)
                    .foregroundStyle(.inkPrimary)
                Text("La primera vez traemos todo a tu teléfono. Después funciona sin internet.")
                    .font(.subheadline)
                    .foregroundStyle(.inkMuted)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, Spacing.xxl)
            .kitchenScreenTransition()
        case .failed(let message):
            unavailable(title: "No pudimos preparar tus datos", message: message) {
                if let me = session.me {
                    Task { await bootstrap.prepare(accountId: me.id) }
                }
            }
            .kitchenScreenTransition()
        }
    }

    /// Qué pantalla completa se ve. Solo cambia cuando cambia la pantalla (no con cada dato de la cuenta),
    /// así la animación de `body` corre al entrar, al terminar de preparar los datos o al salir.
    private var screenKey: String {
        switch session.state {
        case .checking:
            return "checking"
        case .signedOut:
            return welcomeSeen ? "login" : "welcome"
        case .signedIn(let me):
            guard welcomeSeen else { return "welcome" }
            switch bootstrap.state {
            case .ready:
                return needsBusinessSetup(accountId: me.id) ? "setup" : "app"
            case .idle, .downloading:
                return "preparing"
            case .failed:
                return "failed"
            }
        case .unavailable:
            return "unavailable"
        }
    }

    /// Primero la marca (no lee los datos, así no se redibuja con cada cambio) y luego si la cuenta llega vacía.
    private func needsBusinessSetup(accountId: String) -> Bool {
        guard setupFinishedFor != accountId,
              !OnboardingFlags.isBusinessSetupDone(accountId: accountId) else { return false }
        return OnboardingFlags.looksNew(LocalStore.shared.data)
    }

    private func unavailable(title: String, message: String, retry: @escaping () -> Void) -> some View {
        ContentUnavailableView {
            Label(title, systemImage: "wifi.exclamationmark")
        } description: {
            Text(message)
        } actions: {
            Button("Intentar de nuevo", action: retry)
                .buttonStyle(.kitchenPrimary)
                .padding(.horizontal, Spacing.xxl)
        }
    }
}
