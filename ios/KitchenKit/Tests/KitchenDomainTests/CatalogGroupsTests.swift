import Foundation
import Testing
@testable import KitchenDomain

@Suite("Grupos del catálogo tolerantes a mayúsculas y acentos (K8)")
struct CatalogGroupsTests {
    private let now = KitchenCoding.parseDate("2026-11-17T12:00:00.000Z")!

    private struct Fixture {
        var data: KitchenData
        let leche1: Ingredient
        let leche2: Ingredient
        let crema: Ingredient
        let avena: Ingredient
        let harina: Ingredient
        let sal: Ingredient
        let azucar: Ingredient
        let gen: FixedIdGenerator
    }

    private func makeFixture() throws -> Fixture {
        var data = KitchenData.empty(deviceId: "dev-test")
        let gen = FixedIdGenerator(prefix: "k8")
        let ctx = MutationContext(now: now, newId: { gen.next() })

        // "Lácteos" (2)
        let leche1 = try data.createIngredient(name: "Leche Entera", baseUnit: .ml, group: "Lácteos", ctx: ctx)
        let leche2 = try data.createIngredient(name: "Queso Crema", baseUnit: .g, group: "Lácteos", ctx: ctx)
        // "lacteos" (1)
        let crema = try data.createIngredient(name: "Crema", baseUnit: .ml, group: "lacteos", ctx: ctx)
        // "  Secos " (1)
        let avena = try data.createIngredient(name: "Avena", baseUnit: .g, group: "  Secos ", ctx: ctx)
        // "Harinas finas" (1)
        let harina = try data.createIngredient(name: "Harina", baseUnit: .g, group: "Harinas finas", ctx: ctx)
        // uno sin grupo
        let sal = try data.createIngredient(name: "Sal", baseUnit: .g, group: nil, ctx: ctx)
        // uno borrado con grupo "Dulces"
        let azucar = try data.createIngredient(name: "Azúcar", baseUnit: .g, group: "Dulces", ctx: ctx)
        try data.deleteIngredient(id: azucar.id, ctx: ctx)

        return Fixture(
            data: data,
            leche1: leche1,
            leche2: leche2,
            crema: crema,
            avena: avena,
            harina: harina,
            sal: sal,
            azucar: azucar,
            gen: gen
        )
    }

    @Test("Claves iguales y distintas (incluido espacio interno doble)")
    func groupKeys() {
        #expect(KitchenData.catalogGroupKey("  LÁCTEOS ") == "lacteos")
        #expect(KitchenData.catalogGroupKey("lacteos") == "lacteos")
        #expect(KitchenData.catalogGroupKey("Lácteos") == "lacteos")
        #expect(KitchenData.catalogGroupKey("  LÁCTEOS ") == KitchenData.catalogGroupKey("lacteos"))
        #expect(KitchenData.catalogGroupKey("Lácteos") == KitchenData.catalogGroupKey("lacteos"))

        #expect(KitchenData.catalogGroupKey("Harinas  finas") == "harinas finas")
        #expect(KitchenData.catalogGroupKey("harinas finas") == "harinas finas")
        #expect(KitchenData.catalogGroupKey("Harinas  finas") == KitchenData.catalogGroupKey("harinas finas"))

        #expect(KitchenData.catalogGroupKey("Harinas finas") != KitchenData.catalogGroupKey("Lácteos"))
        #expect(KitchenData.catalogGroupKey("") == "")
        #expect(KitchenData.catalogGroupKey("   \n\t  ") == "")
    }

    @Test("catalogGroups() da ['Harinas finas', 'Lácteos', 'Secos']")
    func catalogGroupsOrder() throws {
        let fixture = try makeFixture()
        #expect(fixture.data.catalogGroups() == ["Harinas finas", "Lácteos", "Secos"])
    }

    @Test("Sugerencias sin texto en orden de uso ('Lácteos' primero, con 3)")
    func suggestionsWithoutText() throws {
        let fixture = try makeFixture()
        let suggestions = fixture.data.catalogGroupSuggestions()
        #expect(suggestions == ["Lácteos", "Harinas finas", "Secos"])
        #expect(suggestions.first == "Lácteos")
    }

    @Test("Sugerencias con 'LAC' y con 'har'")
    func suggestionsWithQuery() throws {
        let fixture = try makeFixture()
        #expect(fixture.data.catalogGroupSuggestions(matching: "LAC") == ["Lácteos"])
        #expect(fixture.data.catalogGroupSuggestions(matching: "har") == ["Harinas finas"])
    }

    @Test("catalogList con grupo 'LACTEOS' trae los tres lácteos")
    func catalogListWithGroupFilter() throws {
        let fixture = try makeFixture()
        let items = fixture.data.catalogList(CatalogFilter(group: "LACTEOS"), now: now)
        #expect(items.count == 3)
        let names = Set(items.map(\.ingredient.name))
        #expect(names == ["Crema", "Leche Entera", "Queso Crema"])
    }

    @Test("existingCatalogGroup con 'lácteos ' devuelve 'Lácteos'")
    func existingCatalogGroupMatches() throws {
        let fixture = try makeFixture()
        #expect(fixture.data.existingCatalogGroup(matching: "lácteos ") == "Lácteos")
    }

    @Test("existingCatalogGroup con el id de un ingrediente excluido sigue encontrando a los otros")
    func existingCatalogGroupWithExclusion() throws {
        let fixture = try makeFixture()
        // Si excluimos leche1 ("Lácteos"), quedan leche2 ("Lácteos") y crema ("lacteos").
        // "Lácteos" (1) y "lacteos" (1) -> empate, "lacteos" < "Lácteos" por localizedStandardCompare
        let result1 = fixture.data.existingCatalogGroup(matching: "lácteos ", excludingIngredientId: fixture.leche1.id)
        #expect(result1 != nil)
        #expect(result1 == "lacteos")

        // Si excluimos crema ("lacteos"), quedan leche1 y leche2 (ambas "Lácteos").
        let result2 = fixture.data.existingCatalogGroup(matching: "lácteos ", excludingIngredientId: fixture.crema.id)
        #expect(result2 == "Lácteos")

        // Harinas finas solo tiene un ingrediente; si lo excluimos, debe dar nil
        let result3 = fixture.data.existingCatalogGroup(matching: "Harinas finas", excludingIngredientId: fixture.harina.id)
        #expect(result3 == nil)
    }

    @Test("existingCatalogGroup con 'Dulces' (solo un borrado) es nulo")
    func existingCatalogGroupDeleted() throws {
        let fixture = try makeFixture()
        #expect(fixture.data.existingCatalogGroup(matching: "Dulces") == nil)
    }

    @Test("existingCatalogGroup con 'Frutas' es nulo")
    func existingCatalogGroupNonExistent() throws {
        let fixture = try makeFixture()
        #expect(fixture.data.existingCatalogGroup(matching: "Frutas") == nil)
    }

    @Test("existingCatalogGroup con texto vacío es nulo")
    func existingCatalogGroupEmpty() throws {
        let fixture = try makeFixture()
        #expect(fixture.data.existingCatalogGroup(matching: "") == nil)
        #expect(fixture.data.existingCatalogGroup(matching: "   ") == nil)
    }

    @Test("catalogGroupTitle(for:) devuelve el título más usado o el raw trimmed")
    func catalogGroupTitleUsage() throws {
        let fixture = try makeFixture()
        #expect(fixture.data.catalogGroupTitle(for: "lácteos") == "Lácteos")
        #expect(fixture.data.catalogGroupTitle(for: "  Secos  ") == "Secos")
        #expect(fixture.data.catalogGroupTitle(for: "Frutas  ") == "Frutas")
        #expect(fixture.data.catalogGroupTitle(for: "") == "")
    }
}
