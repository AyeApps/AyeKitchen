import Foundation
import KitchenDomain
import Observation

/// Preferencias de recordatorios en este teléfono (UserDefaults). No se respaldan ni salen del teléfono.
@Observable
final class ReminderPreferencesStore {
    static let shared = ReminderPreferencesStore()

    @ObservationIgnored private let defaults: UserDefaults

    private enum Key {
        static let deliveries = "reminders.deliveries"
        static let deliveryHour = "reminders.deliveryHour"
        static let eveReminder = "reminders.eveReminder"
        static let eveHour = "reminders.eveHour"
        static let shortages = "reminders.shortages"
        static let lowStock = "reminders.lowStock"
        static let quietEnabled = "reminders.quietEnabled"
        static let quietStart = "reminders.quietStart"
        static let quietEnd = "reminders.quietEnd"
        static let didAskInitially = "reminders.didAskInitially"
        static let remoteAlerts = "reminders.remoteAlertsConsent"
        static let remotePromos = "reminders.remotePromosConsent"
        static let installId = "reminders.installId"
    }

    var deliveries: Bool { didSet { defaults.set(deliveries, forKey: Key.deliveries) } }
    var deliveryHour: Int { didSet { defaults.set(deliveryHour, forKey: Key.deliveryHour) } }
    var eveReminder: Bool { didSet { defaults.set(eveReminder, forKey: Key.eveReminder) } }
    var eveHour: Int { didSet { defaults.set(eveHour, forKey: Key.eveHour) } }
    var shortages: Bool { didSet { defaults.set(shortages, forKey: Key.shortages) } }
    var lowStock: Bool { didSet { defaults.set(lowStock, forKey: Key.lowStock) } }
    var quietEnabled: Bool { didSet { defaults.set(quietEnabled, forKey: Key.quietEnabled) } }
    var quietStartHour: Int { didSet { defaults.set(quietStartHour, forKey: Key.quietStart) } }
    var quietEndHour: Int { didSet { defaults.set(quietEndHour, forKey: Key.quietEnd) } }

    /// Ya se mostró la pregunta inicial de permiso.
    var didAskInitially: Bool { didSet { defaults.set(didAskInitially, forKey: Key.didAskInitially) } }
    /// Consentimiento para avisos remotos (siempre falso mientras el push remoto no exista).
    var remoteAlertsConsent: Bool { didSet { defaults.set(remoteAlertsConsent, forKey: Key.remoteAlerts) } }
    var remotePromosConsent: Bool { didSet { defaults.set(remotePromosConsent, forKey: Key.remotePromos) } }

    /// Identificador aleatorio de esta instalación. No se relaciona con la cuenta.
    let installId: String

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let base = ReminderPreferences()
        func bool(_ key: String, _ fallback: Bool) -> Bool {
            defaults.object(forKey: key) == nil ? fallback : defaults.bool(forKey: key)
        }
        func int(_ key: String, _ fallback: Int) -> Int {
            defaults.object(forKey: key) == nil ? fallback : defaults.integer(forKey: key)
        }
        deliveries = bool(Key.deliveries, base.deliveries)
        deliveryHour = int(Key.deliveryHour, base.deliveryHour)
        eveReminder = bool(Key.eveReminder, base.eveReminder)
        eveHour = int(Key.eveHour, base.eveHour)
        shortages = bool(Key.shortages, base.shortages)
        lowStock = bool(Key.lowStock, base.lowStock)
        quietEnabled = bool(Key.quietEnabled, false)
        quietStartHour = int(Key.quietStart, 22)
        quietEndHour = int(Key.quietEnd, 7)
        didAskInitially = bool(Key.didAskInitially, false)
        remoteAlertsConsent = bool(Key.remoteAlerts, false)
        remotePromosConsent = bool(Key.remotePromos, false)
        if let existing = defaults.string(forKey: Key.installId) {
            installId = existing
        } else {
            let new = UUID().uuidString.lowercased()
            defaults.set(new, forKey: Key.installId)
            installId = new
        }
    }

    /// Las preferencias en el formato que entiende el planificador de KitchenKit.
    var preferences: ReminderPreferences {
        ReminderPreferences(
            deliveries: deliveries, deliveryHour: deliveryHour,
            eveReminder: eveReminder, eveHour: eveHour,
            shortages: shortages, lowStock: lowStock,
            quietHours: quietEnabled ? QuietHours(startHour: quietStartHour, endHour: quietEndHour) : nil
        )
    }
}
