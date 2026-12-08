import Foundation
import Testing
import CryptoKit
@testable import KitchenDomain

@Suite("Versiones, configuración remota y avisos (K16)")
struct RemoteConfigTests {
    private func date(_ s: String) -> Date { RemoteConfig.parseDate(s)! }
    private func v(_ s: String) -> AppVersion { AppVersion(s)! }

    // MARK: Versiones

    @Test("Lectura y comparación de versiones")
    func versionParsing() {
        #expect(AppVersion("2.2.0") != nil)
        #expect(AppVersion("2.2") == AppVersion("2.2.0"))
        #expect(AppVersion("2.2.0.1")! > AppVersion("2.2.0")!)
        #expect(AppVersion("2.10.0")! > AppVersion("2.9.9")!)
        #expect(AppVersion("abc") == nil)
        #expect(AppVersion("2") == nil)
        #expect(AppVersion("2..1") == nil)
        #expect(AppVersion("2.x.1") == nil)
        #expect(AppVersion("1.2.3.4.5") == nil)
        #expect(AppVersion("") == nil)
        #expect(AppVersion("2.2")!.description == "2.2.0")
    }

    @Test("Estados de actualización y bloqueo apagado")
    func updateStatuses() {
        func status(_ cur: String, latest: String? = "2.2.0", rec: String? = "2.2.0", min: String? = "2.0.0", block: Bool) -> UpdateStatus {
            AppVersion.updateStatus(current: v(cur), latest: latest.flatMap(AppVersion.init), recommended: rec.flatMap(AppVersion.init),
                                    minimum: min.flatMap(AppVersion.init), blockingEnabled: block)
        }
        #expect(status("2.2.0", block: false) == .upToDate)
        #expect(status("2.3.0", block: false) == .upToDate)
        #expect(status("2.1.0", rec: "2.0.0", block: false) == .available(v("2.2.0")))
        #expect(status("2.1.0", block: false) == .recommended(v("2.2.0")))
        #expect(status("1.9.0", block: true) == .blockRequired)
        #expect(status("1.9.0", block: false) == .recommended(v("2.2.0")))
        #expect(status("2.0.0", block: true) == .recommended(v("2.2.0")))
        #expect(status("1.0.0", latest: nil, rec: nil, min: nil, block: true) == .upToDate)
    }

    // MARK: Decodificación

    private let fullJSON = """
    {
      "schema": 1, "app_id": "kitchen", "generated_at": "2026-12-08T18:00:00Z",
      "latest_version": "2.2.0", "recommended_version": "2.2.0", "minimum_version": "2.0.0",
      "store_url": "https://apps.apple.com/app/id0000000000",
      "blocking": { "enabled": false, "title": { "es": "Actualiza", "en": "Update" }, "body": { "es": "x", "en": "y" } },
      "disabled_features": ["location"],
      "future_field": { "a": 1 },
      "messages": [
        {
          "id": "promo-1", "type": "promo",
          "title": { "es": "Gracias", "en": "Thanks" }, "body": { "es": "Mira lo nuevo", "en": "See" },
          "cta": { "label": { "es": "Ver novedades" }, "kind": "route", "value": "whats-new" },
          "channels": { "card": true, "sheet": false, "push": false },
          "starts_at": "2026-12-08T00:00:00Z", "ends_at": "2026-12-31T23:59:59Z",
          "min_app_version": "2.2.0", "max_app_version": null, "languages": ["es"],
          "priority": 50, "dismissible": true, "frequency": { "mode": "every_days", "days": 7 },
          "unknown_thing": true
        }
      ],
      "signature": { "alg": "ed25519", "key_id": "2026-1", "value": "AAAA" }
    }
    """

    @Test("Decodifica el ejemplo completo del contrato")
    func decodeFull() throws {
        let cfg = try RemoteConfig.decode(from: Data(fullJSON.utf8))
        #expect(cfg.appId == "kitchen")
        #expect(cfg.latestVersion == "2.2.0")
        #expect(cfg.blocking.enabled == false)
        #expect(cfg.blocking.title["en"] == "Update")
        #expect(cfg.disabledFeatures == ["location"])
        #expect(cfg.signature?.keyId == "2026-1")
        #expect(cfg.messages.count == 1)
        let m = cfg.messages[0]
        #expect(m.type == .promo)
        #expect(m.cta?.kind == .route)
        #expect(m.channels.card && !m.channels.sheet && !m.channels.push)
        #expect(m.frequency.mode == .everyDays && m.frequency.days == 7)
        #expect(m.maxAppVersion == nil)
        #expect(m.startsAt == date("2026-12-08T00:00:00Z"))
    }

    @Test("Un mensaje mal formado se descarta sin tirar el resto")
    func decodeMalformedMessage() throws {
        let json = """
        { "schema": 1, "app_id": "kitchen", "messages": [
          { "id": "bad", "title": "no es un mapa", "frequency": { "mode": "nunca" } },
          { "id": "bad2", "type": 5 },
          { "id": "ok", "title": { "es": "Hola" }, "channels": { "card": true } }
        ] }
        """
        let cfg = try RemoteConfig.decode(from: Data(json.utf8))
        #expect(cfg.messages.map(\.id) == ["ok"])
    }

    @Test("Fechas con fracciones y sin mensajes")
    func decodeFractionalAndEmpty() throws {
        let cfg = try RemoteConfig.decode(from: Data(#"{ "app_id": "kitchen", "generated_at": "2026-12-08T18:00:00.123Z" }"#.utf8))
        #expect(cfg.generatedAt != nil)
        #expect(cfg.messages.isEmpty)
        #expect(throws: (any Error).self) { try RemoteConfig.decode(from: Data("{}".utf8)) }
    }

    // MARK: Seguridad de contenido

    @Test("Lista blanca de destinos")
    func allowlist() {
        let ok = ["https://ayeapps.com", "https://www.ayeapps.com/kitchen", "https://apps.apple.com/app/id1",
                  "https://itunes.apple.com/lookup?id=1", "https://config.ayeapps.com/x", "https://console.ayeapps.com",
                  "HTTPS://AYEAPPS.COM/x"]
        for u in ok { #expect(ContentSafety.isAllowedURL(u), "\(u)") }
        let bad = ["http://ayeapps.com", "https://evil.ayeapps.com", "https://ayeapps.com.evil.com", "https://evilayeapps.com",
                   "https://user@ayeapps.com", "https://user:pw@ayeapps.com", "https://ayeapps.com:8443/x", "ftp://ayeapps.com",
                   "javascript:alert(1)", "https://example.com", "", "ayeapps.com", "https://apps.apple.com.evil.io"]
        for u in bad { #expect(!ContentSafety.isAllowedURL(u), "\(u)") }
        #expect(ContentSafety.isAllowedRoute("whats-new"))
        #expect(ContentSafety.isAllowedRoute("about"))
        #expect(!ContentSafety.isAllowedRoute("settings"))
    }

    @Test("Limpieza de textos y descarte de mensajes")
    func cleaning() {
        #expect(ContentSafety.clean("  Hola\u{0007} mundo \n", maxLength: 80) == "Hola mundo")
        #expect(ContentSafety.clean("a\nb", maxLength: 80) == "a b")
        #expect(ContentSafety.clean(String(repeating: "x", count: 200), maxLength: 80).count == 80)

        func msg(title: LocalizedText = ["es": "T"], cta: RemoteCTA? = nil, body: LocalizedText = [:]) -> RemoteMessage {
            RemoteMessage(id: "m", title: title, body: body, cta: cta)
        }
        #expect(msg(title: [:]).sanitized() == nil)
        #expect(msg(title: ["es": "  \u{0001} "]).sanitized() == nil)
        #expect(msg(cta: RemoteCTA(label: ["es": "Ir"], kind: .url, value: "https://example.com")).sanitized() == nil)
        #expect(msg(cta: RemoteCTA(label: ["es": "Ir"], kind: .url, value: "https://ayeapps.com/x")).sanitized() != nil)
        #expect(msg(cta: RemoteCTA(label: ["es": "Ir"], kind: .route, value: "delete-all")).sanitized() == nil)
        #expect(msg(cta: RemoteCTA(label: ["es": "Ir"], kind: .route, value: "about")).sanitized() != nil)
        #expect(msg(cta: RemoteCTA(label: ["es": "Tienda"], kind: .store)).sanitized()?.cta?.kind == .store)
        #expect(msg(cta: RemoteCTA(label: ["es": "Ir"], kind: RemoteCTAKind(rawValue: "futuro"), value: "x")).sanitized()?.cta == nil)
        #expect(msg(title: ["es": String(repeating: "t", count: 120)]).sanitized()?.title["es"]?.count == 80)
        #expect(msg(body: ["es": String(repeating: "b", count: 900)]).sanitized()?.body["es"]?.count == 400)
    }

    // MARK: Firma

    private func signedJSON(key: Curve25519.Signing.PrivateKey, keyId: String = "k1", tamper: Bool = false) throws -> Data {
        let base: [String: Any] = ["schema": 1, "app_id": "kitchen", "store_url": "https://apps.apple.com/app/id1",
                                   "messages": [] as [Any], "latest_version": "2.2.0"]
        let canonical = ConfigSignature.canonicalBytes(of: try JSONSerialization.data(withJSONObject: base))!
        let sig = try key.signature(for: canonical).base64EncodedString()
        var full = base
        full["signature"] = ["alg": "ed25519", "key_id": keyId, "value": sig]
        if tamper { full["latest_version"] = "9.9.9" }
        return try JSONSerialization.data(withJSONObject: full)
    }

    @Test("Bytes canónicos: sin firma, claves ordenadas, sin espacios")
    func canonical() throws {
        let data = Data(#"{ "b": 1, "a": { "z": "x/y", "c": [1, 2] }, "signature": {"value": "q"} }"#.utf8)
        let bytes = try #require(ConfigSignature.canonicalBytes(of: data))
        #expect(String(decoding: bytes, as: UTF8.self) == #"{"a":{"c":[1,2],"z":"x/y"},"b":1}"#)
    }

    @Test("Firma válida, inválida, ausente y sin llaves")
    func signatures() throws {
        let key = Curve25519.Signing.PrivateKey()
        let other = Curve25519.Signing.PrivateKey()
        let pub = ["k1": key.publicKey.rawRepresentation]

        #expect(ConfigSignature.verify(json: try signedJSON(key: key), publicKeys: pub) == .valid)
        #expect(ConfigSignature.verify(json: try signedJSON(key: key, tamper: true), publicKeys: pub) == .invalid)
        #expect(ConfigSignature.verify(json: try signedJSON(key: other), publicKeys: pub) == .invalid)
        #expect(ConfigSignature.verify(json: try signedJSON(key: key, keyId: "desconocida"), publicKeys: pub) == .invalid)
        // Rotación: dos llaves a la vez.
        let two = ["k0": other.publicKey.rawRepresentation, "k1": key.publicKey.rawRepresentation]
        #expect(ConfigSignature.verify(json: try signedJSON(key: key), publicKeys: two) == .valid)
        // Falta la firma con llaves configuradas.
        #expect(ConfigSignature.verify(json: Data(#"{"app_id":"kitchen"}"#.utf8), publicKeys: pub) == .invalid)
        // Sin llaves: sin verificación.
        #expect(ConfigSignature.verify(json: try signedJSON(key: key), publicKeys: [:]) == .unverified)
        #expect(ConfigSignature.verify(json: Data(#"{"app_id":"kitchen"}"#.utf8), publicKeys: [:]) == .unverified)
        // Llave mal formada.
        #expect(ConfigSignature.verify(json: try signedJSON(key: key), publicKeys: ["k1": Data([1, 2, 3])]) == .invalid)
    }

    // MARK: Elegibilidad

    private let now = RemoteConfig.parseDate("2026-12-10T12:00:00Z")!

    private func plan(_ messages: [RemoteMessage], states: [String: MessageDisplayState] = [:], surface: MessageSurface = .card,
                      version: String = "2.2.0", lang: String = "es", disabled: [String] = []) -> [PlannedMessage] {
        let cfg = RemoteConfig(appId: "kitchen", disabledFeatures: disabled, messages: messages)
        return MessagePlanner.plan(config: cfg, now: now, appVersion: v(version), language: lang, states: states, surface: surface)
    }

    private func m(_ id: String, channels: RemoteChannels = RemoteChannels(card: true), priority: Int = 0,
                   frequency: RemoteFrequency = RemoteFrequency(mode: .once), type: RemoteMessageType = .info,
                   dismissible: Bool = true, startsAt: Date? = nil, endsAt: Date? = nil,
                   minV: String? = nil, maxV: String? = nil, languages: [String] = []) -> RemoteMessage {
        RemoteMessage(id: id, type: type, title: ["es": "Título \(id)", "en": "Title \(id)"], body: ["es": "Cuerpo"],
                      channels: channels, startsAt: startsAt, endsAt: endsAt, minAppVersion: minV, maxAppVersion: maxV,
                      languages: languages, priority: priority, dismissible: dismissible, frequency: frequency)
    }

    @Test("Canal, ventana de fechas, versión e idioma")
    func basicEligibility() {
        #expect(plan([m("a")]).map(\.id) == ["a"])
        #expect(plan([m("a", channels: RemoteChannels(push: true))]).isEmpty)
        #expect(plan([m("a", channels: RemoteChannels(card: true))], surface: .sheet).isEmpty)
        #expect(plan([m("a", channels: RemoteChannels(sheet: true))], surface: .sheet).map(\.id) == ["a"])

        #expect(plan([m("a", startsAt: now.addingTimeInterval(60))]).isEmpty)
        #expect(plan([m("a", endsAt: now.addingTimeInterval(-60))]).isEmpty)
        #expect(plan([m("a", startsAt: now.addingTimeInterval(-60), endsAt: now.addingTimeInterval(60))]).count == 1)

        #expect(plan([m("a", minV: "2.3.0")]).isEmpty)
        #expect(plan([m("a", minV: "2.2.0")]).count == 1)
        #expect(plan([m("a", maxV: "2.1.9")]).isEmpty)
        #expect(plan([m("a", maxV: "2.2.0")]).count == 1)
        #expect(plan([m("a", minV: "basura")]).isEmpty)

        #expect(plan([m("a", languages: ["en"])]).isEmpty)
        #expect(plan([m("a", languages: ["en"])], lang: "en").count == 1)
        #expect(plan([m("a", languages: [])], lang: "fr").count == 1)
    }

    @Test("Texto en el idioma con respaldo es")
    func languageResolution() {
        #expect(plan([m("a")], lang: "en").first?.title == "Title a")
        #expect(plan([m("a")], lang: "fr").first?.title == "Título a")
        #expect(plan([m("a")], lang: "en").first?.body == "Cuerpo")
    }

    @Test("Frecuencias y cierre")
    func frequencies() {
        let shown = MessageDisplayState(lastShownAt: now.addingTimeInterval(-3 * 86_400), timesShown: 1, dismissed: false)
        let dismissed = MessageDisplayState(lastShownAt: now.addingTimeInterval(-3 * 86_400), timesShown: 1, dismissed: true)

        // once
        #expect(plan([m("a")], states: ["a": shown]).isEmpty)
        #expect(plan([m("a")], states: ["a": MessageDisplayState()]).count == 1)
        // every_days
        let days7 = RemoteFrequency(mode: .everyDays, days: 7)
        let days2 = RemoteFrequency(mode: .everyDays, days: 2)
        #expect(plan([m("a", frequency: days7)], states: ["a": shown]).isEmpty)
        #expect(plan([m("a", frequency: days2)], states: ["a": shown]).count == 1)
        #expect(plan([m("a", frequency: days7)]).count == 1)
        // cerrado y cerrable: every_days vuelve pasados los días, once nunca
        #expect(plan([m("a", frequency: days7)], states: ["a": dismissed]).isEmpty)
        #expect(plan([m("a", frequency: days2)], states: ["a": dismissed]).count == 1)
        #expect(plan([m("a")], states: ["a": dismissed]).isEmpty)
        // every_launch
        let launch = RemoteFrequency(mode: .everyLaunch)
        #expect(plan([m("a", frequency: launch)], states: ["a": shown]).count == 1)
        #expect(plan([m("a", frequency: launch)], states: ["a": dismissed]).isEmpty)
    }

    @Test("Crítico no cerrable siempre se muestra")
    func criticalAlwaysShows() {
        let state = MessageDisplayState(lastShownAt: now, timesShown: 9, dismissed: true)
        let crit = m("c", frequency: RemoteFrequency(mode: .once), type: .critical, dismissible: false)
        #expect(plan([crit], states: ["c": state]).count == 1)
        // pero respeta la ventana de fechas
        let expired = m("c", type: .critical, dismissible: false, endsAt: now.addingTimeInterval(-1))
        #expect(plan([expired], states: ["c": state]).isEmpty)
        // crítico cerrable no tiene ese privilegio
        let closable = m("c", type: .critical, dismissible: true)
        #expect(plan([closable], states: ["c": state]).isEmpty)
    }

    @Test("Orden, límites por apertura y bandera remote_messages")
    func orderingAndLimits() {
        let t1 = now.addingTimeInterval(-86_400), t2 = now.addingTimeInterval(-2 * 86_400)
        let list = [m("low", priority: 1), m("high-old", priority: 90, startsAt: t2), m("high-new", priority: 90, startsAt: t1),
                    m("mid", priority: 50)]
        #expect(plan(list).map(\.id) == ["high-new", "high-old"])
        let sheets = list.map { var x = $0; x.channels = RemoteChannels(sheet: true); return x }
        #expect(plan(sheets, surface: .sheet).map(\.id) == ["high-new"])
        #expect(plan(list, disabled: ["remote_messages"]).isEmpty)
        #expect(plan(list, disabled: ["location"]).count == 2)
    }

    @Test("El contrato completo llega saneado hasta el planificador")
    func endToEnd() throws {
        let cfg = try RemoteConfig.decode(from: Data(fullJSON.utf8))
        let out = MessagePlanner.plan(config: cfg, now: now, appVersion: v("2.2.0"), language: "es", states: [:], surface: .card)
        #expect(out.count == 1)
        #expect(out[0].ctaLabel == "Ver novedades")
        #expect(out[0].ctaValue == "whats-new")
    }
}
