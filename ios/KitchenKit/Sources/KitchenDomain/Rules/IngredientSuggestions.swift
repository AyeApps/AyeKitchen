import Foundation

// MARK: - Sugerencias por nombre de ingrediente (K9)
//
// Pedido del usuario (2026-11-18): al escribir el nombre de un ingrediente, que el grupo, "¿Cómo lo mides en
// tus recetas?" y las equivalencias se llenen solos con valores comunes, y que todo se pueda cambiar o
// completar con las propias.
//
// Integridad de los datos: esta tabla NO se guarda en el archivo ni en el respaldo, y nada aquí escribe
// registros. Solo propone valores al formulario; lo que se guarda es lo que la persona deja al tocar "Guardar".
//
// Valores: pesos por medida rasa con la taza del sistema (`sys.tz` = 240 ml, `sys.cda` = 15 ml,
// `sys.cdta` = 5 ml). Fuentes cruzadas (2026-11-18): tabla de pesos de King Arthur Baking (taza de 236.6 ml,
// escalada a 240 ml y redondeada), recetaslamasia.es y thegourmetjournal.com (volúmenes). Son aproximados:
// la pantalla dice que se pueden ajustar con la báscula.

/// Una equivalencia sugerida, tal como la ve la persona en el formulario:
/// base g o ml: "1 <unidad> = `shownAmount` <base>"; base pz: "1 pieza = `shownAmount` <unidad>" (ver `ConversionDisplay`).
public struct SuggestedConversion: Sendable, Hashable {
    /// Abreviatura de una unidad del sistema (`tz`, `cda`, `cdta`, `g`…). El id es `SystemUnits.id(forAbbreviation:)`.
    public let unitAbbreviation: String
    /// Texto decimal del dominio (punto decimal, sin miles), igual que `Qty.text`.
    public let shownAmount: String

    public var unitId: String { SystemUnits.id(forAbbreviation: unitAbbreviation) }

    public init(_ unitAbbreviation: String, _ shownAmount: String) {
        self.unitAbbreviation = unitAbbreviation
        self.shownAmount = shownAmount
    }
}

/// Lo que se sabe de un ingrediente común.
public struct IngredientSuggestion: Sendable, Hashable {
    /// Nombres que lo identifican, en minúsculas y con acentos (se comparan con `KitchenData.catalogGroupKey`).
    /// El primero es el nombre principal.
    public let names: [String]
    /// Grupo sugerido (se muestra con la forma que la persona ya use si existe un grupo con la misma clave).
    public let group: String
    /// Nulo = no se sugiere cómo se mide (se queda lo que haya en el formulario).
    public let baseUnit: BaseUnit?
    public let conversions: [SuggestedConversion]

    public init(_ names: [String], group: String, baseUnit: BaseUnit?, conversions: [SuggestedConversion] = []) {
        self.names = names
        self.group = group
        self.baseUnit = baseUnit
        self.conversions = conversions
    }
}

public enum IngredientSuggestions {
    /// Sugerencia para un nombre escrito por la persona, o nulo si no se reconoce.
    /// Reglas en el spec K9 (`docs/agy/2026-11-18/K9-sugerencias-por-nombre.md`).
    /// Con `language` "en" busca en la tabla en inglés (K18) y devuelve el grupo en inglés;
    /// cualquier otro valor usa la tabla en español.
    public static func match(name: String, language: String = KitchenLocale.language) -> IngredientSuggestion? {
        let rawKey = KitchenData.catalogGroupKey(name)
        guard !rawKey.isEmpty else { return nil }

        if language == "en" {
            // El teclado del iPhone escribe el apóstrofo tipográfico; la tabla usa el simple.
            let key = rawKey.replacingOccurrences(of: "\u{2019}", with: "'")
            return englishIndex.match(key, variants: englishPluralVariants(for: key))
        }
        return spanishIndex.match(rawKey, variants: pluralVariants(for: rawKey))
    }

    // MARK: - Estructuras y funciones privadas para búsqueda (K9)

    private struct IndexedName: Sendable {
        let key: String
        let suggestionIndex: Int
        let suggestion: IngredientSuggestion
    }

    private struct Candidate {
        let suggestion: IngredientSuggestion
        let suggestionIndex: Int
        let length: Int
        let isExactRawMatch: Bool

        func isBetterThan(_ other: Candidate) -> Bool {
            if self.isExactRawMatch != other.isExactRawMatch {
                return self.isExactRawMatch
            }
            if self.length != other.length {
                return self.length > other.length
            }
            return self.suggestionIndex < other.suggestionIndex
        }
    }

    /// Una tabla lista para buscar por nombre.
    private struct NameIndex: Sendable {
        let names: [IndexedName]
        let exact: [String: IngredientSuggestion]

        init(_ table: [IngredientSuggestion]) {
            var list: [IndexedName] = []
            var map: [String: IngredientSuggestion] = [:]
            for (index, suggestion) in table.enumerated() {
                for name in suggestion.names {
                    let key = KitchenData.catalogGroupKey(name)
                    if !key.isEmpty {
                        list.append(IndexedName(key: key, suggestionIndex: index, suggestion: suggestion))
                        if map[key] == nil {
                            map[key] = suggestion
                        }
                    }
                }
            }
            names = list
            exact = map
        }

        func match(_ rawKey: String, variants: [String]) -> IngredientSuggestion? {
            // Coincidencia exacta con la clave tal cual (gana sobre cualquier otra por regla 5)
            if let suggestion = exact[rawKey] {
                return suggestion
            }

            var bestCandidate: Candidate?

            for variant in variants {
                for item in names {
                    let isMatch = (variant == item.key) || variant.hasPrefix(item.key + " ")
                    if isMatch {
                        let candidate = Candidate(
                            suggestion: item.suggestion,
                            suggestionIndex: item.suggestionIndex,
                            length: item.key.count,
                            isExactRawMatch: false
                        )
                        if let best = bestCandidate {
                            if candidate.isBetterThan(best) {
                                bestCandidate = candidate
                            }
                        } else {
                            bestCandidate = candidate
                        }
                    }
                }
            }

            return bestCandidate?.suggestion
        }
    }

    private static let spanishIndex = NameIndex(all)
    private static let englishIndex = NameIndex(english)

    private static func pluralVariants(for key: String) -> [String] {
        let words = key.components(separatedBy: " ").filter { !$0.isEmpty }
        guard !words.isEmpty else { return [] }

        let v1 = key

        let v2Words = words.map { word -> String in
            if word.count >= 4 && word.hasSuffix("s") {
                return String(word.dropLast())
            }
            return word
        }
        let v2 = v2Words.joined(separator: " ")

        let v3Words = words.map { word -> String in
            if word.count >= 5 && word.hasSuffix("es") {
                return String(word.dropLast(2))
            }
            return word
        }
        let v3 = v3Words.joined(separator: " ")

        var variants = [v1]
        if v2 != v1 {
            variants.append(v2)
        }
        if v3 != v1 && v3 != v2 {
            variants.append(v3)
        }
        return variants
    }

    private typealias C = SuggestedConversion

    /// La tabla. Para agregar un ingrediente: nombres en minúsculas, grupo de `groups`, y equivalencias solo con
    /// unidades del sistema cuya base sea distinta de la del ingrediente.
    public static let all: [IngredientSuggestion] = [
        // Harinas y granos (se pesan)
        .init(["harina de trigo", "harina", "harina todo uso", "harina para pan", "harina para pastel", "harina refinada"],
              group: "Harinas", baseUnit: .g, conversions: [C("tz", "125"), C("cda", "8"), C("cdta", "2.5")]),
        .init(["harina integral", "harina de trigo integral"],
              group: "Harinas", baseUnit: .g, conversions: [C("tz", "115"), C("cda", "7"), C("cdta", "2.5")]),
        .init(["harina de almendra", "almendra molida"],
              group: "Harinas", baseUnit: .g, conversions: [C("tz", "100"), C("cda", "6"), C("cdta", "2")]),
        .init(["harina de maíz", "masa harina", "maseca"],
              group: "Harinas", baseUnit: .g, conversions: [C("tz", "115"), C("cda", "7"), C("cdta", "2.5")]),
        .init(["fécula de maíz", "maicena", "almidón de maíz"],
              group: "Harinas", baseUnit: .g, conversions: [C("tz", "120"), C("cda", "8"), C("cdta", "2.5")]),
        .init(["avena", "avena en hojuelas"],
              group: "Harinas", baseUnit: .g, conversions: [C("tz", "90"), C("cda", "6")]),
        .init(["pan molido", "pan rallado"],
              group: "Harinas", baseUnit: .g, conversions: [C("tz", "110"), C("cda", "7")]),
        .init(["arroz"],
              group: "Harinas", baseUnit: .g, conversions: [C("tz", "200"), C("cda", "12.5")]),

        // Azúcares (se pesan)
        .init(["azúcar", "azúcar blanca", "azúcar estándar", "azúcar refinada"],
              group: "Azúcares", baseUnit: .g, conversions: [C("tz", "200"), C("cda", "12.5"), C("cdta", "4")]),
        .init(["azúcar morena", "azúcar mascabado", "mascabado"],
              group: "Azúcares", baseUnit: .g, conversions: [C("tz", "215"), C("cda", "13.5"), C("cdta", "4.5")]),
        .init(["azúcar glass", "azúcar glas", "azúcar impalpable", "azúcar pulverizada"],
              group: "Azúcares", baseUnit: .g, conversions: [C("tz", "120"), C("cda", "7.5"), C("cdta", "2.5")]),
        .init(["miel", "miel de abeja"],
              group: "Azúcares", baseUnit: .g, conversions: [C("tz", "340"), C("cda", "21"), C("cdta", "7")]),
        .init(["leche condensada", "lechera"],
              group: "Azúcares", baseUnit: .g, conversions: [C("tz", "310"), C("cda", "20")]),
        .init(["mermelada"],
              group: "Azúcares", baseUnit: .g, conversions: [C("tz", "340"), C("cda", "21")]),
        .init(["cajeta", "dulce de leche"],
              group: "Azúcares", baseUnit: .g, conversions: [C("tz", "320"), C("cda", "20")]),

        // Lácteos
        .init(["mantequilla", "margarina"],
              group: "Lácteos", baseUnit: .g, conversions: [C("tz", "230"), C("cda", "14"), C("cdta", "5")]),
        .init(["queso crema"],
              group: "Lácteos", baseUnit: .g, conversions: [C("tz", "230"), C("cda", "15")]),
        .init(["yogur", "yogurt", "yogur natural", "yogurt natural"],
              group: "Lácteos", baseUnit: .g, conversions: [C("tz", "245"), C("cda", "15")]),
        .init(["leche evaporada"],
              group: "Lácteos", baseUnit: .g, conversions: [C("tz", "250"), C("cda", "16")]),
        .init(["queso parmesano", "parmesano"],
              group: "Lácteos", baseUnit: .g, conversions: [C("tz", "100"), C("cda", "6")]),
        .init(["queso rallado", "queso chihuahua", "queso manchego", "queso mozzarella", "queso oaxaca", "queso cheddar"],
              group: "Lácteos", baseUnit: .g, conversions: [C("tz", "115"), C("cda", "7")]),
        .init(["leche", "leche entera", "leche deslactosada", "leche light"],
              group: "Lácteos", baseUnit: .ml),
        .init(["crema", "crema ácida", "crema para batir", "crema de leche", "media crema"],
              group: "Lácteos", baseUnit: .ml),

        // Huevo (se cuenta; la equivalencia es cuánto pesa una pieza)
        .init(["huevo", "huevo blanco", "huevo rojo"],
              group: "Huevo", baseUnit: .pz, conversions: [C("g", "50")]),
        .init(["clara de huevo", "clara"],
              group: "Huevo", baseUnit: .pz, conversions: [C("g", "33")]),
        .init(["yema de huevo", "yema"],
              group: "Huevo", baseUnit: .pz, conversions: [C("g", "17")]),

        // Grasas y aceites
        .init(["aceite", "aceite vegetal", "aceite de oliva", "aceite de canola", "aceite de girasol", "aceite de coco"],
              group: "Aceites y grasas", baseUnit: .ml),
        .init(["manteca vegetal", "manteca"],
              group: "Aceites y grasas", baseUnit: .g, conversions: [C("tz", "190"), C("cda", "12")]),

        // Repostería: polvos, sabores y extras
        .init(["cacao en polvo", "cocoa", "cacao"],
              group: "Repostería", baseUnit: .g, conversions: [C("tz", "85"), C("cda", "5.5"), C("cdta", "2")]),
        .init(["polvo para hornear", "royal"],
              group: "Repostería", baseUnit: .g, conversions: [C("cda", "12"), C("cdta", "4")]),
        .init(["bicarbonato", "bicarbonato de sodio"],
              group: "Repostería", baseUnit: .g, conversions: [C("cda", "18"), C("cdta", "6")]),
        .init(["levadura", "levadura seca", "levadura instantánea"],
              group: "Repostería", baseUnit: .g, conversions: [C("cda", "9"), C("cdta", "3")]),
        .init(["grenetina", "grenetina en polvo", "gelatina sin sabor"],
              group: "Repostería", baseUnit: .g, conversions: [C("cda", "9"), C("cdta", "3")]),
        .init(["chispas de chocolate", "chocolate en chispas"],
              group: "Repostería", baseUnit: .g, conversions: [C("tz", "170"), C("cda", "11")]),
        .init(["coco rallado"],
              group: "Repostería", baseUnit: .g, conversions: [C("tz", "80"), C("cda", "5")]),
        .init(["crema de cacahuate", "mantequilla de cacahuate"],
              group: "Repostería", baseUnit: .g, conversions: [C("tz", "270"), C("cda", "16")]),
        .init(["nutella", "crema de avellana"],
              group: "Repostería", baseUnit: .g, conversions: [C("tz", "300"), C("cda", "19")]),
        .init(["extracto de vainilla", "vainilla", "esencia de vainilla"],
              group: "Repostería", baseUnit: .ml),

        // Semillas y frutos secos
        .init(["nuez", "nuez picada", "nuez pecana"],
              group: "Semillas y frutos secos", baseUnit: .g, conversions: [C("tz", "115"), C("cda", "7")]),
        .init(["pasas", "pasitas", "uvas pasas"],
              group: "Semillas y frutos secos", baseUnit: .g, conversions: [C("tz", "150"), C("cda", "9")]),

        // Especias
        .init(["sal", "sal de mesa", "sal fina"],
              group: "Especias", baseUnit: .g, conversions: [C("cda", "18"), C("cdta", "6")]),
        .init(["canela", "canela molida"],
              group: "Especias", baseUnit: .g, conversions: [C("cda", "8"), C("cdta", "2.5")]),
        .init(["pimienta", "pimienta molida", "pimienta negra"],
              group: "Especias", baseUnit: .g, conversions: [C("cda", "7"), C("cdta", "2.3")]),

        // Frutas y verduras (se cuentan; la equivalencia es cuánto pesa una pieza mediana)
        .init(["plátano", "banana", "plátano tabasco"],
              group: "Frutas", baseUnit: .pz, conversions: [C("g", "120")]),
        .init(["manzana"],
              group: "Frutas", baseUnit: .pz, conversions: [C("g", "180")]),
        .init(["limón", "limones"],
              group: "Frutas", baseUnit: .pz),
        .init(["fresa", "fresas"],
              group: "Frutas", baseUnit: .g),
        .init(["cebolla", "cebolla blanca", "cebolla morada"],
              group: "Verduras", baseUnit: .pz, conversions: [C("g", "150")]),
        .init(["jitomate", "tomate", "jitomate saladet"],
              group: "Verduras", baseUnit: .pz, conversions: [C("g", "100")]),
        .init(["papa", "papas"],
              group: "Verduras", baseUnit: .pz, conversions: [C("g", "170")]),
        .init(["zanahoria"],
              group: "Verduras", baseUnit: .pz, conversions: [C("g", "80")]),
        .init(["ajo", "diente de ajo"],
              group: "Verduras", baseUnit: nil),

        // Carnes (solo grupo y que se pesan)
        .init(["pollo", "pechuga de pollo", "carne de res", "carne molida", "carne de cerdo", "jamón", "tocino", "salchicha"],
              group: "Carnes", baseUnit: .g),
    ]
}
