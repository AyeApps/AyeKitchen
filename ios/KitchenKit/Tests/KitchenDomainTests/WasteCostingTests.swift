import Foundation
import Testing
@testable import KitchenDomain

@Suite("Merma en el costeo y configuración de inventario (K10)")
struct WasteCostingTests {
    private let now = KitchenCoding.parseDate("2026-11-27T10:00:00.000Z")!

    @Test("Merma sube costo de receta y subreceta sin cambiar quantityInBase")
    func wasteFactorInRecipeAndSubrecipe() throws {
        let gen = FixedIdGenerator(prefix: "w")
        let ctx = MutationContext(now: now, newId: { gen.next() })
        var data = KitchenData.empty(deviceId: "dev-test")

        let nuez = try data.createIngredient(name: "Nuez", baseUnit: .g, ctx: ctx)
        try data.createPresentation(
            ingredientId: nuez.id,
            brand: "Campo",
            packageQuantity: "1000",
            priceCents: 3000, // $30 el kilo
            ctx: ctx
        )

        let relleno = try data.createRecipe(
            name: "Relleno de nuez",
            items: [RecipeItem(kind: .ingredient, refId: nuez.id, quantity: "1000")],
            yieldQuantity: "1000",
            yieldUnit: .g,
            ctx: ctx
        )

        let pastel = try data.createRecipe(
            name: "Pastel de nuez",
            items: [RecipeItem(kind: .recipe, refId: relleno.id, quantity: "500")],
            yieldQuantity: "1",
            yieldUnit: .pz,
            ctx: ctx
        )

        // Sin merma: 1000 g -> $30 (3000 centavos), subreceta 500 g -> $15 (1500 centavos)
        let baseCost = try data.calculateRecipeCost(recipeId: relleno.id, now: now)
        #expect(baseCost.batchCostCents == 3000)
        #expect(baseCost.lines.first?.quantityInBase == "1000")

        let pastelBase = try data.calculateRecipeCost(recipeId: pastel.id, now: now)
        #expect(pastelBase.batchCostCents == 1500)

        // Con merma 25%: 3000 * 100 / 75 = 4000 centavos ($40); subreceta -> $20 (2000 centavos)
        try data.setInventorySettings(ingredientId: nuez.id, wastePercent: 25, minStock: nil, ctx: ctx)
        let wasteCost = try data.calculateRecipeCost(recipeId: relleno.id, now: now)
        #expect(wasteCost.batchCostCents == 4000)
        #expect(wasteCost.lines.first?.quantityInBase == "1000")

        let pastelWaste = try data.calculateRecipeCost(recipeId: pastel.id, now: now)
        #expect(pastelWaste.batchCostCents == 2000)

        // Con merma 0 -> queda nulo -> vuelve a $30
        let cleared = try data.setInventorySettings(ingredientId: nuez.id, wastePercent: 0, minStock: nil, ctx: ctx)
        #expect(cleared.wastePercent == nil)
        let zeroCost = try data.calculateRecipeCost(recipeId: relleno.id, now: now)
        #expect(zeroCost.batchCostCents == 3000)
    }

    @Test("Validaciones de setInventorySettings con merma fuera de rango y mínimo")
    func setInventorySettingsValidations() throws {
        let gen = FixedIdGenerator(prefix: "v")
        let ctx = MutationContext(now: now, newId: { gen.next() })
        var data = KitchenData.empty(deviceId: "dev-test")

        let harina = try data.createIngredient(name: "Harina", baseUnit: .g, ctx: ctx)

        #expect(throws: DomainError.invalidValue(detail: "La merma debe ser entre 1% y 90%")) {
            try data.setInventorySettings(ingredientId: harina.id, wastePercent: 91, minStock: nil, ctx: ctx)
        }
        #expect(throws: DomainError.invalidValue(detail: "La merma debe ser entre 1% y 90%")) {
            try data.setInventorySettings(ingredientId: harina.id, wastePercent: -1, minStock: nil, ctx: ctx)
        }

        // 0 en merma y 0 en minStock los deja nulos
        try data.setInventorySettings(ingredientId: harina.id, wastePercent: 10, minStock: "2", minStockUnitId: "sys.kg", ctx: ctx)
        #expect(data.ingredients.active(harina.id)?.wastePercent == 10)
        #expect(data.ingredients.active(harina.id)?.minStock == "2000")

        let reset = try data.setInventorySettings(ingredientId: harina.id, wastePercent: 0, minStock: "0", ctx: ctx)
        #expect(reset.wastePercent == nil)
        #expect(reset.minStock == nil)
    }
}
