import Foundation
import Testing
@testable import KitchenDomain

@Suite("Lista de compras, modo compras y cambios de costo (K10)")
struct ShoppingTests {
    private let now = KitchenCoding.parseDate("2026-11-27T10:00:00.000Z")!

    @Test("ingredientNeeds con tandas completas, subreceta al 50% y línea no convertible en unresolved")
    func ingredientNeedsWithWholeBatchesSubrecipeAndUnresolved() throws {
        let gen = FixedIdGenerator(prefix: "need")
        let ctx = MutationContext(now: now, newId: { gen.next() })
        var data = KitchenData.empty(deviceId: "dev-test")

        let harina = try data.createIngredient(name: "Harina", baseUnit: .g, ctx: ctx)
        let azucar = try data.createIngredient(name: "Azúcar", baseUnit: .g, ctx: ctx)

        let crema = try data.createRecipe(
            name: "Crema",
            items: [RecipeItem(kind: .ingredient, refId: azucar.id, quantity: "200")],
            yieldQuantity: "400",
            yieldUnit: .g,
            ctx: ctx
        )

        var galletas = try data.createRecipe(
            name: "Galletas",
            items: [
                RecipeItem(kind: .ingredient, refId: harina.id, quantity: "500"),
                RecipeItem(kind: .recipe, refId: crema.id, quantity: "200"), // 50% de 400 g = 100 g azúcar
            ],
            yieldQuantity: "10",
            yieldUnit: .pz,
            ctx: ctx
        )

        // Pedido de 12 piezas -> 2 tandas completas de Galletas
        let order = try data.createOrder(
            customerName: "Ana",
            deliveryAt: now,
            items: [OrderItemDraft(recipeId: galletas.id, soldBy: .unit, quantity: "12", unitPriceCents: 1500)],
            ctx: ctx
        )

        // Línea con taza sin equivalencia (ej. se borró la equivalencia después de crear el pedido)
        galletas.items.append(RecipeItem(kind: .ingredient, refId: harina.id, quantity: "1", unitId: "sys.tz"))
        data.recipes[data.recipes.activeIndex(of: galletas.id)!] = galletas

        let needs = data.ingredientNeeds(for: [order])
        #expect(needs.items.count == 2)
        // Ordenado por nombre: Azúcar, Harina
        #expect(needs.items[0].id == azucar.id)
        #expect(needs.items[0].usable == "200")
        #expect(needs.items[1].id == harina.id)
        #expect(needs.items[1].usable == "1000")
        #expect(needs.unresolved.count == 1)
        #expect(needs.unresolved[0].itemName == "Harina")
        #expect(needs.unresolved[0].reason.contains("taza"))
    }

    @Test("shoppingList sugiere menor total vs más barato por unidad, covered, sin precio y orden de grupos")
    func shoppingListGroupingAndSuggestions() throws {
        let gen = FixedIdGenerator(prefix: "shop")
        let ctx = MutationContext(now: now, newId: { gen.next() })
        var data = KitchenData.empty(deviceId: "dev-test")

        let tiendaA = try data.createSupplier(name: "Bodega", ctx: ctx)
        let tiendaB = try data.createSupplier(name: "Abarrotes", ctx: ctx)

        let harina = try data.createIngredient(name: "Harina", baseUnit: .g, ctx: ctx)
        let huevo = try data.createIngredient(name: "Huevo", baseUnit: .pz, ctx: ctx)
        let sal = try data.createIngredient(name: "Sal", baseUnit: .g, ctx: ctx)
        let vainilla = try data.createIngredient(name: "Vainilla", baseUnit: .ml, ctx: ctx)

        // Harina: falta 1200 g (800 en mano, receta pide 2000)
        try data.recordPurchase(ingredientId: harina.id, quantity: "800", ctx: ctx)
        // Marca A: 1 kg a $30 (3000 ctv) -> 2 paq = $60 (6000 ctv)
        let presA = try data.createPresentation(ingredientId: harina.id, brand: "Marca A", supplierId: tiendaA.id, packageQuantity: "1000", priceCents: 3000, ctx: ctx)
        // Marca B: 5 kg a $100 (10000 ctv) -> 1 paq = $100 (más barata por gramo: 2 ctv/g vs 3 ctv/g)
        let presB = try data.createPresentation(ingredientId: harina.id, brand: "Marca B", supplierId: tiendaB.id, packageQuantity: "5000", priceCents: 10000, ctx: ctx)

        // Huevo: ya cubierto (20 en mano, receta pide 12)
        try data.recordPurchase(ingredientId: huevo.id, quantity: "20", ctx: ctx)

        // Sal: sin tienda (marca sin proveedor)
        try data.createPresentation(ingredientId: sal.id, brand: "La Fina", supplierId: nil, packageQuantity: "1000", priceCents: 1500, ctx: ctx)

        // Vainilla: sin precio registrado

        let rec = try data.createRecipe(
            name: "Pastel",
            items: [
                RecipeItem(kind: .ingredient, refId: harina.id, quantity: "2000"),
                RecipeItem(kind: .ingredient, refId: huevo.id, quantity: "12"),
                RecipeItem(kind: .ingredient, refId: sal.id, quantity: "10"),
                RecipeItem(kind: .ingredient, refId: vainilla.id, quantity: "15"),
            ],
            yieldQuantity: "1",
            yieldUnit: .pz,
            ctx: ctx
        )

        let ordPendiente = try data.createOrder(
            customerName: "Cliente 1",
            deliveryAt: now,
            items: [OrderItemDraft(recipeId: rec.id, soldBy: .batch, quantity: "1", unitPriceCents: 10000)],
            ctx: ctx
        )
        // Pedido ya descontado no cuenta (usa un ingrediente con inventario para generar order_use)
        let mantequilla = try data.createIngredient(name: "Mantequilla", baseUnit: .g, ctx: ctx)
        try data.recordPurchase(ingredientId: mantequilla.id, quantity: "500", ctx: ctx)
        let recOtro = try data.createRecipe(
            name: "Otro",
            items: [RecipeItem(kind: .ingredient, refId: mantequilla.id, quantity: "100")],
            yieldQuantity: "1",
            yieldUnit: .pz,
            ctx: ctx
        )
        let ordDescontado = try data.createOrder(
            customerName: "Cliente 2",
            deliveryAt: now,
            items: [OrderItemDraft(recipeId: recOtro.id, soldBy: .batch, quantity: "1", unitPriceCents: 10000)],
            ctx: ctx
        )
        try data.consumeOrderStock(orderId: ordDescontado.id, ctx: ctx)

        let list = data.shoppingList(for: [ordPendiente, ordDescontado], now: now)
        #expect(list.orderIds == [ordPendiente.id])
        #expect(list.covered.map(\.id) == [huevo.id])
        #expect(list.groups.map(\.id) == [tiendaA.id, "none", "no-price"])

        let harinaItem = try #require(list.groups[0].items.first)
        #expect(harinaItem.missing == "1200")
        #expect(harinaItem.suggested?.id == presA.id)
        #expect(harinaItem.suggested?.packages == 2)
        #expect(harinaItem.suggested?.totalCents == 6000)
        #expect(harinaItem.cheapestPerUnitId == presB.id)
        #expect(list.estimatedTotalCents == 7500) // 6000 + 1500
    }

    @Test("shoppingCandidateOrders filtra por estado, rango inclusivo y sin descontar")
    func candidateOrdersFiltering() throws {
        let gen = FixedIdGenerator(prefix: "cand")
        let ctx = MutationContext(now: now, newId: { gen.next() })
        var data = KitchenData.empty(deviceId: "dev-test")

        let rec = try data.createRecipe(name: "Pan", items: [], yieldQuantity: "1", yieldUnit: .pz, ctx: ctx)
        let d1 = now
        let d2 = now.addingTimeInterval(86400)
        let d3 = now.addingTimeInterval(2 * 86400)

        let o1 = try data.createOrder(customerName: "A", deliveryAt: d1, items: [OrderItemDraft(recipeId: rec.id, quantity: "1", unitPriceCents: 1000)], ctx: ctx)
        let o2 = try data.createOrder(customerName: "B", deliveryAt: d2, items: [OrderItemDraft(recipeId: rec.id, quantity: "1", unitPriceCents: 1000)], ctx: ctx)
        let o3 = try data.createOrder(customerName: "C", deliveryAt: d2, items: [OrderItemDraft(recipeId: rec.id, quantity: "1", unitPriceCents: 1000)], ctx: ctx)
        let o4 = try data.createOrder(customerName: "D", deliveryAt: d3, items: [OrderItemDraft(recipeId: rec.id, quantity: "1", unitPriceCents: 1000)], ctx: ctx)
        try data.updateOrder(id: o2.id, status: .enProceso, ctx: ctx)
        try data.updateOrder(id: o3.id, status: .entregado, ctx: ctx)
        _ = o4

        let candidates = data.shoppingCandidateOrders(from: d1, to: d2)
        #expect(candidates.map(\.id) == [o1.id, o2.id])
    }

    @Test("completeShoppingTrip crea precios, movimientos con expenseId, gastos por tienda y marca nueva; es atómico")
    func completeShoppingTripAndAtomicity() throws {
        let gen = FixedIdGenerator(prefix: "trip")
        let ctx = MutationContext(now: now, newId: { gen.next() })
        var data = KitchenData.empty(deviceId: "dev-test")

        let sup1 = try data.createSupplier(name: "Costco", ctx: ctx)
        let sup2 = try data.createSupplier(name: "Walmart", ctx: ctx)
        let harina = try data.createIngredient(name: "Harina", baseUnit: .g, ctx: ctx)
        let leche = try data.createIngredient(name: "Leche", baseUnit: .ml, ctx: ctx)

        let presHarina = try data.createPresentation(ingredientId: harina.id, brand: "Selecta", supplierId: sup1.id, packageQuantity: "1000", priceCents: 2000, ctx: ctx)
        _ = try data.createRecipe(
            name: "Crepas",
            items: [RecipeItem(kind: .ingredient, refId: harina.id, quantity: "1000")],
            yieldQuantity: "1",
            yieldUnit: .pz,
            ctx: ctx
        )

        let before = data
        let spentAt = now.addingTimeInterval(3600)

        let result = try data.completeShoppingTrip(
            purchases: [
                ShoppingPurchaseDraft(ingredientId: harina.id, presentationId: presHarina.id, packages: 2, packagePriceCents: 2500),
                ShoppingPurchaseDraft(
                    ingredientId: leche.id,
                    newBrand: NewBrandDraft(brand: "Lala", supplierId: sup2.id, packageQuantity: "1000"),
                    packages: 3,
                    packagePriceCents: 2800
                ),
            ],
            spentAt: spentAt,
            ctx: ctx
        )

        #expect(result.createdPresentations.count == 1)
        #expect(result.priceRecords.count == 2)
        #expect(result.priceRecords.allSatisfy { $0.recordedAt == spentAt })
        #expect(result.movements.count == 2)
        #expect(result.movements.allSatisfy { $0.expenseId != nil })
        #expect(result.expenses.count == 2)
        #expect(result.expenses.allSatisfy { $0.category == "Ingredientes" })

        let exp1 = try #require(result.expenses.first { $0.supplierId == sup1.id })
        #expect(exp1.amountCents == 5000)
        #expect(exp1.description == "Compra de ingredientes · Costco")
        let exp2 = try #require(result.expenses.first { $0.supplierId == sup2.id })
        #expect(exp2.amountCents == 8400)
        #expect(exp2.description == "Compra de ingredientes · Walmart")

        // recipeCostChanges después de subir el precio de Harina de $20 a $25
        let changes = data.recipeCostChanges(comparedTo: before, now: spentAt)
        #expect(changes.count == 1)
        #expect(changes[0].oldBatchCostCents == 2000)
        #expect(changes[0].newBatchCostCents == 2500)

        // Atomicidad: una compra inválida a la mitad no cambia nada
        let snapshotBeforeError = data
        #expect(throws: DomainError.invalidValue(detail: "Elige una marca o agrega una nueva")) {
            try data.completeShoppingTrip(
                purchases: [
                    ShoppingPurchaseDraft(ingredientId: harina.id, presentationId: presHarina.id, packages: 1, packagePriceCents: 2600),
                    ShoppingPurchaseDraft(ingredientId: leche.id, presentationId: nil, newBrand: nil, packages: 1, packagePriceCents: 2800),
                ],
                ctx: ctx
            )
        }
        #expect(data == snapshotBeforeError)
    }

    @Test("priceComparison detecta precio viejo según priceStaleDays")
    func priceComparisonStalePrice() throws {
        let gen = FixedIdGenerator(prefix: "pc")
        let oldDate = KitchenCoding.parseDate("2026-01-01T10:00:00.000Z")!
        let oldCtx = MutationContext(now: oldDate, newId: { gen.next() })
        var data = KitchenData.empty(deviceId: "dev-test")
        data.settings.priceStaleDays = 30

        let azucar = try data.createIngredient(name: "Azúcar", baseUnit: .g, ctx: oldCtx)
        try data.createPresentation(ingredientId: azucar.id, brand: "Zulka", packageQuantity: "1000", priceCents: 3200, ctx: oldCtx)

        let prices = data.priceComparison(ingredientId: azucar.id, now: now)
        #expect(prices.count == 1)
        #expect(prices[0].isStale == true)
        #expect((prices[0].ageDays ?? 0) > 30)
        #expect(prices[0].pricePerBaseUnit == "3.2")
    }
}
