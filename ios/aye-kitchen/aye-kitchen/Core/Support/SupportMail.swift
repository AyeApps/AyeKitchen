import Foundation
import KitchenDomain

/// Arma el correo a soporte con datos de diagnóstico. Solo números y versiones: nunca nombres ni contenido.
enum SupportMail {
    static let address = "soporte@ayeapps.com"
    static let subject = String(localized: "Soporte aye-kitchen")

    /// Datos de entorno que no salen de la app misma (se pasan desde la vista para poder probar el cuerpo).
    struct Environment {
        var themeChosen: String
        var themeEffective: String
        var textSize: String
        var signedIn: Bool
        var accountId: String?
    }

    static func url(data: KitchenData, environment: Environment, now: Date = Date()) -> URL? {
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = address
        components.queryItems = [
            URLQueryItem(name: "subject", value: subject),
            URLQueryItem(name: "body", value: body(data: data, environment: environment, now: now))
        ]
        // URLComponents deja el "+" sin codificar y algunos clientes lo leen como espacio.
        if let query = components.percentEncodedQuery {
            components.percentEncodedQuery = query.replacingOccurrences(of: "+", with: "%2B")
        }
        return components.url
    }

    static func body(data: KitchenData, environment: Environment, now: Date = Date()) -> String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        let locale = Locale.current
        let language = locale.language.languageCode?.identifier ?? "?"
        let region = locale.region?.identifier ?? "?"

        var lines = [
            String(localized: "Escribe tu problema arriba de esta línea."),
            "",
            String(localized: "----- Datos de diagnóstico -----"),
            "App: \(version) (\(build))",
            "iOS: \(ProcessInfoVersion.current)",
            String(localized: "Modelo: \(modelIdentifier())"),
            String(localized: "Idioma y región: \(language)_\(region)"),
            String(localized: "Tema elegido: \(environment.themeChosen)"),
            String(localized: "Tema efectivo: \(environment.themeEffective)"),
            String(localized: "Tamaño de texto: \(environment.textSize)"),
            String(localized: "Sesión abierta: \(environment.signedIn ? String(localized: "sí") : String(localized: "no"))"),
            String(localized: "Cuenta: \(environment.accountId ?? String(localized: "ninguna"))"),
            String(localized: "Ingredientes: \(String(data.ingredients.filter { $0.deletedAt == nil }.count))"),
            String(localized: "Marcas: \(String(data.presentations.filter { $0.deletedAt == nil }.count))"),
            String(localized: "Recetas: \(String(data.recipes.filter { $0.deletedAt == nil }.count))"),
            String(localized: "Pedidos: \(String(data.orders.filter { $0.deletedAt == nil }.count))"),
            String(localized: "Clientes: \(String(data.customers.filter { $0.deletedAt == nil }.count))"),
            String(localized: "Gastos: \(String(data.expenses.filter { $0.deletedAt == nil }.count))"),
            String(localized: "Esquema de datos: \(String(KitchenData.currentSchemaVersion))"),
            String(localized: "Generado: \(ISO8601DateFormatter().string(from: now))")
        ]
        lines.append("")
        return lines.joined(separator: "\n")
    }

    /// Identificador de modelo (por ejemplo iPhone16,2), tal como lo da `uname`.
    static func modelIdentifier() -> String {
        var system = utsname()
        uname(&system)
        return withUnsafeBytes(of: &system.machine) { buffer in
            let bytes = buffer.prefix { $0 != 0 }
            return String(decoding: bytes, as: UTF8.self)
        }
    }
}

private enum ProcessInfoVersion {
    static var current: String {
        let v = ProcessInfo.processInfo.operatingSystemVersion
        return "\(v.majorVersion).\(v.minorVersion).\(v.patchVersion)"
    }
}
