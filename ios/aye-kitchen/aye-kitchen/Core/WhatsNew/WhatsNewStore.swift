import Foundation
import KitchenDomain

struct WhatsNewItem: Decodable, Hashable, Identifiable {
    let icon: String
    let title: String
    let body: String
    var id: String { title }
}

struct WhatsNewEntry: Decodable, Hashable, Identifiable {
    let version: String
    let date: String
    let title: String
    let showOnUpdate: Bool
    let items: [WhatsNewItem]
    var id: String { version }

    /// La fecha del JSON ("2026-12-08") lista para mostrar.
    var displayDate: String? {
        let parser = DateFormatter()
        parser.locale = Locale(identifier: "en_US_POSIX")
        parser.dateFormat = "yyyy-MM-dd"
        guard let parsed = parser.date(from: date) else { return nil }
        return AppInfo.format(date: parsed)
    }
}

/// Novedades incluidas en la app (funcionan sin internet) y control de cuándo mostrarlas.
final class WhatsNewStore {
    static let shared = WhatsNewStore()
    private static let lastSeenKey = "whatsNew.lastSeenVersion"

    /// Más nueva primero. Si el archivo falla, queda vacío y no se rompe nada.
    let entries: [WhatsNewEntry]
    private let defaults: UserDefaults
    private let currentVersion: String

    init(
        entries: [WhatsNewEntry]? = nil,
        defaults: UserDefaults = .standard,
        currentVersion: String = AppConfigService.currentVersion.description
    ) {
        self.entries = entries ?? Self.loadBundled()
        self.defaults = defaults
        self.currentVersion = currentVersion
    }

    /// En inglés se usa `WhatsNew.en.json`; si falta o falla, el archivo en español.
    private static func loadBundled() -> [WhatsNewEntry] {
        if KitchenLocale.language == "en", let english = load(resource: "WhatsNew.en") {
            return english
        }
        return load(resource: "WhatsNew") ?? []
    }

    private static func load(resource: String) -> [WhatsNewEntry]? {
        guard let url = Bundle.main.url(forResource: resource, withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode([WhatsNewEntry].self, from: data)
    }

    var lastSeenVersion: String? { defaults.string(forKey: Self.lastSeenKey) }

    /// Entrada de la versión que está instalada, si trae novedades.
    var currentEntry: WhatsNewEntry? {
        entries.first { AppVersion($0.version)?.description == currentVersion }
    }

    /// Instalación nueva (sin versión vista y sin bienvenida hecha): se marca como vista sin mostrar nada.
    func prepareAtLaunch(welcomeSeen: Bool) {
        if lastSeenVersion == nil, !welcomeSeen {
            defaults.set(currentVersion, forKey: Self.lastSeenKey)
        }
    }

    /// Hay que mostrar la hoja al abrir: entrada para la versión actual con `showOnUpdate` y aún no vista.
    func shouldShowOnLaunch() -> Bool {
        guard let entry = currentEntry, entry.showOnUpdate else { return false }
        return lastSeenVersion != currentVersion
    }

    func markSeen() {
        defaults.set(currentVersion, forKey: Self.lastSeenKey)
    }
}
