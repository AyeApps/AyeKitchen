import SwiftUI
import KitchenDomain

/// Ajustes > Notificaciones: qué recordatorios se programan en el teléfono (Bloque I69).
struct NotificationsSettingsView: View {
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @Bindable private var prefs: ReminderPreferencesStore
    private let service: NotificationService

    init(service: NotificationService = .shared, prefs: ReminderPreferencesStore = .shared) {
        self.service = service
        self.prefs = prefs
    }

    var body: some View {
        List {
            permissionSection
            remindersSection
            remoteSection
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Notificaciones")
        .navigationBarTitleDisplayMode(.inline)
        .task { await service.refreshPermission() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await service.refreshPermission() } }
        }
        .onChange(of: prefs.preferences) { _, _ in
            service.scheduleRefresh()
        }
    }

    // MARK: Permiso

    @ViewBuilder
    private var permissionSection: some View {
        switch service.permission {
        case .notDetermined:
            Section {
                Button {
                    Task { await service.requestAuthorization() }
                } label: {
                    Label("Activar notificaciones", systemImage: "bell.badge")
                        .foregroundStyle(.tint)
                }
            } footer: {
                Text("Te avisamos de tus entregas y de lo que te falta para tus pedidos.")
            }
        case .denied:
            Section {
                Text("Las notificaciones están apagadas en iOS")
                    .font(.subheadline)
                    .foregroundStyle(.inkPrimary)
                Button {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        openURL(url)
                    }
                } label: {
                    Label("Abrir Ajustes", systemImage: "gearshape")
                        .foregroundStyle(.tint)
                }
            }
        case .allowed:
            EmptyView()
        }
    }

    // MARK: Recordatorios

    private var remindersSection: some View {
        Section {
            Toggle("Entregas de pedidos", isOn: $prefs.deliveries)
            if prefs.deliveries {
                hourPicker(String(localized: "Hora del día de la entrega"), selection: $prefs.deliveryHour)
                Toggle("Aviso la víspera", isOn: $prefs.eveReminder)
                if prefs.eveReminder {
                    hourPicker(String(localized: "Hora del aviso de la víspera"), selection: $prefs.eveHour)
                }
            }
            Toggle("Faltantes de ingredientes para un pedido", isOn: $prefs.shortages)
            Toggle("Ingredientes bajo el mínimo (lunes 9:00 a.m.)", isOn: $prefs.lowStock)
            Toggle("Horas de silencio", isOn: $prefs.quietEnabled)
            if prefs.quietEnabled {
                hourPicker(String(localized: "Desde"), selection: $prefs.quietStartHour)
                hourPicker(String(localized: "Hasta"), selection: $prefs.quietEndHour)
            }
        } header: {
            Text("Recordatorios de pedidos")
        } footer: {
            Text("Los recordatorios se programan en tu teléfono con tus datos. No salen de aquí.")
        }
    }

    private func hourPicker(_ title: String, selection: Binding<Int>) -> some View {
        Picker(title, selection: selection) {
            ForEach(0..<24, id: \.self) { hour in
                Text(Self.hourLabel(hour)).tag(hour)
            }
        }
        .pickerStyle(.menu)
        .accessibilityLabel(title)
    }

    static func hourLabel(_ hour: Int) -> String {
        let twelve = hour % 12 == 0 ? 12 : hour % 12
        return hour < 12 ? String(localized: "\(twelve):00 a.m.") : String(localized: "\(twelve):00 p.m.")
    }

    // MARK: Avisos de AyeApps (aún no disponibles)

    private var remoteSection: some View {
        Section {
            remoteRow(String(localized: "Avisos importantes de AyeApps"))
            remoteRow(String(localized: "Novedades y promociones"))
            Text("Si lo activas, te enviaremos novedades y promociones de AyeApps. Puedes apagarlo cuando quieras.")
                .font(.footnote)
                .foregroundStyle(.inkMuted)
        } header: {
            Text("Avisos de AyeApps")
        }
    }

    private func remoteRow(_ title: String) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Toggle(title, isOn: .constant(false))
                .disabled(true)
            Text("Disponible pronto")
                .font(.footnote)
                .foregroundStyle(.inkMuted)
        }
        .accessibilityElement(children: .combine)
    }
}

#if DEBUG
#Preview("Sin decidir") {
    NavigationStack { NotificationsSettingsView(service: .preview(.notDetermined)) }
}

#Preview("Permitido") {
    NavigationStack { NotificationsSettingsView(service: .preview(.allowed)) }
}

#Preview("Negado") {
    NavigationStack { NotificationsSettingsView(service: .preview(.denied)) }
}

#Preview("Permitido - Accesibilidad") {
    NavigationStack { NotificationsSettingsView(service: .preview(.allowed)) }
        .dynamicTypeSize(.accessibility3)
}
#endif
