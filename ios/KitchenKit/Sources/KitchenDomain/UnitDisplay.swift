import Foundation

// MARK: - Cómo se muestran las unidades en cada idioma (K17)
//
// Lo guardado no cambia: las unidades del sistema conservan id, nombre y abreviatura en español
// (`SystemUnits`). Aquí solo se decide qué se ve en pantalla. Las unidades que creó la persona se
// muestran siempre como las escribió.
//
// Cada una tiene dos formas: la propiedad usa `KitchenLocale.language`; el método recibe el idioma.

private let englishSystemUnits: [String: (name: String, abbreviation: String)] = [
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

extension KitchenUnit {
    /// Nombre para mostrar en el idioma actual.
    public var displayName: String {
        displayName(language: KitchenLocale.language)
    }

    /// Abreviatura para mostrar en el idioma actual.
    public var displayAbbreviation: String {
        displayAbbreviation(language: KitchenLocale.language)
    }

    public func displayName(language: String) -> String {
        english(language)?.name ?? name
    }

    public func displayAbbreviation(language: String) -> String {
        english(language)?.abbreviation ?? abbreviation
    }

    private func english(_ language: String) -> (name: String, abbreviation: String)? {
        guard language == "en", SystemUnits.isSystem(id) else { return nil }
        return englishSystemUnits[id]
    }
}

extension BaseUnit {
    /// Símbolo para mostrar en el idioma actual. Para guardar o comparar se usa `rawValue`.
    public var symbol: String {
        symbol(language: KitchenLocale.language)
    }

    public func symbol(language: String) -> String {
        language == "en" && self == .pz ? "pc" : rawValue
    }
}
