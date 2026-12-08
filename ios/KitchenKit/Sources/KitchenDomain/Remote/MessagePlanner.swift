import Foundation

public enum MessageSurface: Sendable, Hashable {
    case card
    case sheet
}

/// Lo que la app recuerda de cada aviso.
public struct MessageDisplayState: Sendable, Hashable, Codable {
    public var lastShownAt: Date?
    public var timesShown: Int
    public var dismissed: Bool

    public init(lastShownAt: Date? = nil, timesShown: Int = 0, dismissed: Bool = false) {
        self.lastShownAt = lastShownAt
        self.timesShown = timesShown
        self.dismissed = dismissed
    }
}

public struct PlannedMessage: Sendable, Hashable, Identifiable {
    public var id: String
    public var type: RemoteMessageType
    public var title: String
    public var body: String
    public var ctaLabel: String?
    public var ctaKind: RemoteCTAKind?
    public var ctaValue: String?
    public var dismissible: Bool
    public var priority: Int
}

public enum MessagePlanner {
    public static let maxCards = 2
    public static let maxSheets = 1

    public static func plan(
        config: RemoteConfig,
        now: Date,
        appVersion: AppVersion,
        language: String,
        states: [String: MessageDisplayState],
        surface: MessageSurface
    ) -> [PlannedMessage] {
        if config.isFeatureDisabled("remote_messages") { return [] }
        let lang = language.lowercased()

        let eligible = config.messages.filter { msg in
            isEligible(msg, now: now, appVersion: appVersion, language: lang,
                       state: states[msg.id] ?? MessageDisplayState(), surface: surface)
        }
        let sorted = eligible.sorted { a, b in
            if a.priority != b.priority { return a.priority > b.priority }
            switch (a.startsAt, b.startsAt) {
            case let (x?, y?) where x != y: return x > y
            case (_?, nil): return true
            case (nil, _?): return false
            default: return a.id < b.id
            }
        }
        let limit = surface == .card ? maxCards : maxSheets
        return sorted.prefix(limit).map { msg in
            PlannedMessage(
                id: msg.id, type: msg.type,
                title: msg.title.resolved(language: lang) ?? "",
                body: msg.body.resolved(language: lang) ?? "",
                ctaLabel: msg.cta?.label.resolved(language: lang),
                ctaKind: msg.cta?.kind, ctaValue: msg.cta?.value,
                dismissible: msg.dismissible, priority: msg.priority)
        }
    }

    static func isEligible(
        _ msg: RemoteMessage, now: Date, appVersion: AppVersion, language: String,
        state: MessageDisplayState, surface: MessageSurface
    ) -> Bool {
        switch surface {
        case .card: guard msg.channels.card else { return false }
        case .sheet: guard msg.channels.sheet else { return false }
        }
        if let start = msg.startsAt, now < start { return false }
        if let end = msg.endsAt, now > end { return false }
        if let minText = msg.minAppVersion {
            guard let minV = AppVersion(minText), appVersion >= minV else { return false }
        }
        if let maxText = msg.maxAppVersion {
            guard let maxV = AppVersion(maxText), appVersion <= maxV else { return false }
        }
        if !msg.languages.isEmpty, !msg.languages.map({ $0.lowercased() }).contains(language) { return false }

        // Crítico y no cerrable: siempre se muestra (dentro de ventana, versión, idioma y canal).
        if msg.type == .critical && !msg.dismissible { return true }

        switch msg.frequency.mode {
        case .once:
            return state.timesShown == 0 && state.lastShownAt == nil && !state.dismissed
        case .everyDays:
            return daysElapsed(state, now: now, days: msg.frequency.days)
        case .everyLaunch:
            // Un aviso cerrado y cerrable no vuelve (cerrar es la respuesta de la persona).
            return !(state.dismissed && msg.dismissible)
        }
    }

    private static func daysElapsed(_ state: MessageDisplayState, now: Date, days: Int?) -> Bool {
        guard let last = state.lastShownAt else { return true }
        let interval = TimeInterval(max(days ?? 1, 0)) * 86_400
        return now.timeIntervalSince(last) >= interval
    }
}
