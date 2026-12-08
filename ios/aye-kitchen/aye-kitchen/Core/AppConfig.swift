import Foundation

nonisolated enum AppConfig {
//    #if DEBUG
//    static let apiBaseURL = URL(string: "http://localhost:8006/api/v1")!
//    static let authBaseURL = URL(string: "http://localhost:8000/api/v1/auth")!
//    #else
    static let apiBaseURL = URL(string: "https://api-aykchn.ayeapps.com/api/v1")!
    static let authBaseURL = URL(string: "https://api-auth.ayeapps.com/api/v1/auth")!
//    #endif

    /// `app_client` que aye-auth usa para dar acceso a esta app (`apps_access.kitchen`).
    static let appClient = "kitchen"

    // MARK: - Configuración remota (docs/app-config-contract.md)

    /// Dirección base del servicio de configuración (por ejemplo `https://config.ayeapps.com`).
    /// Nula mientras el servidor no exista: con nula, `AppConfigService` no hace ninguna petición.
    static let remoteConfigBaseURL: URL? = nil

    /// Identificador de esta app en el servicio de configuración.
    static let remoteAppId = "kitchen"

    /// Llaves públicas Ed25519 (32 bytes crudos) por `key_id` para verificar la firma de la configuración.
    /// Vacío por ahora: sin llaves la firma no se verifica.
    static let remotePublicKeys: [String: Data] = [:]

    /// Página de la App Store que se abre cuando la configuración no trae `store_url` válida.
    static let appStoreFallbackURL = URL(string: "https://apps.apple.com/mx/app/ayekitchen-costos-y-pedidos/id6828682144")!
}
