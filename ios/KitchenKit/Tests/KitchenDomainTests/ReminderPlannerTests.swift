import Foundation
import Testing
@testable import KitchenDomain

@Suite("Recordatorios locales (K16)")
struct ReminderPlannerTests {
    private let mx = TimeZone(identifier: "America/Mexico_City")!

    /// Fecha local de Ciudad de México (UTC-6 fijo en diciembre).
    private func local(_ y: Int, _ mo: Int, _ d: Int, _ h: Int, _ mi: Int = 0) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = mx
        return cal.date(from: DateComponents(year: y, month: mo, day: d, hour: h, minute: mi))!
    }

    private struct Fixture {
        var data: KitchenData
        var ctx: MutationContext
        var recipeId: String
        var harinaId: String
    }

    private func fixture() throws -> Fixture {
        let gen = FixedIdGenerator(prefix: "rem")
        let ctx = MutationContext(now: KitchenCoding.parseDate("2026-12-01T10:00:00.000Z")!, newId: { gen.next() })
        var data = KitchenData.empty(deviceId: "dev-test")
        let harina = try data.createIngredient(name: "Harina", baseUnit: .g, ctx: ctx)
        let azucar = try data.createIngredient(name: "Azúcar", baseUnit: .g, ctx: ctx)
        let huevo = try data.createIngredient(name: "Huevo", baseUnit: .pz, ctx: ctx)
        let sal = try data.createIngredient(name: "Sal", baseUnit: .g, ctx: ctx)
        let recipe = try data.createRecipe(
            name: "Pastel",
            items: [RecipeItem(kind: .ingredient, refId: harina.id, quantity: "500"),
                    RecipeItem(kind: .ingredient, refId: azucar.id, quantity: "200"),
                    RecipeItem(kind: .ingredient, refId: huevo.id, quantity: "4"),
                    RecipeItem(kind: .ingredient, refId: sal.id, quantity: "5")],
            yieldQuantity: "10", yieldUnit: .pz, ctx: ctx)
        return Fixture(data: data, ctx: ctx, recipeId: recipe.id, harinaId: harina.id)
    }

    private func addOrder(_ f: inout Fixture, name: String, at: Date) throws -> Order {
        try f.data.createOrder(customerName: name, deliveryAt: at,
                               items: [OrderItemDraft(recipeId: f.recipeId, soldBy: .unit, quantity: "10", unitPriceCents: 1000)],
                               ctx: f.ctx)
    }

    @Test("Pedido de mañana a las 4 p.m.: víspera y faltantes")
    func tomorrowOrder() throws {
        var f = try fixture()
        let now = local(2026, 12, 8, 10)
        let order = try addOrder(&f, name: "Ana", at: local(2026, 12, 9, 16))
        let rs = f.data.localReminders(now: now)

        let day = try #require(rs.first { $0.id == "delivery.\(order.id).day" })
        #expect(day.date == local(2026, 12, 9, 8))
        #expect(day.body == "Hoy entregas el pedido de Ana a las 4:00 p.m.")
        #expect(day.category == .delivery)
        #expect(day.orderId == order.id)

        let eve = try #require(rs.first { $0.id == "delivery.\(order.id).eve" })
        #expect(eve.date == local(2026, 12, 8, 18))
        #expect(eve.body == "Mañana entregas el pedido de Ana a las 4:00 p.m.")

        let sh = try #require(rs.first { $0.id == "shortage.\(order.id)" })
        #expect(sh.date == local(2026, 12, 8, 18))
        #expect(sh.body == "Para el pedido de Ana te faltan 4 ingredientes: Azúcar, Harina, Huevo")
        #expect(sh.category == .shortage)

        #expect(rs.map(\.date) == rs.map(\.date).sorted())
        #expect(rs.count == 3)
    }

    @Test("Un solo faltante usa singular y recordatorio de bajo mínimo")
    func singularTexts() throws {
        var f = try fixture()
        let now = local(2026, 12, 8, 10)
        let order = try addOrder(&f, name: "Luis", at: local(2026, 12, 9, 16))
        // Stock suficiente salvo harina
        for ing in f.data.ingredients where ing.id != f.harinaId {
            _ = try f.data.recordPurchase(ingredientId: ing.id, quantity: "100000", unitId: ing.baseUnit == .pz ? "sys.pz" : "sys.g", ctx: f.ctx)
        }
        let rs = f.data.localReminders(now: now)
        let sh = try #require(rs.first { $0.id == "shortage.\(order.id)" })
        #expect(sh.body == "Para el pedido de Luis te falta 1 ingrediente: Harina")
    }

    @Test("Pedido de hoy cuyo horario de la mañana ya pasó: una hora antes")
    func todayOrder() throws {
        var f = try fixture()
        let now = local(2026, 12, 8, 10)
        let order = try addOrder(&f, name: "Eva", at: local(2026, 12, 8, 16))
        let rs = f.data.localReminders(now: now)
        let day = try #require(rs.first { $0.id == "delivery.\(order.id).day" })
        #expect(day.date == local(2026, 12, 8, 15))
        #expect(rs.first { $0.id == "delivery.\(order.id).eve" } == nil)
        // Faltantes: la víspera ya pasó, dentro de una hora
        let sh = try #require(rs.first { $0.id == "shortage.\(order.id)" })
        #expect(sh.date == now.addingTimeInterval(3_600))
    }

    @Test("Entrega hoy más cercana que una hora: sin aviso del día")
    func tooCloseOrder() throws {
        var f = try fixture()
        let now = local(2026, 12, 8, 15, 30)
        let order = try addOrder(&f, name: "Eva", at: local(2026, 12, 8, 16))
        let rs = f.data.localReminders(now: now)
        #expect(rs.first { $0.id == "delivery.\(order.id).day" } == nil)
    }

    @Test("Pedido que ya descontó inventario no genera faltantes")
    func consumedOrder() throws {
        var f = try fixture()
        let now = local(2026, 12, 8, 10)
        let order = try addOrder(&f, name: "Ana", at: local(2026, 12, 9, 16))
        f.data.stockMovements.append(StockMovement(
            id: "mv1", ingredientId: f.harinaId, kind: .orderUse, quantity: "-500", orderId: order.id,
            occurredAt: now, createdAt: now, updatedAt: now))
        #expect(f.data.hasConsumedStock(orderId: order.id))
        let rs = f.data.localReminders(now: now)
        #expect(rs.first { $0.id == "shortage.\(order.id)" } == nil)
        #expect(rs.first { $0.id == "delivery.\(order.id).day" } != nil)
    }

    @Test("Entregado, cancelado, borrado y pasado no generan nada")
    func inactiveOrders() throws {
        var f = try fixture()
        let now = local(2026, 12, 8, 10)
        _ = try addOrder(&f, name: "A", at: local(2026, 12, 9, 16))
        _ = try addOrder(&f, name: "B", at: local(2026, 12, 9, 16))
        _ = try addOrder(&f, name: "C", at: local(2026, 12, 9, 16))
        _ = try addOrder(&f, name: "D", at: local(2026, 12, 7, 16))
        f.data.orders[0].status = .entregado
        f.data.orders[1].status = .cancelado
        f.data.orders[2].deletedAt = now
        #expect(f.data.localReminders(now: now).isEmpty)
    }

    @Test("Identificadores estables entre corridas")
    func stableIds() throws {
        var f = try fixture()
        let now = local(2026, 12, 8, 10)
        _ = try addOrder(&f, name: "Ana", at: local(2026, 12, 9, 16))
        let a = f.data.localReminders(now: now).map(\.id)
        let b = f.data.localReminders(now: now.addingTimeInterval(60)).map(\.id)
        #expect(a == b)
        #expect(Set(a).count == a.count)
    }

    @Test("Preferencias apagadas")
    func preferencesOff() throws {
        var f = try fixture()
        let now = local(2026, 12, 8, 10)
        let order = try addOrder(&f, name: "Ana", at: local(2026, 12, 9, 16))
        var p = ReminderPreferences(eveReminder: false)
        var ids = f.data.localReminders(preferences: p, now: now).map(\.id)
        #expect(ids.contains("delivery.\(order.id).day") && !ids.contains("delivery.\(order.id).eve"))
        p = ReminderPreferences(deliveries: false, shortages: false, lowStock: false)
        ids = f.data.localReminders(preferences: p, now: now).map(\.id)
        #expect(ids.isEmpty)
    }

    @Test("Bajo el mínimo: siguiente lunes a las 9, sin repetir el mismo lunes")
    func lowStockWeekly() throws {
        var f = try fixture()
        f.data.ingredients[0].minStock = "1000" // Harina sin existencias
        // 2026-12-08 es martes: siguiente lunes 14 de diciembre.
        let rs = f.data.localReminders(now: local(2026, 12, 8, 10))
        let low = try #require(rs.first { $0.id == "lowstock.weekly" })
        #expect(low.date == local(2026, 12, 14, 9))
        #expect(low.body == "1 ingrediente está bajo el mínimo")
        #expect(low.category == .lowStock)
        // Lunes 14 a las 8: todavía hoy a las 9. Lunes 14 a las 10: el siguiente.
        #expect(f.data.localReminders(now: local(2026, 12, 14, 8)).first?.date == local(2026, 12, 14, 9))
        #expect(f.data.localReminders(now: local(2026, 12, 14, 10)).first?.date == local(2026, 12, 21, 9))
        // Plural
        f.data.ingredients[1].minStock = "10"
        #expect(f.data.localReminders(now: local(2026, 12, 8, 10)).first?.body == "2 ingredientes están bajo el mínimo")
        // Sin ingredientes bajo el mínimo
        f.data.ingredients[0].minStock = nil
        f.data.ingredients[1].minStock = nil
        #expect(f.data.localReminders(now: local(2026, 12, 8, 10)).isEmpty)
    }

    @Test("Límite de 50 se queda con los más próximos")
    func limit() throws {
        var f = try fixture()
        let now = local(2026, 12, 8, 10)
        for i in 0..<30 {
            _ = try addOrder(&f, name: "C\(i)", at: local(2026, 12, 20, 12).addingTimeInterval(Double(i) * 3_600 * 24 * 0))
        }
        let all = f.data.localReminders(now: now, limit: 1000)
        let capped = f.data.localReminders(now: now)
        #expect(all.count == 60)
        #expect(capped.count == 50)
        #expect(capped == Array(all.prefix(50)))
        #expect(f.data.localReminders(now: now, limit: 3).count == 3)
    }

    @Test("Horas de silencio mueven la fecha al fin del silencio")
    func quietHours() throws {
        var f = try fixture()
        let now = local(2026, 12, 8, 10)
        let order = try addOrder(&f, name: "Ana", at: local(2026, 12, 9, 16))
        // Silencio de 17 a 20: la víspera de las 18 pasa a las 20.
        var p = ReminderPreferences(quietHours: QuietHours(startHour: 17, endHour: 20))
        var rs = f.data.localReminders(preferences: p, now: now)
        #expect(rs.first { $0.id == "delivery.\(order.id).eve" }?.date == local(2026, 12, 8, 20))
        // Silencio que cruza la medianoche, de 22 a 9: el aviso de las 8 pasa a las 9 del mismo día.
        p = ReminderPreferences(quietHours: QuietHours(startHour: 22, endHour: 9))
        rs = f.data.localReminders(preferences: p, now: now)
        #expect(rs.first { $0.id == "delivery.\(order.id).day" }?.date == local(2026, 12, 9, 9))
        // Silencio de 18 a 7 (cruza): la víspera de las 18 pasa a las 7 del día siguiente.
        p = ReminderPreferences(quietHours: QuietHours(startHour: 18, endHour: 7))
        rs = f.data.localReminders(preferences: p, now: now)
        #expect(rs.first { $0.id == "delivery.\(order.id).eve" }?.date == local(2026, 12, 9, 7))
    }

    @Test("Zona horaria cerca de la medianoche")
    func timezoneNearMidnight() throws {
        var f = try fixture()
        // Entrega a las 11:30 p.m. del 9 en CDMX = 05:30 UTC del día 10.
        let delivery = local(2026, 12, 9, 23, 30)
        let order = try addOrder(&f, name: "Noche", at: delivery)
        let rs = f.data.localReminders(now: local(2026, 12, 8, 10))
        let day = try #require(rs.first { $0.id == "delivery.\(order.id).day" })
        #expect(day.date == local(2026, 12, 9, 8))
        #expect(day.body == "Hoy entregas el pedido de Noche a las 11:30 p.m.")
        let eve = try #require(rs.first { $0.id == "delivery.\(order.id).eve" })
        #expect(eve.date == local(2026, 12, 8, 18))
        // Con otra zona la víspera cambia de día.
        f.data.settings.timezone = "Asia/Tokyo"
        let tokyo = f.data.localReminders(now: local(2026, 12, 8, 10))
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        let tokyoEve = try #require(tokyo.first { $0.id == "delivery.\(order.id).eve" })
        // 23:30 CDMX del 9 = 14:30 del 10 en Tokio; víspera = 9 a las 18:00 Tokio.
        #expect(cal.dateComponents([.day, .hour], from: tokyoEve.date).day == 9)
        #expect(cal.dateComponents([.day, .hour], from: tokyoEve.date).hour == 18)
    }
}
