import Foundation
import CryptoKit

// MARK: - Tipos del contrato docs/app-config-contract.md

/// Texto por idioma. Si falta el idioma pedido se usa `es`, y si tampoco hay, cualquier otro.
public typealias LocalizedText = [String: String]

extension Dictionary where Key == String, Value == String {
    public func resolved(language: String) -> String? {
        if let v = self[language.lowercased()], !v.isEmpty { return v }
        if let v = self["es"], !v.isEmpty { return v }
        return self.sorted { $0.key < $1.key }.first { !$0.value.isEmpty }?.value
    }
}

/// Tipo de aviso. Abierto para tolerar tipos futuros.
public struct RemoteMessageType: RawRepresentable, Codable, Sendable, Hashable {
    public let rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
    public static let info = RemoteMessageType(rawValue: "info")
    public static let promo = RemoteMessageType(rawValue: "promo")
    public static let update = RemoteMessageType(rawValue: "update")
    public static let maintenance = RemoteMessageType(rawValue: "maintenance")
    public static let critical = RemoteMessageType(rawValue: "critical")
}

/// Tipo de destino del botón. Abierto.
public struct RemoteCTAKind: RawRepresentable, Codable, Sendable, Hashable {
    public let rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
    public static let url = RemoteCTAKind(rawValue: "url")
    public static let store = RemoteCTAKind(rawValue: "store")
    public static let route = RemoteCTAKind(rawValue: "route")
}

public struct RemoteCTA: Codable, Sendable, Hashable {
    public var label: LocalizedText
    public var kind: RemoteCTAKind
    public var value: String?

    public init(label: LocalizedText, kind: RemoteCTAKind, value: String? = nil) {
        self.label = label
        self.kind = kind
        self.value = value
    }
}

public struct RemoteChannels: Codable, Sendable, Hashable {
    public var card: Bool
    public var sheet: Bool
    public var push: Bool

    public init(card: Bool = false, sheet: Bool = false, push: Bool = false) {
        self.card = card
        self.sheet = sheet
        self.push = push
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        card = try c.decodeIfPresent(Bool.self, forKey: .card) ?? false
        sheet = try c.decodeIfPresent(Bool.self, forKey: .sheet) ?? false
        push = try c.decodeIfPresent(Bool.self, forKey: .push) ?? false
    }

    private enum Keys: String, CodingKey { case card, sheet, push }
}

public struct RemoteFrequency: Codable, Sendable, Hashable {
    public enum Mode: String, Codable, Sendable, Hashable {
        case once
        case everyDays = "every_days"
        case everyLaunch = "every_launch"
    }

    public var mode: Mode
    public var days: Int?

    public init(mode: Mode, days: Int? = nil) {
        self.mode = mode
        self.days = days
    }
}

public struct RemoteMessage: Codable, Sendable, Hashable, Identifiable {
    public var id: String
    public var type: RemoteMessageType
    public var title: LocalizedText
    public var body: LocalizedText
    public var cta: RemoteCTA?
    public var channels: RemoteChannels
    public var startsAt: Date?
    public var endsAt: Date?
    public var minAppVersion: String?
    public var maxAppVersion: String?
    public var languages: [String]
    public var priority: Int
    public var dismissible: Bool
    public var frequency: RemoteFrequency

    public init(
        id: String, type: RemoteMessageType = .info, title: LocalizedText, body: LocalizedText = [:],
        cta: RemoteCTA? = nil, channels: RemoteChannels = RemoteChannels(card: true),
        startsAt: Date? = nil, endsAt: Date? = nil, minAppVersion: String? = nil, maxAppVersion: String? = nil,
        languages: [String] = [], priority: Int = 0, dismissible: Bool = true,
        frequency: RemoteFrequency = RemoteFrequency(mode: .once)
    ) {
        self.id = id
        self.type = type
        self.title = title
        self.body = body
        self.cta = cta
        self.channels = channels
        self.startsAt = startsAt
        self.endsAt = endsAt
        self.minAppVersion = minAppVersion
        self.maxAppVersion = maxAppVersion
        self.languages = languages
        self.priority = priority
        self.dismissible = dismissible
        self.frequency = frequency
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        id = try c.decode(String.self, forKey: .id)
        type = try c.decodeIfPresent(RemoteMessageType.self, forKey: .type) ?? .info
        title = try c.decodeIfPresent(LocalizedText.self, forKey: .title) ?? [:]
        body = try c.decodeIfPresent(LocalizedText.self, forKey: .body) ?? [:]
        cta = try c.decodeIfPresent(RemoteCTA.self, forKey: .cta)
        channels = try c.decodeIfPresent(RemoteChannels.self, forKey: .channels) ?? RemoteChannels()
        startsAt = try c.decodeIfPresent(Date.self, forKey: .startsAt)
        endsAt = try c.decodeIfPresent(Date.self, forKey: .endsAt)
        minAppVersion = try c.decodeIfPresent(String.self, forKey: .minAppVersion)
        maxAppVersion = try c.decodeIfPresent(String.self, forKey: .maxAppVersion)
        languages = try c.decodeIfPresent([String].self, forKey: .languages) ?? []
        priority = try c.decodeIfPresent(Int.self, forKey: .priority) ?? 0
        dismissible = try c.decodeIfPresent(Bool.self, forKey: .dismissible) ?? true
        frequency = try c.decodeIfPresent(RemoteFrequency.self, forKey: .frequency) ?? RemoteFrequency(mode: .once)
    }

    private enum Keys: String, CodingKey {
        case id, type, title, body, cta, channels, startsAt, endsAt, minAppVersion, maxAppVersion
        case languages, priority, dismissible, frequency
    }
}

public struct RemoteBlocking: Codable, Sendable, Hashable {
    public var enabled: Bool
    public var title: LocalizedText
    public var body: LocalizedText

    public init(enabled: Bool = false, title: LocalizedText = [:], body: LocalizedText = [:]) {
        self.enabled = enabled
        self.title = title
        self.body = body
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? false
        title = try c.decodeIfPresent(LocalizedText.self, forKey: .title) ?? [:]
        body = try c.decodeIfPresent(LocalizedText.self, forKey: .body) ?? [:]
    }

    private enum Keys: String, CodingKey { case enabled, title, body }
}

public struct RemoteSignature: Codable, Sendable, Hashable {
    public var alg: String
    public var keyId: String
    public var value: String

    public init(alg: String, keyId: String, value: String) {
        self.alg = alg
        self.keyId = keyId
        self.value = value
    }
}

public struct RemoteConfig: Codable, Sendable, Hashable {
    public var schema: Int
    public var appId: String
    public var generatedAt: Date?
    public var latestVersion: String?
    public var recommendedVersion: String?
    public var minimumVersion: String?
    public var storeUrl: String?
    public var blocking: RemoteBlocking
    public var disabledFeatures: [String]
    /// Solo los avisos válidos (ya saneados); los mal formados se descartan al decodificar.
    public var messages: [RemoteMessage]
    public var signature: RemoteSignature?

    public init(
        schema: Int = 1, appId: String, generatedAt: Date? = nil, latestVersion: String? = nil,
        recommendedVersion: String? = nil, minimumVersion: String? = nil, storeUrl: String? = nil,
        blocking: RemoteBlocking = RemoteBlocking(), disabledFeatures: [String] = [],
        messages: [RemoteMessage] = [], signature: RemoteSignature? = nil
    ) {
        self.schema = schema
        self.appId = appId
        self.generatedAt = generatedAt
        self.latestVersion = latestVersion
        self.recommendedVersion = recommendedVersion
        self.minimumVersion = minimumVersion
        self.storeUrl = storeUrl
        self.blocking = blocking
        self.disabledFeatures = disabledFeatures
        self.messages = messages
        self.signature = signature
    }

    private struct Lossy<T: Decodable>: Decodable {
        let value: T?
        init(from decoder: Decoder) throws {
            value = try? T(from: decoder)
        }
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        schema = try c.decodeIfPresent(Int.self, forKey: .schema) ?? 1
        appId = try c.decode(String.self, forKey: .appId)
        generatedAt = try? c.decodeIfPresent(Date.self, forKey: .generatedAt)
        latestVersion = try c.decodeIfPresent(String.self, forKey: .latestVersion)
        recommendedVersion = try c.decodeIfPresent(String.self, forKey: .recommendedVersion)
        minimumVersion = try c.decodeIfPresent(String.self, forKey: .minimumVersion)
        storeUrl = try c.decodeIfPresent(String.self, forKey: .storeUrl)
        blocking = (try? c.decodeIfPresent(RemoteBlocking.self, forKey: .blocking)) ?? RemoteBlocking()
        disabledFeatures = (try? c.decodeIfPresent([String].self, forKey: .disabledFeatures)) ?? []
        let raw = (try? c.decodeIfPresent([Lossy<RemoteMessage>].self, forKey: .messages)) ?? []
        messages = raw.compactMap { $0.value?.sanitized() }
        signature = try? c.decodeIfPresent(RemoteSignature.self, forKey: .signature)
    }

    private enum Keys: String, CodingKey {
        case schema, appId, generatedAt, latestVersion, recommendedVersion, minimumVersion, storeUrl
        case blocking, disabledFeatures, messages, signature
    }

    /// Decodificador del contrato: snake_case y fechas ISO 8601 (con o sin fracciones). Ignora campos desconocidos.
    public static func decode(from data: Data) throws -> RemoteConfig {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        decoder.dateDecodingStrategy = .custom { dec in
            let text = try dec.singleValueContainer().decode(String.self)
            guard let date = RemoteConfig.parseDate(text) else {
                throw DecodingError.dataCorrupted(.init(codingPath: dec.codingPath, debugDescription: "Fecha inválida"))
            }
            return date
        }
        return try decoder.decode(RemoteConfig.self, from: data)
    }

    static func parseDate(_ text: String) -> Date? {
        let plain = ISO8601DateFormatter()
        plain.formatOptions = [.withInternetDateTime]
        if let d = plain.date(from: text) { return d }
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return fractional.date(from: text)
    }

    public func isFeatureDisabled(_ flag: String) -> Bool { disabledFeatures.contains(flag) }
}

// MARK: - Seguridad de contenido

public enum ContentSafety {
    public static let allowedHosts: Set<String> = [
        "ayeapps.com", "www.ayeapps.com", "apps.apple.com", "itunes.apple.com",
        "config.ayeapps.com", "console.ayeapps.com",
    ]
    public static let allowedRoutes: Set<String> = ["whats-new", "notifications-settings", "about"]
    public static let maxTitleLength = 80
    public static let maxBodyLength = 400

    /// Solo https hacia hosts de la lista blanca, sin usuario, contraseña ni puerto.
    public static func isAllowedURL(_ text: String) -> Bool {
        guard let comps = URLComponents(string: text),
              comps.scheme?.lowercased() == "https",
              comps.user == nil, comps.password == nil, comps.port == nil,
              let host = comps.host?.lowercased() else { return false }
        return allowedHosts.contains(host)
    }

    public static func isAllowedRoute(_ value: String) -> Bool { allowedRoutes.contains(value) }

    /// Quita caracteres de control (saltos y tabuladores pasan a espacio), recorta espacios y corta a `maxLength`.
    public static func clean(_ text: String, maxLength: Int) -> String {
        var scalars = String.UnicodeScalarView()
        for s in text.unicodeScalars {
            if s == "\n" || s == "\r" || s == "\t" {
                scalars.append(" ")
            } else if s.properties.generalCategory != .control {
                scalars.append(s)
            }
        }
        let trimmed = String(scalars).trimmingCharacters(in: .whitespacesAndNewlines)
        return String(trimmed.prefix(maxLength)).trimmingCharacters(in: .whitespaces)
    }
}

extension RemoteMessage {
    /// Devuelve el aviso con textos limpios, o nulo si se debe descartar (sin título, destino inválido).
    public func sanitized() -> RemoteMessage? {
        func cleanMap(_ map: LocalizedText, max: Int) -> LocalizedText {
            var out: LocalizedText = [:]
            for (k, v) in map {
                let c = ContentSafety.clean(v, maxLength: max)
                if !c.isEmpty { out[k.lowercased()] = c }
            }
            return out
        }
        var copy = self
        copy.title = cleanMap(title, max: ContentSafety.maxTitleLength)
        copy.body = cleanMap(body, max: ContentSafety.maxBodyLength)
        guard !copy.title.isEmpty, !id.isEmpty else { return nil }

        if var cta = copy.cta {
            switch cta.kind {
            case .url:
                guard let value = cta.value, ContentSafety.isAllowedURL(value) else { return nil }
            case .route:
                guard let value = cta.value, ContentSafety.isAllowedRoute(value) else { return nil }
            case .store:
                cta.value = nil
            default:
                copy.cta = nil // tipo futuro que esta versión no entiende: sin botón
                return copy
            }
            cta.label = cleanMap(cta.label, max: ContentSafety.maxTitleLength)
            copy.cta = cta.label.isEmpty ? nil : cta
        }
        return copy
    }
}

// MARK: - Firma Ed25519

public enum SignatureResult: Sendable, Hashable {
    /// No hay llaves públicas configuradas: no se verifica.
    case unverified
    case valid
    case invalid
}

public enum ConfigSignature {
    /// Bytes canónicos: el JSON sin el campo `signature`, claves ordenadas, sin espacios y sin escapar `/`.
    /// El servidor debe firmar exactamente estos bytes.
    public static func canonicalBytes(of json: Data) -> Data? {
        guard var object = (try? JSONSerialization.jsonObject(with: json)) as? [String: Any] else { return nil }
        object.removeValue(forKey: "signature")
        return try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys, .withoutEscapingSlashes])
    }

    /// `publicKeys`: llaves públicas crudas (32 bytes) por `key_id`.
    public static func verify(json: Data, publicKeys: [String: Data]) -> SignatureResult {
        guard !publicKeys.isEmpty else { return .unverified }
        guard let object = (try? JSONSerialization.jsonObject(with: json)) as? [String: Any],
              let sig = object["signature"] as? [String: Any],
              (sig["alg"] as? String)?.lowercased() == "ed25519",
              let keyId = sig["key_id"] as? String,
              let value = sig["value"] as? String,
              let signature = Data(base64Encoded: value),
              let keyData = publicKeys[keyId],
              let key = try? Curve25519.Signing.PublicKey(rawRepresentation: keyData),
              let bytes = canonicalBytes(of: json) else { return .invalid }
        return key.isValidSignature(signature, for: bytes) ? .valid : .invalid
    }
}
