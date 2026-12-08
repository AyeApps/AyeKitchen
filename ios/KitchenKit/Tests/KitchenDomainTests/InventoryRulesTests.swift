import Foundation
import Testing
@testable import KitchenDomain

@Suite("Reglas y consultas de inventario (K10)")
struct InventoryRulesTests {
    private let now = KitchenCoding.parseDate("2026-11-27T10:00:00.000Z")!

    @Test("Compras, salidas, conteos y borrado de movimientos")
    func purchasesStockOutsCountsAndDelete() throws {
        let gen = FixedIdGenerator(prefix: "inv")
        let ctx = MutationContext(now: now, newId: { gen.next() })
        var data = KitchenData.empty(deviceId: "dev-test")

        let harina = try data.createIngredient(name: "Harina", baseUnit: .g, ctx: ctx)
        let marca = try data.createPresentation(ingredientId: harina.id, brand: "Selecta", packageQuantity: "1000", ctx: ctx)

        // Compra con marca: 1000 g * 2 paquetes = +2000
        let m1 = try data.recordPurchase(ingredientId: harina.id, presentationId: marca.id, packages: 2, totalCents: 6000, ctx: ctx)
        #expect(m1.quantity == "2000")
        #expect(m1.packages == 2)
        #expect(m1.presentationId == marca.id)

        // Compra sin marca: 0.5 kg = +500
        let m2 = try data.recordPurchase(ingredientId: harina.id, quantity: "0.5", unitId: "sys.kg", ctx: ctx)
        #expect(m2.quantity == "500")
        #expect(data.stockOnHand(ingredientId: harina.id) == 2500)

        // Consumo de fuera 250 g = -250; merma 100 g = -100 -> 2150
        let m3 = try data.recordStockOut(ingredientId: harina.id, kind: .externalUse, quantity: "250", ctx: ctx)
        #expect(m3.quantity == "-250")
        let m4 = try data.recordStockOut(ingredientId: harina.id, kind: .waste, quantity: "100", ctx: ctx)
        #expect(m4.quantity == "-100")
        #expect(data.stockOnHand(ingredientId: harina.id) == 2150)

        // Conteo de 2000: guarda -150 y countedQuantity "2000"
        let c1 = try data.recordCount(ingredientId: harina.id, counted: "2000", ctx: ctx)
        #expect(c1.quantity == "-150")
        #expect(c1.countedQuantity == "2000")
        #expect(data.stockOnHand(ingredientId: harina.id) == 2000)

        // Segundo conteo igual guarda 0
        let c2 = try data.recordCount(ingredientId: harina.id, counted: "2000", ctx: ctx)
        #expect(c2.quantity == "0")
        #expect(c2.countedQuantity == "2000")

        // Borrar el consumo de fuera lo saca de la suma (+250)
        try data.deleteStockMovement(id: m3.id, ctx: ctx)
        #expect(data.stockOnHand(ingredientId: harina.id) == 2250)
    }

    @Test("Validaciones de marca ajena y tipo de salida inválido")
    func purchaseAndStockOutValidations() throws {
        let gen = FixedIdGenerator(prefix: "val")
        let ctx = MutationContext(now: now, newId: { gen.next() })
        var data = KitchenData.empty(deviceId: "dev-test")

        let harina = try data.createIngredient(name: "Harina", baseUnit: .g, ctx: ctx)
        let azucar = try data.createIngredient(name: "Azúcar", baseUnit: .g, ctx: ctx)
        let marcaAzucar = try data.createPresentation(ingredientId: azucar.id, brand: "Zulka", packageQuantity: "1000", ctx: ctx)

        #expect(throws: DomainError.invalidReference(detail: "Esa marca no es de este ingrediente")) {
            try data.recordPurchase(ingredientId: harina.id, presentationId: marcaAzucar.id, packages: 1, ctx: ctx)
        }

        #expect(throws: DomainError.invalidValue(detail: "Tipo de salida no válido")) {
            try data.recordStockOut(ingredientId: harina.id, kind: .purchase, quantity: "100", ctx: ctx)
        }
    }

    @Test("isTracked, inventoryList y ordenamiento por bajo mínimo y nombre")
    func trackedAndInventoryListOrdering() throws {
        let gen = FixedIdGenerator(prefix: "lst")
        let ctx = MutationContext(now: now, newId: { gen.next() })
        var data = KitchenData.empty(deviceId: "dev-test")

        let azucar = try data.createIngredient(name: "Azúcar", baseUnit: .g, ctx: ctx)
        let harina = try data.createIngredient(name: "Harina", baseUnit: .g, ctx: ctx)
        let vainilla = try data.createIngredient(name: "Vainilla", baseUnit: .ml, ctx: ctx)

        // Solo un orderUse no hace tracked
        data.stockMovements.append(
            StockMovement(id: "ou-1", ingredientId: vainilla.id, kind: .orderUse, quantity: "-10", orderId: "ord-x", occurredAt: now, createdAt: now, updatedAt: now)
        )
        #expect(!data.isTracked(ingredientId: vainilla.id))

        // Con mínimo sí es tracked (y está bajo el mínimo porque onHand = 0 < 500)
        try data.setInventorySettings(ingredientId: harina.id, wastePercent: nil, minStock: "500", ctx: ctx)
        #expect(data.isTracked(ingredientId: harina.id))

        // Con compra también es tracked (azúcar con 1000 g, sin mínimo)
        try data.recordPurchase(ingredientId: azucar.id, quantity: "1000", ctx: ctx)
        #expect(data.isTracked(ingredientId: azucar.id))

        let list = data.inventoryList(now: now)
        #expect(list.map(\.id) == [harina.id, azucar.id, vainilla.id])
        #expect(list[0].isBelowMin == true)
        #expect(list[1].isBelowMin == false)
        #expect(list[1].isTracked == true)
        #expect(list[2].isTracked == false)
    }

    @Test("consumeOrderStock y returnOrderStock con subreceta y merma")
    func consumeAndReturnOrderStock() throws {
        let gen = FixedIdGenerator(prefix: "ord")
        let ctx = MutationContext(now: now, newId: { gen.next() })
        var data = KitchenData.empty(deviceId: "dev-test")

        // Nuez con merma 20% y tracked; Sal sin inventario (no tracked)
        let nuez = try data.createIngredient(name: "Nuez", baseUnit: .g, ctx: ctx)
        try data.setInventorySettings(ingredientId: nuez.id, wastePercent: 20, minStock: "500", ctx: ctx)
        try data.recordPurchase(ingredientId: nuez.id, quantity: "1000", ctx: ctx)

        let sal = try data.createIngredient(name: "Sal", baseUnit: .g, ctx: ctx)

        let sub = try data.createRecipe(
            name: "Praliné",
            items: [RecipeItem(kind: .ingredient, refId: nuez.id, quantity: "100")],
            yieldQuantity: "100",
            yieldUnit: .g,
            ctx: ctx
        )
        let pastel = try data.createRecipe(
            name: "Pastel",
            items: [
                RecipeItem(kind: .recipe, refId: sub.id, quantity: "80"), // 80 g de nuez usable -> 100 g gross por tanda
                RecipeItem(kind: .ingredient, refId: sal.id, quantity: "5"),
            ],
            yieldQuantity: "1",
            yieldUnit: .pz,
            ctx: ctx
        )

        let order = try data.createOrder(
            customerName: "Cliente",
            deliveryAt: now,
            items: [OrderItemDraft(recipeId: pastel.id, soldBy: .batch, quantity: "2", unitPriceCents: 10000)],
            ctx: ctx
        )

        // 2 tandas -> 160 g usable -> gross = 160 * 100 / 80 = 200 g
        let consumed = try data.consumeOrderStock(orderId: order.id, ctx: ctx)
        #expect(consumed.count == 1)
        #expect(consumed[0].ingredientId == nuez.id)
        #expect(consumed[0].quantity == "-200")
        #expect(data.stockOnHand(ingredientId: nuez.id) == 800)
        #expect(data.hasConsumedStock(orderId: order.id) == true)

        // Segunda llamada da error
        #expect(throws: DomainError.invalidValue(detail: "Este pedido ya descontó sus ingredientes")) {
            try data.consumeOrderStock(orderId: order.id, ctx: ctx)
        }

        // Regresar ingredientes
        let returnedCount = data.returnOrderStock(orderId: order.id, ctx: ctx)
        #expect(returnedCount == 1)
        #expect(data.stockOnHand(ingredientId: nuez.id) == 1000)
        #expect(data.hasConsumedStock(orderId: order.id) == false)
    }

    @Test("Ida y vuelta por KitchenCoding de StockMovement con kind future_kind")
    func codingRoundTripFutureKind() throws {
        var data = KitchenData.empty(deviceId: "dev-test")
        data.stockMovements.append(
            StockMovement(
                id: "mov-future",
                ingredientId: "ing-1",
                kind: StockMovementKind(rawValue: "future_kind"),
                quantity: "123.45",
                occurredAt: now,
                createdAt: now,
                updatedAt: now
            )
        )

        let encoded = try KitchenCoding.encode(data)
        let decoded = try KitchenCoding.decode(encoded)
        #expect(decoded.stockMovements.count == 1)
        #expect(decoded.stockMovements[0].kind.rawValue == "future_kind")
        #expect(decoded.stockMovements[0].quantity == "123.45")
    }

    @Test("Conteo con varias líneas: sueltos y paquetes por marca")
    func countWithMultipleLines() throws {
        let gen = FixedIdGenerator(prefix: "cnt")
        let ctx = MutationContext(now: now, newId: { gen.next() })
        var data = KitchenData.empty(deviceId: "dev-test")

        let azucar = try data.createIngredient(name: "Azúcar", baseUnit: .g, ctx: ctx)
        let zulka = try data.createPresentation(ingredientId: azucar.id, brand: "Zulka", packageQuantity: "1000", ctx: ctx)
        let harina = try data.createIngredient(name: "Harina", baseUnit: .g, ctx: ctx)
        let ajena = try data.createPresentation(ingredientId: harina.id, brand: "Selecta", packageQuantity: "1000", ctx: ctx)
        let inactiva = try data.createPresentation(ingredientId: azucar.id, brand: "Vieja", packageQuantity: "500", ctx: ctx)
        try data.deletePresentation(id: inactiva.id, ctx: ctx)

        // 500 g sueltos + 2 paquetes de 1 kg = 2500
        let total = try data.countTotalInBase(
            ingredientId: azucar.id,
            looseLines: [CountLooseLine(quantity: "500", unitId: "sys.g")],
            packageLines: [CountPackageLine(presentationId: zulka.id, packages: "2")]
        )
        #expect(total == 2500)

        // Medio paquete = 500
        let medio = try data.countTotalInBase(
            ingredientId: azucar.id, looseLines: [],
            packageLines: [CountPackageLine(presentationId: zulka.id, packages: "0.5")]
        )
        #expect(medio == 500)

        // Se guarda como un solo conteo con el total
        let mov = try data.recordCount(ingredientId: azucar.id, counted: Qty.text(total), ctx: ctx)
        #expect(mov.countedQuantity == "2500")
        #expect(data.stockOnHand(ingredientId: azucar.id) == 2500)
        #expect(data.stockMovements.filter { $0.kind == .count }.count == 1)

        // Cero total válido con una línea en cero
        let cero = try data.countTotalInBase(
            ingredientId: azucar.id,
            looseLines: [CountLooseLine(quantity: "0", unitId: nil)],
            packageLines: []
        )
        #expect(cero == 0)

        // Sin líneas, rechazado
        #expect(throws: DomainError.self) {
            try data.countTotalInBase(ingredientId: azucar.id, looseLines: [], packageLines: [])
        }

        // Marca de otro ingrediente e inactiva
        #expect(throws: DomainError.invalidReference(detail: "Esa marca no es de este ingrediente")) {
            try data.countTotalInBase(
                ingredientId: azucar.id, looseLines: [],
                packageLines: [CountPackageLine(presentationId: ajena.id, packages: "1")]
            )
        }
        #expect(throws: DomainError.invalidReference(detail: "Esa marca no es de este ingrediente")) {
            try data.countTotalInBase(
                ingredientId: azucar.id, looseLines: [],
                packageLines: [CountPackageLine(presentationId: inactiva.id, packages: "1")]
            )
        }

        // Paquetes en cero o negativos
        for bad in ["0", "-1", "10001", "abc"] {
            #expect(throws: DomainError.self) {
                try data.countTotalInBase(
                    ingredientId: azucar.id, looseLines: [],
                    packageLines: [CountPackageLine(presentationId: zulka.id, packages: bad)]
                )
            }
        }

        // Suelto negativo
        #expect(throws: DomainError.self) {
            try data.countTotalInBase(
                ingredientId: azucar.id,
                looseLines: [CountLooseLine(quantity: "-5", unitId: nil)], packageLines: []
            )
        }
    }

    @Test("Conteo con unidades mezcladas en ml")
    func countMixedUnitsMl() throws {
        let gen = FixedIdGenerator(prefix: "mix")
        let ctx = MutationContext(now: now, newId: { gen.next() })
        var data = KitchenData.empty(deviceId: "dev-test")

        let leche = try data.createIngredient(name: "Leche", baseUnit: .ml, ctx: ctx)
        let litro = try data.createPresentation(ingredientId: leche.id, brand: "Lala", packageQuantity: "1000", ctx: ctx)

        let total = try data.countTotalInBase(
            ingredientId: leche.id,
            looseLines: [CountLooseLine(quantity: "300", unitId: "sys.ml")],
            packageLines: [CountPackageLine(presentationId: litro.id, packages: "3")]
        )
        #expect(total == 3300)
    }
}

@Suite("Compras con tienda, a granel con marca y ajustes (K11)")
struct InventoryK11Tests {
    private let now = KitchenCoding.parseDate("2026-12-08T10:00:00.000Z")!

    @Test("Compra con tienda, tienda borrada o inexistente rechazada")
    func purchaseWithSupplier() throws {
        let gen = FixedIdGenerator(prefix: "k11")
        let ctx = MutationContext(now: now, newId: { gen.next() })
        var data = KitchenData.empty(deviceId: "dev-test")
        let harina = try data.createIngredient(name: "Harina", baseUnit: .g, ctx: ctx)
        let tienda = try data.createSupplier(name: "La Central", ctx: ctx)

        let m = try data.recordPurchase(ingredientId: harina.id, quantity: "500", supplierId: tienda.id, ctx: ctx)
        #expect(m.supplierId == tienda.id)
        let sinTienda = try data.recordPurchase(ingredientId: harina.id, quantity: "500", ctx: ctx)
        #expect(sinTienda.supplierId == nil)

        #expect(throws: DomainError.self) {
            try data.recordPurchase(ingredientId: harina.id, quantity: "500", supplierId: "no-existe", ctx: ctx)
        }
        try data.deleteSupplier(id: tienda.id, ctx: ctx)
        #expect(throws: DomainError.self) {
            try data.recordPurchase(ingredientId: harina.id, quantity: "500", supplierId: tienda.id, ctx: ctx)
        }
        // Borrar la tienda no reescribe el movimiento que la menciona.
        #expect(data.stockMovements.first { $0.id == m.id }?.supplierId == tienda.id)
    }

    @Test("Compra a granel con marca y compra por paquetes sin cambios")
    func bulkWithBrand() throws {
        let gen = FixedIdGenerator(prefix: "k11")
        let ctx = MutationContext(now: now, newId: { gen.next() })
        var data = KitchenData.empty(deviceId: "dev-test")
        let harina = try data.createIngredient(name: "Harina", baseUnit: .g, ctx: ctx)
        let otro = try data.createIngredient(name: "Azúcar", baseUnit: .g, ctx: ctx)
        let marca = try data.createPresentation(ingredientId: harina.id, brand: "Selecta", packageQuantity: "1000", ctx: ctx)
        let marcaOtro = try data.createPresentation(ingredientId: otro.id, brand: "Zulka", packageQuantity: "1000", ctx: ctx)

        let granel = try data.recordPurchase(ingredientId: harina.id, presentationId: marca.id, quantity: "1.5", unitId: "sys.kg", ctx: ctx)
        #expect(granel.quantity == "1500")
        #expect(granel.presentationId == marca.id)
        #expect(granel.packages == nil)

        let paquetes = try data.recordPurchase(ingredientId: harina.id, presentationId: marca.id, packages: 2, ctx: ctx)
        #expect(paquetes.quantity == "2000")
        #expect(paquetes.packages == 2)

        #expect(throws: DomainError.self) {
            try data.recordPurchase(ingredientId: harina.id, presentationId: marca.id, ctx: ctx)
        }
        #expect(throws: DomainError.self) {
            try data.recordPurchase(ingredientId: harina.id, presentationId: marcaOtro.id, quantity: "100", ctx: ctx)
        }
    }

    @Test("Ajustes suman o restan; merma solo resta; cantidad cero rechazada")
    func adjustments() throws {
        let gen = FixedIdGenerator(prefix: "k11")
        let ctx = MutationContext(now: now, newId: { gen.next() })
        var data = KitchenData.empty(deviceId: "dev-test")
        let harina = try data.createIngredient(name: "Harina", baseUnit: .g, ctx: ctx)
        try data.recordPurchase(ingredientId: harina.id, quantity: "1000", ctx: ctx)

        let suma = try data.recordAdjustment(ingredientId: harina.id, kind: .adjustment, direction: .add, quantity: "100", ctx: ctx)
        #expect(suma.quantity == "100")
        #expect(suma.kind == .adjustment)
        #expect(data.stockOnHand(ingredientId: harina.id) == 1100)

        let resta = try data.recordAdjustment(ingredientId: harina.id, kind: .adjustment, direction: .subtract, quantity: "0.08", unitId: "sys.kg", ctx: ctx)
        #expect(resta.quantity == "-80")
        #expect(data.stockOnHand(ingredientId: harina.id) == 1020)

        let merma = try data.recordAdjustment(ingredientId: harina.id, kind: .waste, direction: .subtract, quantity: "20", ctx: ctx)
        #expect(merma.quantity == "-20")
        #expect(data.stockOnHand(ingredientId: harina.id) == 1000)

        #expect(throws: DomainError.self) {
            try data.recordAdjustment(ingredientId: harina.id, kind: .waste, direction: .add, quantity: "10", ctx: ctx)
        }
        #expect(throws: DomainError.self) {
            try data.recordAdjustment(ingredientId: harina.id, kind: .externalUse, direction: .add, quantity: "10", ctx: ctx)
        }
        #expect(throws: DomainError.self) {
            try data.recordAdjustment(ingredientId: harina.id, kind: .adjustment, direction: .add, quantity: "0", ctx: ctx)
        }
        #expect(data.stockOnHand(ingredientId: harina.id) == 1000)
    }

    // MARK: K12 conteo con origen de la diferencia

    private func k12Setup() throws -> (KitchenData, MutationContext, String, String) {
        let gen = FixedIdGenerator(prefix: "k12")
        let ctx = MutationContext(now: now, newId: { gen.next() })
        var data = KitchenData.empty(deviceId: "dev-test")
        let harina = try data.createIngredient(name: "Harina", baseUnit: .g, ctx: ctx)
        let marca = try data.createPresentation(ingredientId: harina.id, brand: "Selecta", packageQuantity: "1000", ctx: ctx)
        try data.recordPurchase(ingredientId: harina.id, quantity: "1000", ctx: ctx)
        return (data, ctx, harina.id, marca.id)
    }

    @Test("Conteo con orígenes que suman la diferencia")
    func countSourcesSumDifference() throws {
        var (data, ctx, ing, marca) = try k12Setup()
        let m = try data.recordCount(ingredientId: ing, counted: "1020", sources: [
            CountSourceInput(reason: .givenExtra, quantity: "10"),
            CountSourceInput(reason: .leftover, presentationId: marca, quantity: "0.01", unitId: "sys.kg")
        ], ctx: ctx)
        #expect(m.quantity == "20")
        #expect(m.countedQuantity == "1020")
        #expect(m.sources?.count == 2)
        #expect(m.sources?[0].quantity == "10")
        #expect(m.sources?[0].presentationId == nil)
        #expect(m.sources?[1].quantity == "10")
        #expect(m.sources?[1].presentationId == marca)
    }

    @Test("Conteo con suma menor es válido; lista vacía equivale a nulo")
    func countSourcesLessAndEmpty() throws {
        var (data, ctx, ing, _) = try k12Setup()
        let m = try data.recordCount(ingredientId: ing, counted: "900", sources: [
            CountSourceInput(reason: .waste, quantity: "40")
        ], ctx: ctx)
        #expect(m.quantity == "-100")
        #expect(m.sources?.count == 1)
        let vacio = try data.recordCount(ingredientId: ing, counted: "950", sources: [], ctx: ctx)
        #expect(vacio.sources == nil)
    }

    @Test("Conteo con orígenes inválidos se rechaza y no guarda nada")
    func countSourcesRejected() throws {
        var (data, ctx, ing, marca) = try k12Setup()
        let otro = try data.createIngredient(name: "Azúcar", baseUnit: .g, ctx: ctx)
        let marcaOtro = try data.createPresentation(ingredientId: otro.id, brand: "Zulka", packageQuantity: "1000", ctx: ctx)
        let before = data.stockMovements.count

        // suma mayor
        #expect(throws: DomainError.self) {
            try data.recordCount(ingredientId: ing, counted: "1020", sources: [
                CountSourceInput(reason: .givenExtra, quantity: "21")
            ], ctx: ctx)
        }
        // motivo incoherente con el signo
        #expect(throws: DomainError.self) {
            try data.recordCount(ingredientId: ing, counted: "1020", sources: [
                CountSourceInput(reason: .waste, quantity: "5")
            ], ctx: ctx)
        }
        #expect(throws: DomainError.self) {
            try data.recordCount(ingredientId: ing, counted: "980", sources: [
                CountSourceInput(reason: .leftover, quantity: "5")
            ], ctx: ctx)
        }
        // diferencia cero
        #expect(throws: DomainError.self) {
            try data.recordCount(ingredientId: ing, counted: "1000", sources: [
                CountSourceInput(reason: .other, quantity: "5")
            ], ctx: ctx)
        }
        // marca de otro ingrediente
        #expect(throws: DomainError.self) {
            try data.recordCount(ingredientId: ing, counted: "1020", sources: [
                CountSourceInput(reason: .leftover, presentationId: marcaOtro.id, quantity: "5")
            ], ctx: ctx)
        }
        // cantidad cero o negativa
        #expect(throws: DomainError.self) {
            try data.recordCount(ingredientId: ing, counted: "1020", sources: [
                CountSourceInput(reason: .givenExtra, presentationId: marca, quantity: "0")
            ], ctx: ctx)
        }
        #expect(throws: DomainError.self) {
            try data.recordCount(ingredientId: ing, counted: "1020", sources: [
                CountSourceInput(reason: .givenExtra, quantity: "-5")
            ], ctx: ctx)
        }
        #expect(data.stockMovements.count == before)
    }

    @Test("Conteo sin orígenes igual que antes; el stock es el mismo con o sin orígenes")
    func countWithoutSourcesAndSameStock() throws {
        var (a, ctx, ing, _) = try k12Setup()
        var (b, ctxB, ingB, _) = try k12Setup()
        let sin = try a.recordCount(ingredientId: ing, counted: "1020", ctx: ctx)
        let con = try b.recordCount(ingredientId: ingB, counted: "1020", sources: [
            CountSourceInput(reason: .givenExtra, quantity: "20")
        ], ctx: ctxB)
        #expect(sin.sources == nil)
        #expect(sin.quantity == con.quantity)
        #expect(a.stockOnHand(ingredientId: ing) == 1020)
        #expect(b.stockOnHand(ingredientId: ingB) == 1020)
    }

    @Test("Un respaldo viejo se lee con sources nulo")
    func oldBackupHasNilSources() throws {
        let (data, _, _, _) = try k12Setup()
        let decoded = try KitchenCoding.decode(KitchenCoding.encode(data))
        #expect(decoded.stockMovements.allSatisfy { $0.sources == nil })
        let text = String(decoding: try KitchenCoding.encode(data), as: UTF8.self)
        #expect(!text.contains("sources"))
    }
}

struct InventoryK13Tests {
    private let now = KitchenCoding.parseDate("2026-12-08T10:00:00.000Z")!

    private struct World {
        var data: KitchenData
        var ctx: MutationContext
        var leche: Ingredient
        var lala: Presentation
        var nutri: Presentation
        var pastel: Recipe
        var frappe: Recipe
        var order: Order
    }

    private func world(pastelPin: Bool = true, frappePin: Bool = true) throws -> World {
        let gen = FixedIdGenerator(prefix: "k13")
        let ctx = MutationContext(now: now, newId: { gen.next() })
        var data = KitchenData.empty(deviceId: "dev-test")
        let leche = try data.createIngredient(name: "Leche", baseUnit: .ml, ctx: ctx)
        let lala = try data.createPresentation(ingredientId: leche.id, brand: "Lala", packageQuantity: "1000", ctx: ctx)
        let nutri = try data.createPresentation(ingredientId: leche.id, brand: "Nutrileche", packageQuantity: "1000", ctx: ctx)
        try data.recordPurchase(ingredientId: leche.id, quantity: "5000", ctx: ctx)
        let pastel = try data.createRecipe(
            name: "Pastel",
            items: [RecipeItem(kind: .ingredient, refId: leche.id, quantity: "200", pinnedPresentationId: pastelPin ? lala.id : nil)],
            yieldQuantity: "1", yieldUnit: .pz, ctx: ctx)
        let frappe = try data.createRecipe(
            name: "Frappé",
            items: [RecipeItem(kind: .ingredient, refId: leche.id, quantity: "300", pinnedPresentationId: frappePin ? nutri.id : nil)],
            yieldQuantity: "1", yieldUnit: .pz, ctx: ctx)
        let order = try data.createOrder(
            customerName: "Cliente", deliveryAt: now,
            items: [OrderItemDraft(recipeId: pastel.id, soldBy: .batch, quantity: "1", unitPriceCents: 10000),
                    OrderItemDraft(recipeId: frappe.id, soldBy: .batch, quantity: "1", unitPriceCents: 5000)],
            ctx: ctx)
        return World(data: data, ctx: ctx, leche: leche, lala: lala, nutri: nutri, pastel: pastel, frappe: frappe, order: order)
    }

    @Test("Plan con dos recetas y marcas distintas")
    func planTwoRecipes() throws {
        let w = try world()
        let plan = w.data.orderStockPlan(orderId: w.order.id)
        #expect(plan.count == 2)
        let p = try #require(plan.first { $0.recipeId == w.pastel.id })
        #expect(p.presentationId == w.lala.id && p.quantity == "200")
        let f = try #require(plan.first { $0.recipeId == w.frappe.id })
        #expect(f.presentationId == w.nutri.id && f.quantity == "300")
    }

    @Test("Plan con la marca vigente y con una marca fijada distinta")
    func planCurrentAndPinned() throws {
        var w = try world(pastelPin: false, frappePin: false)
        let current = w.data.costingIndex().currentPresentation(for: w.leche.id)?.presentation.id
        let plan = w.data.orderStockPlan(orderId: w.order.id)
        #expect(plan.allSatisfy { $0.presentationId == current })
        // Con una sola receta fijada distinta de la vigente.
        w = try world(pastelPin: true, frappePin: false)
        let p2 = w.data.orderStockPlan(orderId: w.order.id)
        #expect(p2.first { $0.recipeId == w.pastel.id }?.presentationId == w.lala.id)
        #expect(p2.first { $0.recipeId == w.frappe.id }?.presentationId == w.data.costingIndex().currentPresentation(for: w.leche.id)?.presentation.id)
    }

    @Test("Un ingrediente sin marca tiene fuente nula y la suma coincide con la vista previa")
    func planNoBrandAndInvariant() throws {
        let gen = FixedIdGenerator(prefix: "k13b")
        let ctx = MutationContext(now: now, newId: { gen.next() })
        var data = KitchenData.empty(deviceId: "dev-test")
        let nuez = try data.createIngredient(name: "Nuez", baseUnit: .g, ctx: ctx)
        try data.setInventorySettings(ingredientId: nuez.id, wastePercent: 20, minStock: "500", ctx: ctx)
        try data.recordPurchase(ingredientId: nuez.id, quantity: "1000", ctx: ctx)
        let a = try data.createRecipe(name: "A", items: [RecipeItem(kind: .ingredient, refId: nuez.id, quantity: "33.3333")],
                                      yieldQuantity: "1", yieldUnit: .pz, ctx: ctx)
        let b = try data.createRecipe(name: "B", items: [RecipeItem(kind: .ingredient, refId: nuez.id, quantity: "11.1111")],
                                      yieldQuantity: "1", yieldUnit: .pz, ctx: ctx)
        let order = try data.createOrder(
            customerName: "C", deliveryAt: now,
            items: [OrderItemDraft(recipeId: a.id, soldBy: .batch, quantity: "1", unitPriceCents: 100),
                    OrderItemDraft(recipeId: b.id, soldBy: .batch, quantity: "1", unitPriceCents: 100)],
            ctx: ctx)
        let plan = data.orderStockPlan(orderId: order.id)
        #expect(plan.count == 2 && plan.allSatisfy { $0.presentationId == nil })
        let sum = plan.reduce(Decimal(0)) { $0 + (Qty.decimal($1.quantity) ?? 0) }
        let preview = try #require(data.orderStockPreview(orderId: order.id).first)
        #expect(sum == Qty.decimal(preview.gross))
    }

    @Test("consumeOrderStock con dos fuentes crea dos movimientos con uses")
    func consumeTwoSources() throws {
        var w = try world()
        let moves = try w.data.consumeOrderStock(orderId: w.order.id, ctx: w.ctx)
        #expect(moves.count == 2)
        let lala = try #require(moves.first { $0.presentationId == w.lala.id })
        #expect(lala.quantity == "-200" && lala.uses == [StockUse(recipeId: w.pastel.id, recipeName: "Pastel", quantity: "200")])
        let nutri = try #require(moves.first { $0.presentationId == w.nutri.id })
        #expect(nutri.quantity == "-300" && nutri.uses?.first?.recipeName == "Frappé")
        #expect(w.data.stockOnHand(ingredientId: w.leche.id) == 4500)
        #expect(throws: DomainError.invalidValue(detail: "Este pedido ya descontó sus ingredientes")) {
            try w.data.consumeOrderStock(orderId: w.order.id, ctx: w.ctx)
        }
        #expect(w.data.returnOrderStock(orderId: w.order.id, ctx: w.ctx) == 2)
        #expect(w.data.stockOnHand(ingredientId: w.leche.id) == 5000)
    }

    @Test("Misma marca en dos recetas da un solo movimiento con dos uses")
    func sameBrandOneMovement() throws {
        var w = try world(pastelPin: true, frappePin: false)
        let alloc = [StockAllocation(ingredientId: w.leche.id, recipeId: w.frappe.id, presentationId: w.lala.id)]
        let moves = try w.data.consumeOrderStock(orderId: w.order.id, allocations: alloc, ctx: w.ctx)
        #expect(moves.count == 1)
        #expect(moves[0].quantity == "-500" && moves[0].uses?.count == 2)
    }

    @Test("Las elecciones cambian la fuente y se validan")
    func allocations() throws {
        var w = try world()
        let granel = [StockAllocation(ingredientId: w.leche.id, recipeId: w.pastel.id, presentationId: nil)]
        let moves = try w.data.consumeOrderStock(orderId: w.order.id, allocations: granel, ctx: w.ctx)
        #expect(moves.count == 2)
        #expect(moves.first { $0.uses?.first?.recipeId == w.pastel.id }?.presentationId == nil)

        var v = try world()
        let otro = try v.data.createIngredient(name: "Azúcar", baseUnit: .g, ctx: v.ctx)
        let ajena = try v.data.createPresentation(ingredientId: otro.id, brand: "Zulka", packageQuantity: "1000", ctx: v.ctx)
        #expect(throws: DomainError.invalidReference(detail: "Esa marca no es de este ingrediente")) {
            try v.data.consumeOrderStock(orderId: v.order.id,
                allocations: [StockAllocation(ingredientId: v.leche.id, recipeId: v.pastel.id, presentationId: ajena.id)], ctx: v.ctx)
        }
        #expect(throws: DomainError.self) {
            try v.data.consumeOrderStock(orderId: v.order.id,
                allocations: [StockAllocation(ingredientId: v.leche.id, recipeId: "no-existe", presentationId: nil)], ctx: v.ctx)
        }
        #expect(v.data.stockMovements.filter { $0.kind == .orderUse }.isEmpty)
    }

    @Test("Ajuste con marca válida y con marca de otro ingrediente")
    func adjustmentWithBrand() throws {
        var w = try world()
        let m = try w.data.recordAdjustment(ingredientId: w.leche.id, kind: .waste, direction: .subtract,
                                            quantity: "100", presentationId: w.lala.id, ctx: w.ctx)
        #expect(m.presentationId == w.lala.id)
        let otro = try w.data.createIngredient(name: "Azúcar", baseUnit: .g, ctx: w.ctx)
        let ajena = try w.data.createPresentation(ingredientId: otro.id, brand: "Zulka", packageQuantity: "1000", ctx: w.ctx)
        #expect(throws: DomainError.invalidReference(detail: "Esa marca no es de este ingrediente")) {
            try w.data.recordAdjustment(ingredientId: w.leche.id, kind: .waste, direction: .subtract,
                                        quantity: "100", presentationId: ajena.id, ctx: w.ctx)
        }
    }

    @Test("Un respaldo sin uses se lee con uses nulo")
    func oldBackupHasNilUses() throws {
        var w = try world()
        _ = try w.data.recordAdjustment(ingredientId: w.leche.id, kind: .waste, direction: .subtract, quantity: "10", ctx: w.ctx)
        let decoded = try KitchenCoding.decode(KitchenCoding.encode(w.data))
        #expect(decoded.stockMovements.allSatisfy { $0.uses == nil })
        #expect(!String(decoding: try KitchenCoding.encode(w.data), as: UTF8.self).contains("uses"))
    }
}

@Suite("K14: inventario por fuente, historial de uso y conteo por fuente")
struct SourceStockTests {
    private let base = KitchenCoding.parseDate("2026-12-01T10:00:00.000Z")!
    private let ing = "ing-leche"

    private func at(_ minutes: Int) -> Date { base.addingTimeInterval(Double(minutes) * 60) }

    private func mov(_ id: String, _ kind: StockMovementKind, _ qty: String, min: Int, pres: String? = nil,
                     order: String? = nil, counted: String? = nil, sources: [StockSource]? = nil,
                     uses: [StockUse]? = nil, counts: [StockCounted]? = nil, deleted: Bool = false) -> StockMovement {
        StockMovement(id: id, ingredientId: ing, kind: kind, quantity: qty, countedQuantity: counted,
                      presentationId: pres, orderId: order, occurredAt: at(min), createdAt: at(min),
                      updatedAt: at(min), deletedAt: deleted ? at(min) : nil,
                      sources: sources, uses: uses, counts: counts)
    }

    private func data(_ movs: [StockMovement]) -> KitchenData {
        var d = KitchenData.empty(deviceId: "dev-test")
        d.stockMovements = movs
        return d
    }

    private func balances(_ d: KitchenData) -> [String: Decimal] {
        var out: [String: Decimal] = [:]
        for row in d.stockBySource(ingredientId: ing) { out[row.presentationId ?? "bulk"] = row.expected }
        return out
    }

    private func expectInvariant(_ d: KitchenData) {
        let sum = d.stockBySource(ingredientId: ing).reduce(Decimal(0)) { $0 + $1.expected }
        #expect(sum == d.stockOnHand(ingredientId: ing))
    }

    @Test("Compras de dos marcas y a granel")
    func purchases() {
        let d = data([
            mov("a", .purchase, "1000", min: 0, pres: "lala"),
            mov("b", .purchase, "2000", min: 1, pres: "nutri"),
            mov("c", .purchase, "500", min: 2),
        ])
        #expect(balances(d) == ["lala": 1000, "nutri": 2000, "bulk": 500])
        #expect(d.stockBySource(ingredientId: ing).map(\.presentationId) == ["lala", "nutri", nil])
        expectInvariant(d)
    }

    @Test("Descuentos de K13 por marca")
    func k13Uses() {
        let d = data([
            mov("a", .purchase, "1000", min: 0, pres: "lala"),
            mov("b", .purchase, "2000", min: 1, pres: "nutri"),
            mov("c", .orderUse, "-300", min: 2, pres: "lala", order: "o1", uses: [StockUse(recipeId: "r", recipeName: "R", quantity: "300")]),
            mov("d", .orderUse, "-100", min: 3, order: "o1", uses: [StockUse(recipeId: "r", recipeName: "R", quantity: "100")]),
        ])
        // El descuento sin marca (100) deja la fuente nula negativa y se cubre desde la marca más vieja.
        #expect(balances(d) == ["lala": 600, "nutri": 2000, "bulk": 0])
        expectInvariant(d)
    }

    @Test("Descuento antiguo sin uses: primero entra primero sale, aproximado")
    func oldOrderUse() {
        let d = data([
            mov("a", .purchase, "1000", min: 0, pres: "lala"),
            mov("b", .purchase, "2000", min: 1, pres: "nutri"),
            mov("c", .orderUse, "-1500", min: 2, order: "o1"),
        ])
        #expect(balances(d) == ["lala": 0, "nutri": 1500, "bulk": 0])
        let rows = d.stockBySource(ingredientId: ing)
        #expect(rows.first { $0.presentationId == "lala" }?.isApproximate == true)
        #expect(rows.first { $0.presentationId == "nutri" }?.isApproximate == true)
        expectInvariant(d)
    }

    @Test("Ajuste a una marca y salida sin marca cubierta desde otra fuente")
    func adjustmentAndCover() {
        var d = data([
            mov("a", .purchase, "1000", min: 0, pres: "lala"),
            mov("b", .adjustment, "-200", min: 1, pres: "lala"),
        ])
        #expect(balances(d)["lala"] == 800)
        expectInvariant(d)
        // Una merma sin marca: la fuente nula se quedaría negativa y se cubre desde la marca.
        d.stockMovements.append(mov("c", .waste, "-300", min: 2))
        #expect(balances(d) == ["lala": 500, "bulk": 0])
        #expect(d.stockBySource(ingredientId: ing).first { $0.presentationId == "lala" }?.isApproximate == true)
        expectInvariant(d)
        // Y si ya no queda nada, el faltante queda en la nula.
        d.stockMovements.append(mov("e", .externalUse, "-800", min: 3))
        #expect(balances(d) == ["lala": 0, "bulk": -300])
        expectInvariant(d)
    }

    @Test("Conteo por fuente fija los saldos")
    func countWithCounts() {
        let d = data([
            mov("a", .purchase, "1000", min: 0, pres: "lala"),
            mov("b", .purchase, "500", min: 1),
            mov("c", .count, "-300", min: 2, counted: "1200",
                counts: [StockCounted(presentationId: "lala", quantity: "700"), StockCounted(presentationId: nil, quantity: "500")]),
        ])
        #expect(balances(d) == ["lala": 700, "bulk": 500])
        expectInvariant(d)
    }

    @Test("Conteo sin counts reparte con los orígenes de K12")
    func countWithSources() {
        let d = data([
            mov("a", .purchase, "1000", min: 0, pres: "lala"),
            mov("b", .purchase, "1000", min: 1, pres: "nutri"),
            mov("c", .count, "-300", min: 2, counted: "1700",
                sources: [StockSource(reason: .waste, presentationId: "nutri", quantity: "100"),
                          StockSource(reason: .used, quantity: "50")]),
            mov("d", .count, "40", min: 3, counted: "1740",
                sources: [StockSource(reason: .leftover, presentationId: "lala", quantity: "10")]),
        ])
        // c: nutri -100; lo "usado" sin marca (50) se cubre desde lala; sin explicar -150 sale FIFO de lala.
        // d: lala +10 y lo no explicado +30 a la fuente nula.
        #expect(balances(d) == ["lala": 810, "nutri": 900, "bulk": 30])
        expectInvariant(d)
    }

    @Test("Un saldo que se volvería negativo se cubre desde otra fuente")
    func negativeCovered() {
        let d = data([
            mov("a", .purchase, "100", min: 0, pres: "lala"),
            mov("b", .purchase, "500", min: 1, pres: "nutri"),
            mov("c", .orderUse, "-300", min: 2, pres: "lala", order: "o1", uses: [StockUse(recipeId: "r", recipeName: "R", quantity: "300")]),
        ])
        #expect(balances(d) == ["lala": 0, "nutri": 300, "bulk": 0])
        #expect(d.stockBySource(ingredientId: ing).first { $0.presentationId == "nutri" }?.isApproximate == true)
        expectInvariant(d)
    }

    @Test("Movimientos borrados no cuentan y la nula siempre sale")
    func deletedAndBulkAlways() {
        let d = data([mov("a", .purchase, "100", min: 0, pres: "lala", deleted: true)])
        let rows = d.stockBySource(ingredientId: ing)
        #expect(rows.count == 1 && rows[0].presentationId == nil && rows[0].expected == 0)
    }

    @Test("Historial de uso por receta y marca")
    func usage() {
        func use(_ id: String, _ q: String, min: Int, pres: String?, order: String, recipe: String, name: String, deleted: Bool = false) -> StockMovement {
            mov(id, .orderUse, "-" + q, min: min, pres: pres, order: order,
                uses: [StockUse(recipeId: recipe, recipeName: name, quantity: q)], deleted: deleted)
        }
        let d = data([
            use("a", "200", min: 1, pres: "lala", order: "o1", recipe: "pastel", name: "Pastel"),
            use("b", "300", min: 1, pres: "nutri", order: "o1", recipe: "frappe", name: "Frappé"),
            use("c", "250", min: 5, pres: "lala", order: "o2", recipe: "pastel", name: "Pastel"),
            use("d", "100", min: 6, pres: "nutri", order: "o3", recipe: "pastel", name: "Pastel"),
            use("e", "999", min: 7, pres: "lala", order: "o4", recipe: "pastel", name: "Pastel", deleted: true),
            mov("f", .waste, "-50", min: 8),
            mov("g", .orderUse, "-80", min: 0, order: "o0"),
        ])
        let result = d.usageHistory(ingredientId: ing)
        #expect(result.map(\.recipeId) == ["pastel", "frappe", nil])
        let pastel = result[0]
        #expect(pastel.total == 550 && pastel.orderCount == 3 && pastel.lastUsedAt == at(6))
        #expect(pastel.brands.map(\.presentationId) == ["lala", "nutri"])
        #expect(pastel.brands[0].total == 450 && pastel.brands[0].orderCount == 2 && pastel.brands[0].lastUsedAt == at(5))
        #expect(pastel.brands[0].uses.map(\.movementId) == ["c", "a"])
        #expect(result[1].total == 300 && result[1].brands[0].presentationId == "nutri")
        #expect(result[2].recipeName == "Sin detalle de receta" && result[2].total == 80 && result[2].brands[0].presentationId == nil)
    }

    @Test("recordCount con countedBySource")
    func recordCountBySource() throws {
        let gen = FixedIdGenerator(prefix: "cs")
        let ctx = MutationContext(now: base, newId: { gen.next() })
        var d = KitchenData.empty(deviceId: "dev-test")
        let leche = try d.createIngredient(name: "Leche", baseUnit: .ml, ctx: ctx)
        let otra = try d.createIngredient(name: "Crema", baseUnit: .ml, ctx: ctx)
        let lala = try d.createPresentation(ingredientId: leche.id, brand: "Lala", packageQuantity: "1000", ctx: ctx)
        let ajena = try d.createPresentation(ingredientId: otra.id, brand: "Otra", packageQuantity: "1000", ctx: ctx)
        _ = try d.recordPurchase(ingredientId: leche.id, presentationId: lala.id, packages: 2, ctx: ctx)

        // Sin el parámetro: igual que antes.
        var plain = d
        let m0 = try plain.recordCount(ingredientId: leche.id, counted: "1500", ctx: ctx)
        #expect(m0.counts == nil && m0.quantity == "-500")

        let m = try d.recordCount(ingredientId: leche.id, counted: "1500", countedBySource: [
            CountBySourceInput(presentationId: lala.id, quantity: "1", unitId: "sys.l"),
            CountBySourceInput(presentationId: nil, quantity: "500"),
        ], ctx: ctx)
        #expect(m.quantity == "-500" && m.countedQuantity == "1500")
        #expect(m.counts == [StockCounted(presentationId: lala.id, quantity: "1000"), StockCounted(presentationId: nil, quantity: "500")])
        let rows = d.stockBySource(ingredientId: leche.id)
        #expect(rows.first { $0.presentationId == lala.id }?.expected == 1000)
        #expect(rows.first { $0.presentationId == nil }?.expected == 500)
        #expect(rows.reduce(Decimal(0)) { $0 + $1.expected } == d.stockOnHand(ingredientId: leche.id))

        // La suma no coincide con counted: se rechaza y no guarda nada.
        var bad = d
        let before = bad.stockMovements.count
        #expect(throws: DomainError.self) {
            try bad.recordCount(ingredientId: leche.id, counted: "1500", countedBySource: [
                CountBySourceInput(presentationId: lala.id, quantity: "1000"),
                CountBySourceInput(presentationId: nil, quantity: "400"),
            ], ctx: ctx)
        }
        #expect(bad.stockMovements.count == before)
        // Marca ajena.
        #expect(throws: DomainError.self) {
            try bad.recordCount(ingredientId: leche.id, counted: "1000", countedBySource: [
                CountBySourceInput(presentationId: ajena.id, quantity: "1000"),
            ], ctx: ctx)
        }
        // Fuente repetida.
        #expect(throws: DomainError.self) {
            try bad.recordCount(ingredientId: leche.id, counted: "1000", countedBySource: [
                CountBySourceInput(presentationId: lala.id, quantity: "500"),
                CountBySourceInput(presentationId: lala.id, quantity: "500"),
            ], ctx: ctx)
        }
        // Cantidad negativa.
        #expect(throws: DomainError.self) {
            try bad.recordCount(ingredientId: leche.id, counted: "1000", countedBySource: [
                CountBySourceInput(presentationId: lala.id, quantity: "-500"),
                CountBySourceInput(presentationId: nil, quantity: "1500"),
            ], ctx: ctx)
        }
    }
}

@Suite("K15: serie de tiempo de un ingrediente")
struct StockTimelineTests {
    private let ing = "ing-leche"
    private let tz = TimeZone(identifier: "America/Mexico_City")!

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12, _ mi: Int = 0) -> Date {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = tz
        return c.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: mi))!
    }

    private func mov(_ id: String, _ kind: StockMovementKind, _ qty: String, _ when: Date, pres: String? = nil,
                     uses: [StockUse]? = nil, deleted: Bool = false) -> StockMovement {
        StockMovement(id: id, ingredientId: ing, kind: kind, quantity: qty, presentationId: pres,
                      occurredAt: when, createdAt: when, updatedAt: when, deletedAt: deleted ? when : nil, uses: uses)
    }

    private func data(_ movs: [StockMovement]) -> KitchenData {
        var d = KitchenData.empty(deviceId: "dev-test")
        d.settings.timezone = "America/Mexico_City"
        d.stockMovements = movs
        return d
    }

    private func use(_ q: String) -> [StockUse] { [StockUse(recipeId: "r1", recipeName: "Flan", quantity: q)] }

    private func usage(_ p: StockTimelinePoint, _ s: String?) -> Decimal {
        p.uses.first { $0.presentationId == s }?.quantity ?? 0
    }
    private func level(_ p: StockTimelinePoint, _ s: String?) -> Decimal {
        p.levels.first { $0.presentationId == s }?.level ?? 0
    }

    private var scenario: KitchenData {
        data([
            mov("m1", .purchase, "1000", date(2026, 11, 29, 9), pres: "lala"),
            mov("m2", .purchase, "2000", date(2026, 11, 30, 23, 59), pres: "nutri"),
            mov("m3", .orderUse, "-300", date(2026, 12, 1, 0, 1), pres: "lala", uses: use("300")),
            mov("m4", .orderUse, "-200", date(2026, 12, 3, 10), pres: "nutri", uses: use("200")),
            mov("m5", .orderUse, "-50", date(2026, 12, 3, 11)),
            mov("m6", .orderUse, "-999", date(2026, 12, 3, 12), pres: "lala", uses: use("999"), deleted: true),
        ])
    }

    @Test("Por día con límites en la zona del negocio")
    func daily() {
        let now = date(2026, 12, 4, 15)
        let t = scenario.stockTimeline(ingredientId: ing, granularity: .day, periods: 5, now: now)
        #expect(t.points.count == 5)
        #expect(t.points[0].start == date(2026, 11, 30, 0))
        #expect(t.points[4].start == date(2026, 12, 4, 0) && t.points[4].end == now)
        // 23:59 del 30 pertenece al 30; 00:01 del 1 al 1.
        #expect(usage(t.points[1], "lala") == 300 && usage(t.points[0], "lala") == 0)
        #expect(level(t.points[0], "nutri") == 2000)
        #expect(level(t.points[0], "lala") == 1000)
        #expect(level(t.points[1], "lala") == 700)
        // Uso por fuente y descuento viejo en la fuente nula.
        #expect(usage(t.points[3], "nutri") == 200)
        #expect(t.sources == ["lala", "nutri", nil])
        // Sin movimientos conserva el nivel y uso cero.
        #expect(t.points[2].uses.isEmpty)
        #expect(level(t.points[2], "lala") == level(t.points[1], "lala"))
        #expect(level(t.points[4], "nutri") == level(t.points[3], "nutri"))
    }

    @Test("Por semana y por mes")
    func weeklyAndMonthly() {
        let now = date(2026, 12, 4, 15)
        let m = scenario.stockTimeline(ingredientId: ing, granularity: .month, periods: 2, now: now)
        #expect(m.points[0].start == date(2026, 11, 1, 0) && m.points[1].start == date(2026, 12, 1, 0))
        #expect(usage(m.points[0], "lala") == 0 && usage(m.points[1], "lala") == 300)
        #expect(level(m.points[0], "lala") == 1000 && level(m.points[0], "nutri") == 2000)

        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        cal.locale = Locale(identifier: "es_MX")
        let w = scenario.stockTimeline(ingredientId: ing, granularity: .week, periods: 2, now: now)
        #expect(w.points.count == 2)
        #expect(cal.component(.weekday, from: w.points[1].start) == cal.firstWeekday)
        #expect(w.points[1].start <= now && w.points[1].end == now)
        #expect(w.points[0].start < w.points[1].start)
    }

    @Test("Nivel al cierre coincide con stockBySource y suma stockOnHand")
    func levelsMatch() {
        let d = scenario
        let t = d.stockTimeline(ingredientId: ing, granularity: .day, periods: 6, now: date(2026, 12, 4, 15))
        for p in t.points {
            let rows = d.stockBySource(ingredientId: ing, asOf: p.end)
            for row in rows where row.expected != 0 { #expect(level(p, row.presentationId) == row.expected) }
            var upTo = d
            upTo.stockMovements = d.stockMovements.filter { $0.occurredAt <= p.end }
            #expect(p.levels.reduce(Decimal(0)) { $0 + $1.level } == upTo.stockOnHand(ingredientId: ing))
        }
    }

    @Test("Descuento anterior a K13 cae en la fuente nula")
    func legacyUse() {
        let t = scenario.stockTimeline(ingredientId: ing, granularity: .day, periods: 3, now: date(2026, 12, 4, 15))
        #expect(usage(t.points[1], nil) == 50)
    }

    @Test("Ingrediente sin movimientos")
    func empty() {
        let t = data([]).stockTimeline(ingredientId: ing, granularity: .week, periods: 4, now: date(2026, 12, 4))
        #expect(t.points.count == 4 && t.sources.isEmpty)
        #expect(t.points.allSatisfy { $0.uses.isEmpty && $0.levels.isEmpty })
    }

    @Test("stockBySource sin asOf es idéntico y con asOf ignora lo posterior")
    func asOfParameter() {
        let d = scenario
        #expect(d.stockBySource(ingredientId: ing) == d.stockBySource(ingredientId: ing, asOf: nil))
        let early = d.stockBySource(ingredientId: ing, asOf: date(2026, 11, 29, 10))
        #expect(early.first { $0.presentationId == "lala" }?.expected == 1000)
        #expect(early.first { $0.presentationId == "nutri" } == nil)
    }

    @Test("Rendimiento con 2,000 movimientos")
    func performance() {
        var movs: [StockMovement] = [mov("p0", .purchase, "100000", date(2026, 1, 1), pres: "lala")]
        for i in 1...2000 {
            movs.append(mov("p\(i)", .orderUse, "-1", date(2026, 11, 1).addingTimeInterval(Double(i) * 1200),
                            pres: "lala", uses: use("1")))
        }
        let d = data(movs)
        let started = Date()
        let t = d.stockTimeline(ingredientId: ing, granularity: .day, periods: 14, now: date(2026, 12, 4, 15))
        #expect(t.points.count == 14)
        #expect(Date().timeIntervalSince(started) < 3)
    }
}
