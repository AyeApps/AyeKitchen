import Foundation

public enum ReminderCategory: String, Sendable, Hashable {
    case delivery
    case shortage
    case lowStock
}

public struct LocalReminder: Sendable, Hashable, Identifiable {
    /// Estable por tipo y pedido, para que reprogramar reemplace.
    public var id: String
    public var date: Date
    public var title: String
    public var body: String
    public var category: ReminderCategory
    public var orderId: String?

    public init(id: String, date: Date, title: String, body: String, category: ReminderCategory, orderId: String? = nil) {
        self.id = id
        self.date = date
        self.title = title
        self.body = body
        self.category = category
        self.orderId = orderId
    }
}

/// Horas de silencio (hora local del negocio); puede cruzar la medianoche (22 a 7).
public struct QuietHours: Sendable, Hashable {
    public var startHour: Int
    public var endHour: Int

    public init(startHour: Int, endHour: Int) {
        self.startHour = startHour
        self.endHour = endHour
    }
}

public struct ReminderPreferences: Sendable, Hashable {
    public var deliveries: Bool
    public var deliveryHour: Int
    public var eveReminder: Bool
    public var eveHour: Int
    public var shortages: Bool
    public var lowStock: Bool
    public var quietHours: QuietHours?

    public init(deliveries: Bool = true, deliveryHour: Int = 8, eveReminder: Bool = true, eveHour: Int = 18,
                shortages: Bool = true, lowStock: Bool = true, quietHours: QuietHours? = nil) {
        self.deliveries = deliveries
        self.deliveryHour = deliveryHour
        self.eveReminder = eveReminder
        self.eveHour = eveHour
        self.shortages = shortages
        self.lowStock = lowStock
        self.quietHours = quietHours
    }
}

extension KitchenData {
    /// Recordatorios locales futuros, ordenados por fecha y recortados a `limit`.
    public func localReminders(
        preferences prefs: ReminderPreferences = ReminderPreferences(),
        now: Date,
        limit: Int = 50
    ) -> [LocalReminder] {
        let tz = TimeZone(identifier: settings.timezone) ?? TimeZone(identifier: "America/Mexico_City") ?? TimeZone(secondsFromGMT: 0)!
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz

        let timeFormatter = DateFormatter()
        timeFormatter.locale = KitchenLocale.locale
        timeFormatter.timeZone = tz
        timeFormatter.dateFormat = "h:mm a"
        func timeText(_ d: Date) -> String { timeFormatter.string(from: d) }

        func at(hour: Int, onDayOf day: Date) -> Date? {
            cal.date(bySettingHour: hour, minute: 0, second: 0, of: cal.startOfDay(for: day))
        }
        func adjustForQuiet(_ date: Date) -> Date {
            guard let q = prefs.quietHours, q.startHour != q.endHour else { return date }
            let comps = cal.dateComponents([.hour, .minute], from: date)
            let minutes = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
            let s = q.startHour * 60, e = q.endHour * 60
            let inside = s < e ? (minutes >= s && minutes < e) : (minutes >= s || minutes < e)
            guard inside else { return date }
            let wrapsToNextDay = s > e && minutes >= s
            let base = wrapsToNextDay ? (cal.date(byAdding: .day, value: 1, to: date) ?? date) : date
            return at(hour: q.endHour, onDayOf: base) ?? date
        }

        var result: [LocalReminder] = []
        let horizon = now.addingTimeInterval(3 * 86_400)

        for order in orders where order.isActive
            && (order.status == .pendiente || order.status == .enProceso)
            && order.deliveryAt > now {
            let deliveryTime = timeText(order.deliveryAt)
            let name = order.customerName

            if prefs.deliveries {
                var fire = at(hour: prefs.deliveryHour, onDayOf: order.deliveryAt)
                if fire == nil || fire! <= now || fire! >= order.deliveryAt {
                    fire = order.deliveryAt.addingTimeInterval(-3_600)
                }
                if let f = fire {
                    let adjusted = adjustForQuiet(f)
                    if adjusted > now && adjusted < order.deliveryAt {
                        result.append(LocalReminder(
                            id: "delivery.\(order.id).day", date: adjusted, title: String(localized: "Entrega de hoy", bundle: .module),
                            body: String(localized: "Hoy entregas el pedido de \(name) a las \(deliveryTime)", bundle: .module),
                            category: .delivery, orderId: order.id))
                    }
                }
            }

            let eveBase = cal.date(byAdding: .day, value: -1, to: cal.startOfDay(for: order.deliveryAt))
            let eve = eveBase.flatMap { at(hour: prefs.eveHour, onDayOf: $0) }

            if prefs.deliveries, prefs.eveReminder, let eve {
                let adjusted = adjustForQuiet(eve)
                if adjusted > now {
                    result.append(LocalReminder(
                        id: "delivery.\(order.id).eve", date: adjusted, title: String(localized: "Entrega de mañana", bundle: .module),
                        body: String(localized: "Mañana entregas el pedido de \(name) a las \(deliveryTime)", bundle: .module),
                        category: .delivery, orderId: order.id))
                }
            }

            if prefs.shortages, order.deliveryAt <= horizon, !hasConsumedStock(orderId: order.id) {
                let missing = orderShortages(orderId: order.id)
                if !missing.isEmpty {
                    var fire = eve ?? now.addingTimeInterval(3_600)
                    if fire <= now { fire = now.addingTimeInterval(3_600) }
                    let adjusted = adjustForQuiet(fire)
                    if adjusted > now && adjusted < order.deliveryAt {
                        let names = missing.prefix(3).map(\.ingredientName).joined(separator: ", ")
                        let count = missing.count
                        let body = count == 1
                            ? String(localized: "Para el pedido de \(name) te falta 1 ingrediente: \(names)", bundle: .module)
                            : String(localized: "Para el pedido de \(name) te faltan \(String(count)) ingredientes: \(names)", bundle: .module)
                        result.append(LocalReminder(
                            id: "shortage.\(order.id)", date: adjusted, title: String(localized: "Faltan ingredientes", bundle: .module),
                            body: body,
                            category: .shortage, orderId: order.id))
                    }
                }
            }
        }

        if prefs.lowStock {
            let low = inventoryList(now: now).filter { $0.isTracked && $0.isBelowMin }.count
            if low > 0,
               let monday = cal.nextDate(after: now, matching: DateComponents(hour: 9, minute: 0, second: 0, weekday: 2),
                                         matchingPolicy: .nextTime) {
                let adjusted = adjustForQuiet(monday)
                if adjusted > now {
                    let text = low == 1
                        ? String(localized: "1 ingrediente está bajo el mínimo", bundle: .module)
                        : String(localized: "\(String(low)) ingredientes están bajo el mínimo", bundle: .module)
                    result.append(LocalReminder(
                        id: "lowstock.weekly", date: adjusted, title: String(localized: "Inventario bajo", bundle: .module),
                        body: text, category: .lowStock))
                }
            }
        }

        result.sort { a, b in a.date != b.date ? a.date < b.date : a.id < b.id }
        return Array(result.prefix(max(limit, 0)))
    }
}
