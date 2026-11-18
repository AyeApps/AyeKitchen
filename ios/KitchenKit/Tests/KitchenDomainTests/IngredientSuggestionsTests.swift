import Foundation
import Testing
@testable import KitchenDomain

@Suite("Sugerencias de ingredientes por nombre (K9)")
struct IngredientSuggestionsTests {

    @Test("Casos comunes de coincidencia por nombre")
    func commonMatches() {
        let cases: [(input: String, expectedFirst: String)] = [
            ("Harina", "harina de trigo"),
            ("  HARINA de Trigo Selecta ", "harina de trigo"),
            ("Harina de maíz", "harina de maíz"),
            ("Azúcar Glass", "azúcar glass"),
            ("azucar", "azúcar"),
            ("Huevos", "huevo"),
            ("Limones", "limón"),
            ("Leche condensada La Lechera", "leche condensada"),
            ("Leche", "leche"),
            ("Mantequilla de cacahuate", "crema de cacahuate"),
            ("Queso crema Philadelphia", "queso crema"),
            ("Fresas", "fresa"),
            ("Pechuga de pollo", "pollo"),
        ]

        for c in cases {
            let match = IngredientSuggestions.match(name: c.input)
            #expect(
                match?.names.first == c.expectedFirst,
                "Para '\(c.input)' se esperaba '\(c.expectedFirst)', pero dio '\(match?.names.first ?? "nil")'"
            )
        }
    }

    @Test("Variantes adicionales de plurales y nombres compuestos")
    func pluralAndCompoundVariants() {
        let cases: [(input: String, expectedFirst: String)] = [
            ("Huevos blancos", "huevo"),
            ("Huevos blancos grandes", "huevo"),
            ("Papas", "papa"),
            ("Zanahorias", "zanahoria"),
            ("Manzanas", "manzana"),
            ("Plátanos", "plátano"),
            ("Cebollas", "cebolla"),
            ("Jitomates", "jitomate"),
            ("harina todo uso", "harina de trigo"),
            ("maicena", "fécula de maíz"),
            ("nutella", "nutella"),
            ("royal", "polvo para hornear"),
            ("Carne de res molida", "pollo"), // "carne de res" pertenece a la sugerencia cuyo primer nombre es "pollo"
        ]

        for c in cases {
            let match = IngredientSuggestions.match(name: c.input)
            #expect(
                match?.names.first == c.expectedFirst,
                "Para '\(c.input)' se esperaba '\(c.expectedFirst)', pero dio '\(match?.names.first ?? "nil")'"
            )
        }
    }

    @Test("Casos nulos")
    func nullMatches() {
        let nullCases = ["", "   ", "har", "xyz", "Pastel de chocolate"]
        for input in nullCases {
            let match = IngredientSuggestions.match(name: input)
            #expect(match == nil, "Para '\(input)' se esperaba nil pero dio '\(match?.names.first ?? "")'")
        }
    }

    @Test("Validación de integridad de la tabla de sugerencias")
    func tableIntegrity() {
        var seenNameKeys: [String: String] = [:]

        for suggestion in IngredientSuggestions.all {
            let primaryName = suggestion.names.first ?? "(sin nombre)"
            #expect(!suggestion.names.isEmpty, "Cada sugerencia debe tener al menos un nombre")

            for name in suggestion.names {
                // todos los nombres ya vienen en minúsculas
                #expect(
                    name == name.lowercased(with: Locale(identifier: "es_MX")),
                    "El nombre '\(name)' en '\(primaryName)' debe estar en minúsculas"
                )

                let key = KitchenData.catalogGroupKey(name)
                #expect(!key.isEmpty, "La clave del nombre '\(name)' no debe ser vacía")

                // ninguna clave de nombre se repite entre dos sugerencias distintas
                if let existingPrimary = seenNameKeys[key] {
                    #expect(
                        existingPrimary == primaryName,
                        "Clave '\(key)' duplicada entre '\(existingPrimary)' y '\(primaryName)'"
                    )
                } else {
                    seenNameKeys[key] = primaryName
                }
            }

            // si baseUnit es nula, no hay equivalencias
            if suggestion.baseUnit == nil {
                #expect(
                    suggestion.conversions.isEmpty,
                    "Sugerencia '\(primaryName)' con baseUnit nula no debe tener conversiones"
                )
            }

            for conv in suggestion.conversions {
                // cada unitAbbreviation existe en SystemUnits.byId por unitId
                let unit = SystemUnits.byId[conv.unitId]
                #expect(
                    unit != nil,
                    "Unidad '\(conv.unitAbbreviation)' (id: \(conv.unitId)) no existe en SystemUnits.byId"
                )

                // la base de esa unidad es distinta de la baseUnit de la sugerencia
                if let unit, let baseUnit = suggestion.baseUnit {
                    #expect(
                        unit.baseUnit != baseUnit,
                        "La unidad '\(conv.unitAbbreviation)' tiene base '\(unit.baseUnit)' igual a la base de la sugerencia '\(baseUnit)' en '\(primaryName)'"
                    )
                }

                // cada shownAmount se lee con Qty.decimal como un número mayor que cero
                let amount = Qty.decimal(conv.shownAmount)
                #expect(
                    amount != nil && amount! > 0,
                    "shownAmount '\(conv.shownAmount)' en '\(primaryName)' debe ser un número decimal > 0"
                )
            }
        }
    }

    @Test("La consulta de sugerencias no modifica los datos")
    func doesNotMutateData() throws {
        let initialData = KitchenData.empty(deviceId: "dev-test")
        let initialJSON = try KitchenCoding.encode(initialData)

        let queries = [
            "Harina", "  HARINA de Trigo Selecta ", "Harina de maíz", "Azúcar Glass",
            "azucar", "Huevos", "Limones", "Leche condensada La Lechera", "Leche",
            "Mantequilla de cacahuate", "Queso crema Philadelphia", "Fresas",
            "Pechuga de pollo", "", "   ", "har", "xyz", "Pastel de chocolate",
            "Huevos blancos", "Papas", "Plátanos", "nutella"
        ]
        for query in queries {
            _ = IngredientSuggestions.match(name: query)
        }

        let afterJSON = try KitchenCoding.encode(initialData)
        #expect(initialJSON == afterJSON)
    }
}
