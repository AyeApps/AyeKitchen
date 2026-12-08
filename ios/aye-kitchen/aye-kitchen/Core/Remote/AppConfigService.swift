import Foundation
import Observation
import KitchenDomain

/// Cliente de la configuración remota (docs/app-config-contract.md).
///
/// - Al crearse carga la copia guardada (sin red) para que los avisos salgan al abrir.
/// - `refresh()` pide la configuración nueva si hay dirección (`AppConfig.remoteConfigBaseURL`);
///   sin dirección no hace ninguna petición. Nunca bloquea el arranque ni muestra errores.
/// - Solo manda versión, build e idioma. Sin cabeceras personalizadas ni identificadores.
///
/// Pruebas sin servidor (solo DEBUG): `UserDefaults.standard.set(true, forKey: "debug.remoteFixture")`
/// hace que se cargue una configuración de ejemplo embebida (tarjetas, hoja y versión recomendada)
/// en lugar de pedirla a la red. Con `debug.remoteFixtureDisableFlags` también se apagan "location"
/// y "backup_upload". Se borran con `removeObject(forKey:)` o desde la consola del depurador.
@Observable
final class AppConfigService {
    static let shared = AppConfigService()

    /// Configuración vigente (la última verificada, de red o de la copia guardada).
    private(set) var config: RemoteConfig?
    /// Sube cada vez que cambia la configuración, para que las vistas reevalúen sus avisos.
    private(set) var revision = 0

    static let refreshInterval: TimeInterval = 15 * 60
    private static let lastAttemptKey = "remoteConfig.lastAttemptAt"
    private static let timeout: TimeInterval = 5

    private var didRefreshThisLaunch = false
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        #if DEBUG
        if defaults.bool(forKey: "debug.remoteFixture") {
            apply(Self.fixture(disableFlags: defaults.bool(forKey: "debug.remoteFixtureDisableFlags")), checkedAt: Date())
            return
        }
        #endif
        loadCached()
    }

    // MARK: - Versión e idioma

    static var currentVersion: AppVersion {
        let text = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.0"
        return AppVersion(text) ?? AppVersion("0.0")!
    }

    static var build: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "0"
    }

    /// "es" o "en" según el idioma del dispositivo.
    static var language: String {
        Locale.current.language.languageCode?.identifier == "en" ? "en" : "es"
    }

    // MARK: - Arranque

    /// Se llama al abrir la app. La copia guardada ya está cargada; aquí solo se refresca.
    func start() async {
        await refresh()
    }

    /// Pide la configuración nueva. Una vez por apertura y como máximo cada 15 minutos.
    func refresh() async {
        guard !didRefreshThisLaunch else { return }
        #if DEBUG
        if defaults.bool(forKey: "debug.remoteFixture") { return }
        #endif
        guard let base = AppConfig.remoteConfigBaseURL else { return }
        if let last = defaults.object(forKey: Self.lastAttemptKey) as? Date,
           Date().timeIntervalSince(last) < Self.refreshInterval { return }
        didRefreshThisLaunch = true
        defaults.set(Date(), forKey: Self.lastAttemptKey)

        do {
            try await fetch(base: base)
        } catch {
            // Sin conexión o error del servidor: se queda la copia guardada, sin avisar a la persona.
        }
    }

    // MARK: - Red

    private func fetch(base: URL) async throws {
        var comps = URLComponents(
            url: base.appendingPathComponent("v1/apps/\(AppConfig.remoteAppId)/config"),
            resolvingAgainstBaseURL: false)
        comps?.queryItems = [
            URLQueryItem(name: "v", value: Self.currentVersion.description),
            URLQueryItem(name: "b", value: Self.build),
            URLQueryItem(name: "lang", value: Self.language),
        ]
        guard let url = comps?.url else { return }

        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: Self.timeout)
        request.httpMethod = "GET"
        request.httpShouldHandleCookies = false
        if let etag = storedETag(), storedRaw() != nil {
            request.setValue(etag, forHTTPHeaderField: "If-None-Match")
        }

        let session = URLSession(configuration: .ephemeral)
        defer { session.finishTasksAndInvalidate() }
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { return }

        switch http.statusCode {
        case 304:
            if config != nil { markChecked() }
        case 200:
            if AppConfig.remotePublicKeys.isEmpty == false,
               ConfigSignature.verify(json: data, publicKeys: AppConfig.remotePublicKeys) == .invalid {
                return // firma inválida: se descarta todo y se queda la copia guardada
            }
            let decoded = try RemoteConfig.decode(from: data)
            guard decoded.appId == AppConfig.remoteAppId else { return }
            save(raw: data, etag: http.value(forHTTPHeaderField: "ETag"))
            apply(decoded, checkedAt: Date())
        default:
            return
        }
    }

    private func markChecked() {
        if let config { UpdateAvailability.shared.apply(config: config, checkedAt: Date()) }
    }

    // MARK: - Copia guardada

    private var rawURL: URL? {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appendingPathComponent("remote-config.json")
    }

    private var etagURL: URL? {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appendingPathComponent("remote-config.etag")
    }

    private func storedRaw() -> Data? {
        rawURL.flatMap { try? Data(contentsOf: $0) }
    }

    private func storedETag() -> String? {
        etagURL.flatMap { try? String(contentsOf: $0, encoding: .utf8) }
    }

    private func save(raw: Data, etag: String?) {
        if let rawURL { try? raw.write(to: rawURL, options: .atomic) }
        if let etagURL {
            if let etag { try? etag.write(to: etagURL, atomically: true, encoding: .utf8) }
            else { try? FileManager.default.removeItem(at: etagURL) }
        }
    }

    private func loadCached() {
        guard let raw = storedRaw() else { return }
        if !AppConfig.remotePublicKeys.isEmpty,
           ConfigSignature.verify(json: raw, publicKeys: AppConfig.remotePublicKeys) == .invalid { return }
        guard let decoded = try? RemoteConfig.decode(from: raw), decoded.appId == AppConfig.remoteAppId else { return }
        apply(decoded, checkedAt: nil)
    }

    private func apply(_ newConfig: RemoteConfig, checkedAt: Date?) {
        config = newConfig
        revision += 1
        UpdateAvailability.shared.apply(config: newConfig, checkedAt: checkedAt)
        MessageStore.shared.plan(config: newConfig)
    }

    // MARK: - Configuración de ejemplo (DEBUG)

    #if DEBUG
    static func fixture(disableFlags: Bool = false) -> RemoteConfig {
        RemoteConfig(
            appId: AppConfig.remoteAppId,
            generatedAt: Date(),
            latestVersion: "99.0.0",
            recommendedVersion: "99.0.0",
            minimumVersion: "1.0.0",
            storeUrl: "https://apps.apple.com/mx/app/ayekitchen-costos-y-pedidos/id6828682144",
            blocking: RemoteBlocking(
                enabled: false,
                title: ["es": "Actualiza AyeKitchen"],
                body: ["es": "Esta versión ya no se puede usar. Tus datos están a salvo."]),
            disabledFeatures: disableFlags ? ["location", "backup_upload"] : [],
            messages: [
                RemoteMessage(
                    id: "fixture-info",
                    type: .info,
                    title: ["es": "Novedades del mes"],
                    body: ["es": "Ahora puedes consultar tus costos más rápido desde Inicio."],
                    channels: RemoteChannels(card: true),
                    priority: 1,
                    frequency: RemoteFrequency(mode: .everyLaunch)),
                RemoteMessage(
                    id: "fixture-promo",
                    type: .promo,
                    title: ["es": "Prueba las cotizaciones"],
                    body: ["es": "Arma una cotización y mándala por WhatsApp en un minuto."],
                    cta: RemoteCTA(label: ["es": "Ver novedades"], kind: .route, value: "whats-new"),
                    channels: RemoteChannels(card: true, sheet: true),
                    priority: 2,
                    frequency: RemoteFrequency(mode: .everyLaunch)),
            ])
    }
    #endif
}
