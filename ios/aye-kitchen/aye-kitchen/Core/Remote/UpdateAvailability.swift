import Foundation
import Observation
import KitchenDomain

/// Estado de actualización de la app frente a lo que publica la configuración remota.
@Observable
final class UpdateAvailability {
    static let shared = UpdateAvailability()

    /// Días mínimos entre un aviso de "hay una versión nueva" y el siguiente para la misma versión.
    static let noticeIntervalDays = 3
    private static let noticedKey = "remoteUpdate.noticedAt"

    private(set) var status: UpdateStatus = .upToDate
    private(set) var latestVersion: AppVersion?
    /// Dirección de la App Store de la configuración, ya validada con la lista blanca.
    private(set) var storeURL: URL?
    /// Texto de bloqueo (solo se usa si el bloqueo está encendido).
    private(set) var blockingTitle: String?
    private(set) var blockingBody: String?
    /// Fecha de la última consulta exitosa al servicio de configuración.
    private(set) var lastCheckedAt: Date?

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// Dirección a abrir para actualizar: la de la configuración o, si falta, la de respaldo.
    var updateURL: URL { storeURL ?? AppConfig.appStoreFallbackURL }

    func apply(config: RemoteConfig, checkedAt: Date?) {
        let current = AppConfigService.currentVersion
        status = AppVersion.updateStatus(
            current: current,
            latest: config.latestVersion.flatMap { AppVersion($0) },
            recommended: config.recommendedVersion.flatMap { AppVersion($0) },
            minimum: config.minimumVersion.flatMap { AppVersion($0) },
            blockingEnabled: config.blocking.enabled)
        latestVersion = config.latestVersion.flatMap { AppVersion($0) }
        if let text = config.storeUrl, ContentSafety.isAllowedURL(text), let url = URL(string: text) {
            storeURL = url
        } else {
            storeURL = nil
        }
        let language = AppConfigService.language
        blockingTitle = config.blocking.title.resolved(language: language)
        blockingBody = config.blocking.body.resolved(language: language)
        if let checkedAt { lastCheckedAt = checkedAt }
    }

    /// La versión de la que hay que avisar ahora (disponible o recomendada), si no se avisó hace poco.
    func versionToAnnounce(now: Date = Date()) -> AppVersion? {
        let version: AppVersion
        switch status {
        case .available(let v), .recommended(let v): version = v
        case .upToDate, .blockRequired: return nil
        }
        guard let last = noticedAt()[version.description] else { return version }
        let elapsed = now.timeIntervalSince(last)
        return elapsed >= TimeInterval(Self.noticeIntervalDays) * 86_400 ? version : nil
    }

    func markAnnounced(_ version: AppVersion, now: Date = Date()) {
        var map = noticedAt()
        map[version.description] = now
        if let data = try? JSONEncoder().encode(map) {
            defaults.set(data, forKey: Self.noticedKey)
        }
    }

    private func noticedAt() -> [String: Date] {
        guard let data = defaults.data(forKey: Self.noticedKey),
              let map = try? JSONDecoder().decode([String: Date].self, from: data) else { return [:] }
        return map
    }
}
