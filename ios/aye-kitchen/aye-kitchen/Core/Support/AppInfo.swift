import Foundation
import KitchenDomain

/// Datos de la app para "Acerca de": versión, compilación y fechas de instalación y actualización.
enum AppInfo {
    private static let lastBuildKey = "appInfo.lastSeenBuild"
    private static let lastUpdatedKey = "appInfo.lastUpdatedAt"
    private static let firstSeenKey = "appInfo.firstSeenAt"

    static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.0"
    }

    static var build: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "0"
    }

    /// Fecha de creación de la carpeta Documents; si no se puede leer, la primera vez que se abrió con esta función.
    static func installDate(defaults: UserDefaults = .standard) -> Date? {
        if let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first,
           let values = try? documents.resourceValues(forKeys: [.creationDateKey]),
           let created = values.creationDate {
            return created
        }
        return defaults.object(forKey: firstSeenKey) as? Date
    }

    /// Fecha en que se cambió de compilación por última vez.
    static func lastUpdateDate(defaults: UserDefaults = .standard) -> Date? {
        defaults.object(forKey: lastUpdatedKey) as? Date
    }

    /// Se llama al arrancar: guarda la primera apertura y detecta si cambió la compilación.
    static func recordLaunch(defaults: UserDefaults = .standard, now: Date = Date()) {
        if defaults.object(forKey: firstSeenKey) == nil {
            defaults.set(now, forKey: firstSeenKey)
        }
        let current = build
        let last = defaults.string(forKey: lastBuildKey)
        if last == nil {
            // Primera vez con esta función: fecha del paquete de la app o, si falta, la de instalación.
            let bundleDate = (try? Bundle.main.bundleURL
                .resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
            let initial = bundleDate ?? installDate(defaults: defaults) ?? now
            defaults.set(initial, forKey: lastUpdatedKey)
            defaults.set(current, forKey: lastBuildKey)
        } else if last != current {
            defaults.set(now, forKey: lastUpdatedKey)
            defaults.set(current, forKey: lastBuildKey)
        }
    }

    /// "8 dic 2026" en español, con el formato del idioma actual.
    static func format(date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = KitchenLocale.locale
        formatter.setLocalizedDateFormatFromTemplate("d MMM y")
        return formatter.string(from: date)
    }

    /// Fecha y hora cortas en el formato del idioma actual.
    static func format(dateTime: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = KitchenLocale.locale
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: dateTime)
    }
}

extension DateFormatter {
    /// Fija el locale central y el formato: en español, el patrón exacto de siempre; en otro idioma,
    /// la plantilla, que el sistema ordena y puntúa según el locale.
    nonisolated func setKitchenFormat(spanishPattern: String, template: String) {
        locale = KitchenLocale.locale
        if KitchenLocale.language == "es" {
            dateFormat = spanishPattern
        } else {
            setLocalizedDateFormatFromTemplate(template)
        }
    }
}
