import Foundation
import Observation
import KitchenDomain

/// Estado de cada aviso remoto (qué se mostró y qué se cerró) y los avisos elegidos para esta apertura.
///
/// Los avisos de la apertura se eligen cuando llega la configuración y se mantienen mientras la app
/// sigue abierta: así una tarjeta "una sola vez" no desaparece de Inicio en cuanto se registra como mostrada.
@Observable
final class MessageStore {
    static let shared = MessageStore()

    private static let statesKey = "remoteMessages.states"

    private(set) var states: [String: MessageDisplayState]
    /// Tarjetas elegidas para Inicio en esta apertura (máximo dos).
    private(set) var sessionCards: [PlannedMessage] = []
    /// Aviso elegido para la hoja en esta apertura, si hay.
    private(set) var sessionSheet: PlannedMessage?

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.statesKey),
           let decoded = try? JSONDecoder().decode([String: MessageDisplayState].self, from: data) {
            states = decoded
        } else {
            states = [:]
        }
    }

    // MARK: - Estado

    func markShown(_ id: String, now: Date = Date()) {
        var state = states[id] ?? MessageDisplayState()
        state.lastShownAt = now
        state.timesShown += 1
        states[id] = state
        persist()
    }

    func markDismissed(_ id: String) {
        var state = states[id] ?? MessageDisplayState()
        state.dismissed = true
        states[id] = state
        sessionCards.removeAll { $0.id == id }
        if sessionSheet?.id == id { sessionSheet = nil }
        persist()
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(states) {
            defaults.set(data, forKey: Self.statesKey)
        }
    }

    // MARK: - Selección de la apertura

    /// Elige tarjetas y hoja con la configuración actual. Conserva las ya elegidas en esta apertura.
    func plan(config: RemoteConfig, now: Date = Date()) {
        let version = AppConfigService.currentVersion
        let language = AppConfigService.language

        let cards = MessagePlanner.plan(
            config: config, now: now, appVersion: version, language: language,
            states: states, surface: .card)
        var merged = sessionCards
        for card in cards where !merged.contains(where: { $0.id == card.id }) {
            merged.append(card)
        }
        sessionCards = Array(merged.prefix(MessagePlanner.maxCards))

        if sessionSheet == nil {
            sessionSheet = MessagePlanner.plan(
                config: config, now: now, appVersion: version, language: language,
                states: states, surface: .sheet).first
        }
    }
}

/// Ruta pendiente que pidió el botón de un aviso ("whats-new", "notifications-settings", "about").
/// Por ahora solo se guarda: otras pantallas la consumirán después y la limpiarán al abrirse.
@Observable
final class RemoteRoutes {
    static let shared = RemoteRoutes()
    var pending: String?
    private init() {}

    func consume() -> String? {
        defer { pending = nil }
        return pending
    }
}
