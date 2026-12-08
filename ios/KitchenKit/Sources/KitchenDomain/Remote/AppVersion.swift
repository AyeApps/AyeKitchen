import Foundation

/// Versión de la app ("2.2.0"). Acepta de 2 a 4 números separados por punto; los que faltan valen 0.
public struct AppVersion: Comparable, Hashable, Sendable, CustomStringConvertible {
    /// Siempre 4 componentes (relleno con ceros).
    public let components: [Int]

    public init?(_ text: String) {
        let parts = text.trimmingCharacters(in: .whitespaces).split(separator: ".", omittingEmptySubsequences: false)
        guard (2...4).contains(parts.count) else { return nil }
        var numbers: [Int] = []
        for part in parts {
            guard !part.isEmpty, part.allSatisfy({ $0.isASCII && $0.isNumber }), let n = Int(part) else { return nil }
            numbers.append(n)
        }
        while numbers.count < 4 { numbers.append(0) }
        self.components = numbers
    }

    public var description: String {
        var parts = components
        while parts.count > 3, parts.last == 0 { parts.removeLast() }
        return parts.map(String.init).joined(separator: ".")
    }

    public static func < (lhs: AppVersion, rhs: AppVersion) -> Bool {
        lhs.components.lexicographicallyPrecedes(rhs.components)
    }
}

/// Estado de actualización de la app frente a lo que publica la configuración remota.
public enum UpdateStatus: Sendable, Hashable {
    case upToDate
    case available(AppVersion)
    case recommended(AppVersion)
    case blockRequired
}

extension AppVersion {
    /// Prioridad: bloqueo (solo con `blockingEnabled`), recomendada, disponible, al día.
    public static func updateStatus(
        current: AppVersion,
        latest: AppVersion?,
        recommended: AppVersion?,
        minimum: AppVersion?,
        blockingEnabled: Bool
    ) -> UpdateStatus {
        if blockingEnabled, let minimum, current < minimum { return .blockRequired }
        if let recommended, current < recommended { return .recommended(recommended) }
        if let latest, current < latest { return .available(latest) }
        return .upToDate
    }
}
