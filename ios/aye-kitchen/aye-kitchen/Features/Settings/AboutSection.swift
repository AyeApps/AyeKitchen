import SwiftUI
import KitchenDomain

/// Última sección de Ajustes: versión, compilación, fechas y estado de las actualizaciones.
struct AboutSection: View {
    /// Ancla para que una ruta pendiente ("about") pueda llegar hasta aquí.
    static let anchor = "about-section"

    var updates: UpdateAvailability = .shared
    var whatsNew: WhatsNewStore = .shared

    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var showingWhatsNew = false

    var body: some View {
        Section {
            row(String(localized: "Versión"), value: AppInfo.version)
                .id(Self.anchor)
            row(String(localized: "Compilación"), value: AppInfo.build)
            row(String(localized: "Instalada el"), value: AppInfo.installDate().map(AppInfo.format(date:)) ?? String(localized: "No disponible"))
            row(String(localized: "Última actualización"), value: AppInfo.lastUpdateDate().map(AppInfo.format(date:)) ?? String(localized: "No disponible"))
            updatesRow

            if !whatsNew.entries.isEmpty {
                Button {
                    showingWhatsNew = true
                } label: {
                    HStack {
                        Text("Novedades de esta versión")
                            .foregroundStyle(.inkPrimary)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.inkMuted)
                            .accessibilityHidden(true)
                    }
                }
                .accessibilityHint("Abre las novedades de la app")
            }

            if let url = URL(string: "https://ayeapps.com") {
                Link(destination: url) {
                    row("AyeApps", value: "ayeapps.com")
                }
                .accessibilityLabel("AyeApps, ayeapps.com")
                .accessibilityHint("Abre la página en Safari")
            }
        } header: {
            // Las hojas van en el encabezado (una sola vista estable). Sobre el Section se aplicarían a
            // cada fila y se pelean entre sí: la hoja se abría y se cerraba al instante.
            Text("Acerca de")
                .sheet(isPresented: $showingWhatsNew) {
                    WhatsNewView(entries: whatsNew.entries, closeTitle: String(localized: "Listo")) {
                        showingWhatsNew = false
                    }
                }
        } footer: {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                if let checked = updates.lastCheckedAt {
                    Text("Última revisión: \(AppInfo.format(dateTime: checked))")
                }
                Text("© 2026 AyeApps")
            }
        }
    }

    // MARK: Filas

    @ViewBuilder
    private var updatesRow: some View {
        switch updates.status {
        case .available(let version), .recommended(let version):
            newVersionRow(version.description)
        case .blockRequired:
            newVersionRow(updates.latestVersion?.description)
        case .upToDate:
            if updates.lastCheckedAt == nil {
                row(String(localized: "Actualizaciones"), value: String(localized: "No pudimos revisar ahora"))
            } else {
                labeled(String(localized: "Actualizaciones")) {
                    HStack(spacing: Spacing.xs) {
                        Image(systemName: "checkmark.circle")
                            .foregroundStyle(.inkMuted)
                            .accessibilityHidden(true)
                        Text("Estás al día")
                            .foregroundStyle(.inkMuted)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func newVersionRow(_ version: String?) -> some View {
        let text = version.map { String(localized: "Hay una versión nueva (\($0))") } ?? String(localized: "Hay una versión nueva")
        return VStack(alignment: .leading, spacing: Spacing.sm) {
            Text("Actualizaciones")
                .foregroundStyle(.inkPrimary)
            Text(text)
                .font(.subheadline)
                .foregroundStyle(.accentTextDeep)
                .fixedSize(horizontal: false, vertical: true)
            Button("Actualizar") {
                openURL(updates.updateURL)
            }
            .buttonStyle(.kitchenSecondary)
            .accessibilityHint("Abre la App Store")
        }
        .padding(.vertical, Spacing.xs)
    }

    private func row(_ title: String, value: String) -> some View {
        labeled(title) {
            Text(value)
                .foregroundStyle(.inkMuted)
                .multilineTextAlignment(.trailing)
        }
        .accessibilityElement(children: .combine)
    }

    /// Título y valor lado a lado; con letra grande, uno debajo del otro.
    private func labeled<Value: View>(_ title: String, @ViewBuilder value: () -> Value) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.xs))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Spacing.md))
        return layout {
            Text(title)
                .foregroundStyle(.inkPrimary)
            if !dynamicTypeSize.isAccessibilitySize { Spacer(minLength: Spacing.sm) }
            value()
                .font(.subheadline)
        }
    }
}

// MARK: - Previews

#if DEBUG
private enum AboutPreviewData {
    static func updates(_ kind: Kind) -> UpdateAvailability {
        let service = UpdateAvailability(defaults: UserDefaults(suiteName: "preview.about.\(kind)") ?? .standard)
        switch kind {
        case .upToDate:
            service.apply(config: RemoteConfig(appId: AppConfig.remoteAppId), checkedAt: Date())
        case .newVersion:
            service.apply(config: AppConfigService.fixture(), checkedAt: Date())
        case .noInfo:
            break
        }
        return service
    }

    enum Kind { case upToDate, newVersion, noInfo }
}

#Preview("Acerca de - Al día") {
    List { AboutSection(updates: AboutPreviewData.updates(.upToDate)) }
        .listStyle(.insetGrouped)
}

#Preview("Acerca de - Versión nueva, oscuro") {
    List { AboutSection(updates: AboutPreviewData.updates(.newVersion)) }
        .listStyle(.insetGrouped)
        .preferredColorScheme(.dark)
}

#Preview("Acerca de - Sin información, letra grande") {
    List { AboutSection(updates: AboutPreviewData.updates(.noInfo)) }
        .listStyle(.insetGrouped)
        .dynamicTypeSize(.accessibility3)
}
#endif
