import Foundation
import Testing
@testable import KitchenDomain

@Suite("Idioma y unidades para mostrar (K17)")
struct KitchenLocaleTests {

    @Test("En las pruebas el idioma es español")
    func languageIsSpanish() {
        #expect(KitchenLocale.language == "es")
        #expect(KitchenLocale.locale.identifier == "es_MX")
    }

    @Test("Unidades del sistema en inglés")
    func systemUnitsInEnglish() {
        let expected: [String: (name: String, abbreviation: String)] = [
            "sys.g": ("gram", "g"),
            "sys.kg": ("kilogram", "kg"),
            "sys.lb": ("pound", "lb"),
            "sys.oz": ("ounce", "oz"),
            "sys.ml": ("milliliter", "ml"),
            "sys.l": ("liter", "l"),
            "sys.tz": ("cup", "cup"),
            "sys.cda": ("tablespoon", "tbsp"),
            "sys.cdta": ("teaspoon", "tsp"),
            "sys.fl_oz": ("fluid ounce", "fl oz"),
            "sys.pz": ("piece", "pc"),
            "sys.doc": ("dozen", "doz"),
        ]
        #expect(Set(SystemUnits.all.map(\.id)) == Set(expected.keys))
        for unit in SystemUnits.all {
            #expect(unit.displayName(language: "en") == expected[unit.id]?.name)
            #expect(unit.displayAbbreviation(language: "en") == expected[unit.id]?.abbreviation)
        }
    }

    @Test("Unidades base en inglés y en español")
    func baseUnitSymbols() {
        #expect(BaseUnit.g.symbol(language: "en") == "g")
        #expect(BaseUnit.ml.symbol(language: "en") == "ml")
        #expect(BaseUnit.pz.symbol(language: "en") == "pc")
        for base in BaseUnit.allCases {
            #expect(base.symbol(language: "es") == base.rawValue)
            #expect(base.symbol == base.rawValue)
        }
    }

    @Test("En español se muestra lo guardado")
    func spanishMatchesStored() {
        for unit in SystemUnits.all {
            #expect(unit.displayName(language: "es") == unit.name)
            #expect(unit.displayAbbreviation(language: "es") == unit.abbreviation)
            #expect(unit.displayName == unit.name)
            #expect(unit.displayAbbreviation == unit.abbreviation)
        }
    }

    @Test("Una unidad propia no cambia en ningún idioma")
    func customUnitIsUntouched() {
        let now = Date(timeIntervalSince1970: 0)
        let unit = KitchenUnit(
            id: "unidad-propia", name: "taza", abbreviation: "tz",
            baseUnit: .ml, factorToBase: "200", createdAt: now, updatedAt: now
        )
        for language in ["es", "en"] {
            #expect(unit.displayName(language: language) == "taza")
            #expect(unit.displayAbbreviation(language: language) == "tz")
        }
    }

    @Test("Los mensajes con signo de porcentaje salen igual que antes")
    func percentMessagesAreUnchanged() {
        var data = KitchenData(deviceId: "test-dev")
        #expect(throws: DomainError.invalidValue(detail: "El margen va de 0 % a 1000 %")) {
            try data.updateSettings(defaultMarginPercent: 2000)
        }
    }
}
