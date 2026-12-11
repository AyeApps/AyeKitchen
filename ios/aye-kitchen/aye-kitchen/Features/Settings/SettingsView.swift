import SwiftUI
import TipKit
import KitchenDomain

/// Pantalla de Cuenta y ajustes (Bloque I21).
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(SessionStore.self) private var session
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var model: SettingsModel
    @State private var showingSuppliers = false
    @State private var showingSignOutConfirmation = false
    @State private var showingTipsResetAlert = false
    @State private var showingNoMailAlert = false
    @AppStorage(AppTheme.storageKey) private var themeRaw = AppTheme.system.rawValue
    @Environment(\.openURL) private var openURL
    @Environment(\.colorScheme) private var colorScheme
    @State private var deletionModel = DataDeletionModel()
    @State private var showingEraseConfirmation = false
    @State private var showingEraseErrorAlert = false
    @State private var showingNotifications = false
    /// Ruta pendiente de un aviso ("notifications-settings" o "about"); se usa una sola vez al abrir.
    @State private var initialRoute: String?
    #if DEBUG
    @State private var showingCopiedToast = false
    #endif

    init(store: LocalStore = .shared, initialRoute: String? = nil) {
        self._model = State(initialValue: SettingsModel(store: store))
        self._initialRoute = State(initialValue: initialRoute)
    }

    init(model: SettingsModel, initialRoute: String? = nil) {
        self._model = State(initialValue: model)
        self._initialRoute = State(initialValue: initialRoute)
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
            List {
                accountSection
                generalSection
                appearanceSection
                helpSection
                signOutSection
                deleteAccountSection
                eraseDataSection
                AboutSection()
                #if DEBUG
                debugSection
                #endif
            }
            .listStyle(.insetGrouped)
            .task {
                guard let route = initialRoute else { return }
                initialRoute = nil
                switch route {
                case "notifications-settings":
                    showingNotifications = true
                case "about":
                    try? await Task.sleep(for: .milliseconds(300))
                    proxy.scrollTo(AboutSection.anchor, anchor: .top)
                default:
                    break
                }
            }
            }
            .navigationDestination(isPresented: $showingNotifications) {
                NotificationsSettingsView()
            }
            .navigationTitle("Ajustes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Listo") {
                        dismiss()
                    }
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.tint)
                }
            }
            .sheet(isPresented: $showingSuppliers) {
                SuppliersView(store: model.store)
            }
            .confirmationDialog(
                "¿Cerrar sesión?",
                isPresented: $showingSignOutConfirmation,
                titleVisibility: .visible
            ) {
                Button("Cerrar sesión", role: .destructive) {
                    Task {
                        await model.signOut(session: session)
                        dismiss()
                    }
                }
                Button("Cancelar", role: .cancel) {}
            } message: {
                Text("Tus datos se quedan en este teléfono. Si tienes cambios sin respaldar, se guardarán antes de salir.")
            }
            .alert(
                "No se pudieron borrar tus datos",
                isPresented: $showingEraseErrorAlert
            ) {
                Button("Aceptar", role: .cancel) {
                    deletionModel.errorMessage = nil
                }
            } message: {
                if let message = deletionModel.errorMessage {
                    Text(message)
                }
            }
        }
    }

    // MARK: - Secciones

    // 1. Tu cuenta
    private var accountSection: some View {
        Section("Tu cuenta") {
            if let me = session.me {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(me.name)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.inkPrimary)
                    Text(me.email)
                        .font(.subheadline)
                        .foregroundStyle(.inkMuted)
                }
                .padding(.vertical, Spacing.xs)
            } else {
                Text("Sin sesión activa")
                    .font(.subheadline)
                    .foregroundStyle(.inkMuted)
            }
        }
    }

    // 2. Respaldo, Tu negocio y Unidades propias
    private var generalSection: some View {
        Section {
            NavigationLink {
                BackupView()
            } label: {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        Text("Respaldo")
                            .foregroundStyle(.inkPrimary)
                        Text(model.backupSummaryText)
                            .font(.subheadline)
                            .foregroundStyle(model.isBackupWarning ? .warningText : .inkMuted)
                    }
                } else {
                    HStack(alignment: .center) {
                        Text("Respaldo")
                            .foregroundStyle(.inkPrimary)
                        Spacer()
                        Text(model.backupSummaryText)
                            .font(.subheadline)
                            .foregroundStyle(model.isBackupWarning ? .warningText : .inkMuted)
                    }
                }
            }
            .popoverTip(BackupTip(), arrowEdge: .bottom)

            NavigationLink {
                BusinessSettingsView(store: model.store)
            } label: {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        Text("Tu negocio")
                            .foregroundStyle(.inkPrimary)
                        Text(model.businessName)
                            .font(.subheadline)
                            .foregroundStyle(.inkMuted)
                    }
                } else {
                    HStack(alignment: .center) {
                        Text("Tu negocio")
                            .foregroundStyle(.inkPrimary)
                        Spacer()
                        Text(model.businessName)
                            .font(.subheadline)
                            .foregroundStyle(.inkMuted)
                    }
                }
            }

            NavigationLink {
                CustomUnitsView(store: model.store)
            } label: {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        Text("Unidades propias")
                            .foregroundStyle(.inkPrimary)
                        Text("\(model.customUnitsCount)")
                            .font(.subheadline)
                            .foregroundStyle(.inkMuted)
                    }
                } else {
                    HStack(alignment: .center) {
                        Text("Unidades propias")
                            .foregroundStyle(.inkPrimary)
                        Spacer()
                        Text("\(model.customUnitsCount)")
                            .font(.subheadline)
                            .foregroundStyle(.inkMuted)
                    }
                }
            }

            NavigationLink {
                NotificationsSettingsView()
            } label: {
                Label("Notificaciones", systemImage: "bell")
                    .foregroundStyle(.inkPrimary)
            }

            Button {
                showingSuppliers = true
            } label: {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        Label("Tus tiendas", systemImage: "storefront")
                            .foregroundStyle(.inkPrimary)
                        Text("\(model.suppliersCount)")
                            .font(.subheadline)
                            .foregroundStyle(.inkMuted)
                    }
                } else {
                    HStack(alignment: .center) {
                        Label("Tus tiendas", systemImage: "storefront")
                            .foregroundStyle(.inkPrimary)
                        Spacer()
                        Text("\(model.suppliersCount)")
                            .font(.subheadline)
                            .foregroundStyle(.inkMuted)
                    }
                }
            }
        }
    }

    // 3. Ayuda
    private var appearanceSection: some View {
        Section {
            if dynamicTypeSize.isAccessibilitySize {
                Picker("Tema", selection: $themeRaw) {
                    ForEach(AppTheme.allCases) { theme in
                        Text(theme.title).tag(theme.rawValue)
                    }
                }
                .pickerStyle(.menu)
                .accessibilityLabel("Tema de la app")
            } else {
                Picker("Tema", selection: $themeRaw) {
                    ForEach(AppTheme.allCases) { theme in
                        Text(theme.title).tag(theme.rawValue)
                    }
                }
                .pickerStyle(.segmented)
                .accessibilityLabel("Tema de la app")
            }
            Button {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    openURL(url)
                }
            } label: {
                HStack {
                    Label("Idioma", systemImage: "globe")
                        .foregroundStyle(.inkPrimary)
                    Spacer()
                    Text(verbatim: KitchenLocale.language == "en" ? "English" : "Español")
                        .foregroundStyle(.secondary)
                    Image(systemName: "arrow.up.forward")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityHint("Abre los ajustes del iPhone")
        } header: {
            Text("Apariencia")
        } footer: {
            Text("Se cambia en los ajustes del iPhone. Al volver, la app se abre en el idioma que elijas.")
        }
    }

    private var helpSection: some View {
        Section {
            Button {
                KitchenTips.requestResetOnNextLaunch()
                showingTipsResetAlert = true
            } label: {
                Text("Volver a ver los consejos")
                    .foregroundStyle(.inkPrimary)
            }
            .alert("Consejos", isPresented: $showingTipsResetAlert) {
                Button("Entendido", role: .cancel) {}
            } message: {
                Text("Los verás otra vez la próxima vez que abras la app.")
            }

            Button {
                contactSupport()
            } label: {
                Text("Contactar soporte")
                    .foregroundStyle(.inkPrimary)
            }
            .accessibilityLabel("Contactar soporte")
            .accessibilityHint("Abre un correo con datos de diagnóstico")
            .alert("No hay correo configurado", isPresented: $showingNoMailAlert) {
                Button("Copiar dirección") {
                    UIPasteboard.general.string = SupportMail.address
                }
                Button("Cerrar", role: .cancel) {}
            } message: {
                Text("Escríbenos a \(SupportMail.address)")
            }

            if let privacyURL = URL(string: privacyAddress) {
                Link(destination: privacyURL) {
                    HStack {
                        Text("Política de privacidad")
                            .foregroundStyle(.inkPrimary)
                        Spacer()
                        Image(systemName: "arrow.up.right")
                            .font(.footnote)
                            .foregroundStyle(.inkMuted)
                            .accessibilityHidden(true)
                    }
                }
                .accessibilityLabel("Política de privacidad")
                .accessibilityHint("Abre la página en Safari")
            }
        } header: {
            Text("Ayuda")
        } footer: {
            Text("Si algo no funciona, escríbenos y te ayudamos.")
        }
    }

    private var privacyAddress: String {
        KitchenLocale.language == "en"
            ? "https://ayeapps.com/en/kitchen/privacy"
            : "https://ayeapps.com/es/kitchen/privacy"
    }

    private func contactSupport() {
        let chosen = AppTheme(storedValue: themeRaw)
        let environment = SupportMail.Environment(
            themeChosen: chosen.title,
            themeEffective: colorScheme == .dark ? String(localized: "Oscuro") : String(localized: "Claro"),
            textSize: String(describing: dynamicTypeSize),
            signedIn: session.me != nil,
            accountId: session.me?.id
        )
        guard let url = SupportMail.url(data: model.store.data, environment: environment) else {
            showingNoMailAlert = true
            return
        }
        openURL(url) { accepted in
            if !accepted { showingNoMailAlert = true }
        }
    }

    // 4. Cerrar sesión
    private var signOutSection: some View {
        Section {
            Button(role: .destructive) {
                showingSignOutConfirmation = true
            } label: {
                if model.isSigningOut {
                    HStack(spacing: Spacing.sm) {
                        ProgressView()
                            .tint(.warningText)
                        Text("Cerrando sesión...")
                            .foregroundStyle(.warningText)
                    }
                } else {
                    Text("Cerrar sesión")
                        .foregroundStyle(.warningText)
                }
            }
            .disabled(model.isSigningOut)
        }
    }

    // 5. Eliminar mi cuenta Aye
    private var deleteAccountSection: some View {
        Section {
            NavigationLink {
                DeleteAccountView()
            } label: {
                Text("Eliminar mi cuenta Aye")
                    .foregroundStyle(.warningText)
            }
        }
    }

    // 6. Borrar mis datos de AyeKitchen
    private var eraseDataSection: some View {
        Section {
            Button(role: .destructive) {
                showingEraseConfirmation = true
            } label: {
                if deletionModel.isWorking {
                    HStack(spacing: Spacing.sm) {
                        ProgressView()
                            .tint(.warningText)
                        Text("Borrando datos...")
                            .foregroundStyle(.warningText)
                    }
                } else {
                    Text("Borrar mis datos de AyeKitchen")
                        .foregroundStyle(.warningText)
                }
            }
            .disabled(deletionModel.isWorking)
            .confirmationDialog(
                "¿Borrar tus datos de AyeKitchen?",
                isPresented: $showingEraseConfirmation,
                titleVisibility: .visible
            ) {
                Button("Borrar todo", role: .destructive) {
                    guard let accountId = session.me?.id else { return }
                    Task {
                        let success = await deletionModel.eraseKitchenData(accountId: accountId)
                        if success {
                            dismiss()
                        } else {
                            showingEraseErrorAlert = true
                        }
                    }
                }
                Button("Cancelar", role: .cancel) {}
            } message: {
                Text("Se borran de este teléfono y de tus respaldos: ingredientes, recetas, pedidos, clientes, gastos y fotos. Tu cuenta Aye se queda. No se puede deshacer.")
            }
        } footer: {
            Text("Tu cuenta Aye se queda; solo se vacía AyeKitchen.")
        }
    }

    // 4. Sección de desarrollo (DEBUG)
    #if DEBUG
    private var debugSection: some View {
        Section("Desarrollo") {
            Button {
                model.copySessionForScripts()
                showingCopiedToast = true
            } label: {
                Label("Copiar sesión (DEBUG)", systemImage: "doc.on.clipboard")
                    .foregroundStyle(.tint)
            }
            .alert("Sesión copiada", isPresented: $showingCopiedToast) {
                Button("Aceptar", role: .cancel) {}
            } message: {
                Text("Los tokens se copiaron al portapapeles universal.")
            }
        }
    }
    #endif
}

// MARK: - Previews

#if DEBUG
#Preview("Ajustes - Normal") {
    SettingsView(model: .preview())
        .environment(SessionStore())
}

#Preview("Ajustes - Con cambios sin respaldar") {
    SettingsView(model: .preview(hasUnbackedChanges: true))
        .environment(SessionStore())
}

#Preview("Ajustes - Accesibilidad") {
    SettingsView(model: .preview())
        .environment(SessionStore())
        .dynamicTypeSize(.accessibility3)
}
#endif
