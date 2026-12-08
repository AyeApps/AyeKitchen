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
