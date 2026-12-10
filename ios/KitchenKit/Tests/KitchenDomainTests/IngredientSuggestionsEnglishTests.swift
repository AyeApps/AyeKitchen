import Foundation
import Testing
@testable import KitchenDomain

@Suite("Sugerencias de ingredientes en inglés (K18)")
struct IngredientSuggestionsEnglishTests {

    private func expectMatches(_ cases: [(input: String, expectedFirst: String)]) {
        for c in cases {
            let match = IngredientSuggestions.match(name: c.input, language: "en")
            #expect(
                match?.names.first == c.expectedFirst,
                "Para '\(c.input)' se esperaba '\(c.expectedFirst)', pero dio '\(match?.names.first ?? "nil")'"
            )
        }
    }

    @Test("Nombres comunes y sinónimos de Estados Unidos")
    func commonNames() {
        expectMatches([
            ("Flour", "flour"),
            ("  ALL-PURPOSE Flour ", "flour"),
            ("Whole wheat flour", "whole wheat flour"),
            ("Cornstarch", "cornstarch"),
            ("Sugar", "sugar"),
            ("Granulated sugar", "sugar"),
            ("Light brown sugar", "brown sugar"),
            ("Powdered sugar", "powdered sugar"),
            ("Confectioners\u{2019} sugar", "powdered sugar"),
            ("Milk", "milk"),
            ("Whole milk", "milk"),
            ("Sweetened condensed milk", "condensed milk"),
            ("Evaporated milk", "evaporated milk"),
            ("Unsalted butter", "butter"),
            ("Peanut butter", "peanut butter"),
            ("Cream cheese Philadelphia", "cream cheese"),
            ("Heavy cream", "cream"),
            ("Cheddar", "shredded cheese"),
            ("Olive oil", "oil"),
            ("Baking soda", "baking soda"),
            ("Baking powder", "baking powder"),
            ("Vanilla", "vanilla extract"),
            ("Chicken breast", "chicken"),
            ("Dulce de leche", "dulce de leche"),
        ])
    }

    @Test("Plurales en inglés")
    func plurals() {
        expectMatches([
            ("Eggs", "egg"),
            ("Large eggs", "egg"),
            ("Egg whites", "egg white"),
            ("Egg yolks", "egg yolk"),
            ("Potatoes", "potato"),
            ("Tomatoes", "tomato"),
            ("Strawberries", "strawberry"),
            ("Apples", "apple"),
            ("Limes", "lime"),
            ("Lemons", "lime"),
            ("Carrots", "carrot"),
            ("Walnuts", "walnut"),
            ("Pecans", "walnut"),
            ("Chocolate chips", "chocolate chips"),
            ("Red onions", "onion"),
            ("Cloves of garlic", "garlic"),
        ])
    }

    @Test("Mismos valores que en español y grupo en inglés")
    func sameValuesAsSpanish() throws {
        let pairs: [(english: String, spanish: String, group: String)] = [
            ("flour", "harina", "Flours"),
            ("milk", "leche", "Dairy"),
            ("sugar", "azúcar", "Sugars"),
            ("eggs", "huevos", "Eggs"),
            ("garlic", "ajo", "Vegetables"),
        ]
        for pair in pairs {
            let en = try #require(IngredientSuggestions.match(name: pair.english, language: "en"))
            let es = try #require(IngredientSuggestions.match(name: pair.spanish, language: "es"))
            #expect(en.group == pair.group)
            #expect(en.baseUnit == es.baseUnit)
            #expect(en.conversions == es.conversions)
        }
    }

    @Test("Un nombre desconocido no sugiere nada")
    func unknownNames() {
        for input in ["", "   ", "flo", "xyz", "Chocolate cake"] {
            #expect(IngredientSuggestions.match(name: input, language: "en") == nil, "Para '\(input)'")
        }
    }

    @Test("En español el resultado no cambia")
    func spanishUnchanged() {
        let harina = IngredientSuggestions.match(name: "Harina", language: "es")
        #expect(harina?.names.first == "harina de trigo")
        #expect(harina?.group == "Harinas")
        #expect(IngredientSuggestions.match(name: "Limones", language: "es")?.names.first == "limón")
        #expect(IngredientSuggestions.match(name: "flour", language: "es") == nil)

        // Sin indicar idioma se usa el actual, que en `swift test` es español.
        #expect(IngredientSuggestions.match(name: "Leche") == IngredientSuggestions.match(name: "Leche", language: "es"))
    }

    @Test("La tabla en inglés cubre cada entrada en español, en el mismo orden")
    func coversEverySpanishEntry() {
        #expect(IngredientSuggestions.english.count == IngredientSuggestions.all.count)
        for (en, es) in zip(IngredientSuggestions.english, IngredientSuggestions.all) {
            let name = en.names.first ?? "(sin nombre)"
            #expect(en.baseUnit == es.baseUnit, "Forma de medir distinta en '\(name)'")
            #expect(en.conversions == es.conversions, "Equivalencias distintas en '\(name)'")
        }
    }

    @Test("Ningún nombre en inglés se repite y todos se reconocen")
    func tableIntegrity() {
        var seen: Set<String> = []
        for suggestion in IngredientSuggestions.english {
            for name in suggestion.names {
                #expect(name == name.lowercased(), "'\(name)' debe estar en minúsculas")
                let key = KitchenData.catalogGroupKey(name)
                #expect(seen.insert(key).inserted, "Nombre repetido: '\(name)'")
                #expect(IngredientSuggestions.match(name: name, language: "en") == suggestion, "Para '\(name)'")
            }
        }
    }
}
