import SwiftUI
import KitchenDomain

/// Hoja que RootView puede presentar (nunca dos a la vez).
private enum RootSheet: Identifiable {
    case message(PlannedMessage)
    case update(AppVersion)
    case whatsNew(entries: [WhatsNewEntry], closeTitle: String)

    var id: String {
        switch self {
        case .whatsNew: "whats-new"
        case .message(let m): "message-\(m.id)"
        case .update(let v): "update-\(v.description)"
        }
    }
}

/// Decide entre entrar, la preparación de los datos locales, la app o el aviso de sin conexión.
struct RootView: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(OnboardingFlags.welcomeSeenKey) private var welcomeSeen = false
    /// Cuenta que ya terminó "Tu negocio" en esta sesión (para redibujar sin esperar a UserDefaults).
    @State private var setupFinishedFor: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openURL) private var openURL
    /// Hoja de avisos o de actualización que se ve ahora.
    @State private var activeSheet: RootSheet?
    /// Lo que ya se presentó en esta apertura (cada cosa una sola vez).
    @State private var presentedMessageIds: Set<String> = []
    @State private var didPresentUpdateNotice = false
    @State private var didPresentWhatsNew = false

    private var bootstrap: LocalBootstrap { .shared }

    var body: some View {
        Group {
            // Bloqueo por versión mínima: solo con el interruptor remoto encendido (hoy apagado).
            if UpdateAvailability.shared.status == .blockRequired {
                UpdateRequiredView(
                    title: UpdateAvailability.shared.blockingTitle,
                    message: UpdateAvailability.shared.blockingBody
                ) {
                    openURL(UpdateAvailability.shared.updateURL)
                }
            } else {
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
                    unavailable(title: String(localized: "No pudimos conectarnos"), message: message) {
                        Task { await session.start() }
                    }
                    .kitchenScreenTransition()
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // Entrar, preparar datos y abrir la app ya no cambian de golpe (usuario, 2026-11-18).
        .animation(Motion.animation(Motion.screen, reduceMotion: reduceMotion), value: screenKey)
        .background(.canvasBackground)
        .task {
            AppInfo.recordLaunch()
            WhatsNewStore.shared.prepareAtLaunch(welcomeSeen: welcomeSeen)
            evaluateSheet()
        }
        .task { await session.start() }
        .task { await AppConfigService.shared.start() }
        .sheet(item: $activeSheet) { sheet in
            switch sheet {
            case .message(let message):
                RemoteMessageSheet(
                    message: message,
                    onAction: { RemoteActions.perform(message, openURL: openURL) },
                    onClose: {
                        if message.dismissible { MessageStore.shared.markDismissed(message.id) }
                        activeSheet = nil
                    })
            case .whatsNew(let entries, let closeTitle):
                WhatsNewView(entries: entries, closeTitle: closeTitle) {
                    WhatsNewStore.shared.markSeen()
                    activeSheet = nil
                }
            case .update(let version):
                UpdateNoticeSheet(
                    version: version.description,
                    onUpdate: {
                        openURL(UpdateAvailability.shared.updateURL)
                        activeSheet = nil
                    },
                    onLater: { activeSheet = nil })
            }
        }
        .onChange(of: screenKey) { evaluateSheet() }
        .onChange(of: RemoteRoutes.shared.pending) { evaluateSheet() }
        .onChange(of: AppConfigService.shared.revision) { evaluateSheet() }
        .onChange(of: activeSheet == nil) { evaluateSheet() }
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
            unavailable(title: String(localized: "No pudimos preparar tus datos"), message: message) {
                if let me = session.me {
                    Task { await bootstrap.prepare(accountId: me.id) }
                }
            }
            .kitchenScreenTransition()
        }
    }

    /// Decide si toca presentar una hoja. Solo con la app a la vista y sin otra hoja abierta.
    /// Prioridad: aviso crítico, luego actualización, luego avisos. Cada una una vez por apertura.
    private func evaluateSheet() {
        guard activeSheet == nil, screenKey == "app",
              UpdateAvailability.shared.status != .blockRequired else { return }

        let planned = MessageStore.shared.sessionSheet
        if let message = planned, message.type == .critical, !presentedMessageIds.contains(message.id) {
            present(message)
            return
        }
        if !didPresentUpdateNotice, let version = UpdateAvailability.shared.versionToAnnounce() {
            didPresentUpdateNotice = true
            UpdateAvailability.shared.markAnnounced(version)
            activeSheet = .update(version)
            return
        }
        if RemoteRoutes.shared.pending == "whats-new" {
            _ = RemoteRoutes.shared.consume()
            let all = WhatsNewStore.shared.entries
            if !all.isEmpty {
                activeSheet = .whatsNew(entries: all, closeTitle: String(localized: "Listo"))
                return
            }
        }
        if !didPresentWhatsNew, WhatsNewStore.shared.shouldShowOnLaunch(),
           let entry = WhatsNewStore.shared.currentEntry {
            didPresentWhatsNew = true
            // Se marca como vista al presentarla: así cerrarla arrastrando no la repite al siguiente arranque.
            // Sigue disponible en Ajustes > Acerca de > Novedades de esta versión.
            WhatsNewStore.shared.markSeen()
            activeSheet = .whatsNew(entries: [entry], closeTitle: String(localized: "Entendido"))
            return
        }
        if let message = planned, !presentedMessageIds.contains(message.id) {
            present(message)
        }
    }

    private func present(_ message: PlannedMessage) {
        presentedMessageIds.insert(message.id)
        MessageStore.shared.markShown(message.id)
        activeSheet = .message(message)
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
