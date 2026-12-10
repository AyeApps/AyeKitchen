import Foundation
import SwiftUI
import KitchenDomain
import Observation

/// Destino de la línea: ingrediente o subreceta.
enum LineTarget: Hashable, Sendable, Identifiable {
    case ingredient(Ingredient)
    case subrecipe(id: String, name: String, yieldUnit: BaseUnit)

    var id: String {
        switch self {
        case .ingredient(let ing): "ing_\(ing.id)"
        case .subrecipe(let id, _, _): "rec_\(id)"
        }
    }

    var name: String {
        switch self {
        case .ingredient(let ing): ing.name
        case .subrecipe(_, let name, _): name
        }
    }

    var baseUnit: BaseUnit {
        switch self {
        case .ingredient(let ing): ing.baseUnit
        case .subrecipe(_, _, let yieldUnit): yieldUnit
        }
    }

    var kind: RecipeItemKind {
        switch self {
        case .ingredient: .ingredient
        case .subrecipe: .recipe
        }
    }

    var refId: String {
        switch self {
        case .ingredient(let ing): ing.id
        case .subrecipe(let id, _, _): id
        }
    }
}

// MARK: - Helpers de texto y unidades

func unitDisplayLabel(for unit: KitchenUnit) -> String {
    if unit.abbreviation == "tz" {
        return String(localized: "taza")
    }
    return unit.displayAbbreviation
}

func unitDisplayPlural(for unit: KitchenUnit, qty: String) -> String {
    let isSingle = (Quantity.parse(qty) == "1")
    let lower = unit.abbreviation.lowercased()
    if lower == "tz" {
        return isSingle ? String(localized: "taza") : String(localized: "tazas")
    } else if lower == "cda" {
        return isSingle ? String(localized: "cda") : String(localized: "cdas")
    } else if lower == "cdta" {
        return isSingle ? String(localized: "cdta") : String(localized: "cdtas")
    } else if lower == "pz" {
        return isSingle ? String(localized: "pz") : String(localized: "pzs")
    } else if lower == "doc" {
        return isSingle ? String(localized: "docena") : String(localized: "docenas")
    }
    return unit.displayAbbreviation
}

func equivalenceQuestionText(ingredientName: String, baseUnit: BaseUnit, unitName: String) -> String {
    let lowerName = ingredientName.lowercased()

    // En inglés no hay artículo que calcular: cada caso es una frase completa aparte.
    if KitchenLocale.language == "en" {
        switch baseUnit {
        case .g:
            return String(localized: "Compras \(lowerName) por gramos. ¿Cuánto pesa 1 \(unitName) de \(lowerName)? Solo te lo preguntamos una vez.")
        case .ml:
            return String(localized: "Compras \(lowerName) por mililitros. ¿Cuánto mide 1 \(unitName) de \(lowerName)? Solo te lo preguntamos una vez.")
        case .pz:
            return String(localized: "Compras \(lowerName) por piezas. ¿Cuánto es 1 pieza de \(lowerName) en \(unitName)? Solo te lo preguntamos una vez.")
        }
    }

    let article: String
    if lowerName.hasPrefix("el ") || lowerName.hasPrefix("la ") || lowerName.hasPrefix("los ") || lowerName.hasPrefix("las ") {
        article = ""
    } else {
        article = "La "
    }

    if baseUnit == .pz {
        return "\(article)\(lowerName) la compras por piezas. ¿Cuánto es 1 pieza de \(lowerName) en \(unitName)? Solo te lo preguntamos una vez."
    }

    let basePlural: String = switch baseUnit {
    case .g: "gramos"
    case .ml: "mililitros"
    case .pz: "piezas"
    }
    let questionVerb: String = switch baseUnit {
    case .g: "¿Cuánto pesa"
    case .ml: "¿Cuánto mide"
    case .pz: "¿Cuántas piezas son"
    }

    return "\(article)\(lowerName) la compras por \(basePlural). \(questionVerb) 1 \(unitName) de \(lowerName)? Solo te lo preguntamos una vez."
}

// MARK: - ViewModel de Hoja de Línea

@Observable
final class RecipeLineModel {
    var target: LineTarget
    var allUnits: [KitchenUnit]
    var existingLine: RecipeEditorLine?
    private let store: LocalStore

    var quantityText: String = "1"
    var selectedUnitId: String = ""
    var pinnedPresentationId: String? = nil

    var equivalenceQuantity: String = ""
    var isSavingEquivalence: Bool = false
    var errorMessage: String? = nil

    init(
        target: LineTarget,
        existingLine: RecipeEditorLine? = nil,
        allUnits: [KitchenUnit],
        store: LocalStore = .shared
    ) {
        self.target = target
        self.existingLine = existingLine
        self.allUnits = allUnits
        self.store = store

        if let existingLine {
            self.quantityText = existingLine.quantity
            self.pinnedPresentationId = existingLine.pinnedPresentationId
            if let unitId = existingLine.unitId {
                self.selectedUnitId = unitId
            }
        }

        if selectedUnitId.isEmpty {
            self.selectedUnitId = defaultUnitId(for: target, allUnits: allUnits)
        }
    }

    private func defaultUnitId(for target: LineTarget, allUnits: [KitchenUnit]) -> String {
        let base = target.baseUnit
        let targetAbbr: String = switch base {
        case .g: "g"
        case .ml: "ml"
        case .pz: "pz"
        }
        if let match = allUnits.first(where: { $0.abbreviation == targetAbbr }) {
            return match.id
        }
        if let matchBase = allUnits.first(where: { $0.baseUnit == base }) {
            return matchBase.id
        }
        return allUnits.first?.id ?? ""
    }

    // MARK: - Unidades disponibles y filtros

    var availableUnits: [KitchenUnit] {
        switch target {
        case .ingredient:
            return allUnits
        case .subrecipe(_, _, let yieldUnit):
            return allUnits.filter { $0.baseUnit == yieldUnit }
        }
    }

    var primaryUnits: [KitchenUnit] {
        let abbreviations: [String] = switch target.baseUnit {
        case .g: ["g", "kg", "tz", "cda", "cdta"]
        case .ml: ["ml", "l", "tz", "cda", "cdta"]
        case .pz: ["pz", "doc"]
        }

        switch target {
        case .ingredient:
            return abbreviations.compactMap { abbr in
                allUnits.first(where: { $0.abbreviation == abbr })
            }
        case .subrecipe(_, _, let yieldUnit):
            return abbreviations.compactMap { abbr in
                allUnits.first(where: { $0.abbreviation == abbr && $0.baseUnit == yieldUnit })
            }
        }
    }

    var moreUnits: [KitchenUnit] {
        let primaryIds = Set(primaryUnits.map(\.id))
        return availableUnits.filter { !primaryIds.contains($0.id) }
    }

    var selectedUnit: KitchenUnit? {
        allUnits.first(where: { $0.id == selectedUnitId })
    }

    var isUnitInMore: Bool {
        guard let selected = selectedUnit else { return false }
        return moreUnits.contains(where: { $0.id == selected.id })
    }

    // MARK: - Equivalencia

    var isUnitConvertible: Bool {
        guard case .ingredient(let ing) = target else {
            return true
        }
        guard let selectedUnit else {
            return true
        }
        if selectedUnit.baseUnit == ing.baseUnit {
            return true
        }
        if ing.conversions.contains(where: { $0.unitId == selectedUnitId }) {
            return true
        }
        return false
    }

    var canSave: Bool {
        guard Quantity.parse(quantityText) != nil else { return false }
        if !isUnitConvertible {
            guard let parsed = Quantity.parse(equivalenceQuantity),
                  case .ingredient(let ing) = target,
                  ConversionDisplay.quantityInBase(fromShown: parsed, baseUnit: ing.baseUnit) != nil else {
                return false
            }
        }
        return !isSavingEquivalence
    }

    // MARK: - Pasos de cantidad

    func incrementQuantity() {
        let current = Decimal(string: Quantity.parse(quantityText) ?? "1") ?? 1
        let next: Decimal
        if current < 1 {
            next = current + Decimal(string: "0.25")!
        } else {
            next = current + 1
        }
        quantityText = "\(next)"
    }

    func decrementQuantity() {
        let current = Decimal(string: Quantity.parse(quantityText) ?? "1") ?? 1
        let next: Decimal
        if current <= 1 {
            next = max(Decimal(string: "0.25")!, current - Decimal(string: "0.25")!)
        } else {
            next = max(Decimal(string: "0.25")!, current - 1)
        }
        quantityText = "\(next)"
    }

    // MARK: - Presentaciones / Marcas

    var presentations: [CatalogPresentation] {
        guard case .ingredient(let ing) = target else { return [] }
        return (try? store.data.presentations(ingredientId: ing.id)) ?? []
    }

    var currentOrPinnedPresentation: CatalogPresentation? {
        if let pinnedId = pinnedPresentationId,
           let match = presentations.first(where: { $0.id == pinnedId }) {
            return match
        }
        return presentations.first(where: { $0.isCurrent }) ??
               presentations.first(where: { $0.latestPriceCents != nil }) ??
               presentations.first
    }

    func presentationTitle(_ p: CatalogPresentation) -> String {
        if let sup = p.supplierName, !sup.isEmpty {
            return "\(p.brand) · \(sup)"
        }
        return p.brand
    }

    func presentationSubtitle(_ p: CatalogPresentation) -> String {
        if let cents = p.latestPriceCents {
            let priceFormatted = Money.format(cents: cents)
            let pkgStr = packageText(for: p)
            if p.id == pinnedPresentationId {
                return String(localized: "\(priceFormatted) por \(pkgStr) · marca fijada")
            }
            return String(localized: "\(priceFormatted) por \(pkgStr) · el precio más reciente")
        }
        return String(localized: "Sin precio registrado")
    }

    // MARK: - Resumen de equivalencia y costo estimado

    var quantityInBase: Decimal? {
        guard let parsed = Quantity.parse(quantityText),
              let qtyDecimal = Decimal(string: parsed),
              qtyDecimal > 0,
              let unit = selectedUnit else {
            return nil
        }

        switch target {
        case .ingredient(let ing):
            if unit.baseUnit == ing.baseUnit {
                let factor = Decimal(string: unit.factorToBase) ?? 1
                return qtyDecimal * factor
            } else if let conv = ing.conversions.first(where: { $0.unitId == selectedUnitId }),
                      let convDec = Decimal(string: conv.quantityInBase) {
                return qtyDecimal * convDec
            } else if let eqParsed = Quantity.parse(equivalenceQuantity),
                      let inBaseStr = ConversionDisplay.quantityInBase(fromShown: eqParsed, baseUnit: ing.baseUnit),
                      let eqDec = Decimal(string: inBaseStr) {
                return qtyDecimal * eqDec
            } else {
                return nil
            }
        case .subrecipe(_, _, let yieldUnit):
            if unit.baseUnit == yieldUnit {
                let factor = Decimal(string: unit.factorToBase) ?? 1
                return qtyDecimal * factor
            } else {
                return nil
            }
        }
    }

    var conversionSummaryText: String {
        let formattedQty = Quantity.format(quantityText)
        guard let unit = selectedUnit else { return formattedQty }
        let unitLabel = unitDisplayPlural(for: unit, qty: quantityText)

        if let inBase = quantityInBase {
            let baseUnitStr = target.baseUnit.symbol
            let formattedBase = Quantity.format("\(inBase)")
            if unit.abbreviation == target.baseUnit.rawValue {
                return "\(formattedQty) \(baseUnitStr)"
            } else {
                return "\(formattedQty) \(unitLabel) = \(formattedBase) \(baseUnitStr)"
            }
        }
        return "\(formattedQty) \(unitLabel)"
    }

    var estimatedCostText: String? {
        guard let inBase = quantityInBase,
              let pres = currentOrPinnedPresentation,
              let priceCents = pres.latestPriceCents,
              let pkgQty = Decimal(string: pres.packageQuantity),
              pkgQty > 0 else {
            return nil
        }

        let totalCents = inBase * Decimal(priceCents) / pkgQty
        var rounded = Decimal()
        var copy = totalCents
        NSDecimalRound(&rounded, &copy, 0, .plain)
        let cents = (rounded as NSDecimalNumber).intValue
        return Money.format(cents: cents)
    }

    // MARK: - Guardar la línea

    func saveLine() throws -> RecipeEditorLine {
        guard let parsedQty = Quantity.parse(quantityText) else {
            throw DomainError.invalidValue(detail: String(localized: "Cantidad no válida"))
        }
        guard let selectedUnit else {
            throw DomainError.invalidValue(detail: String(localized: "Unidad no válida"))
        }

        if case .ingredient(let ing) = target, !isUnitConvertible {
            guard let eqShown = Quantity.parse(equivalenceQuantity),
                  let inBase = ConversionDisplay.quantityInBase(fromShown: eqShown, baseUnit: ing.baseUnit) else {
                throw DomainError.invalidValue(detail: String(localized: "Falta responder la pregunta de equivalencia"))
            }
            isSavingEquivalence = true
            defer { isSavingEquivalence = false }

            let newConv = IngredientConversion(unitId: selectedUnitId, quantityInBase: inBase)
            let updatedConversions = ing.conversions + [newConv]
            let updated = try store.mutate { data, ctx in
                try data.updateIngredient(id: ing.id, conversions: updatedConversions, ctx: ctx)
            }
            target = .ingredient(updated)
        }

        let brandName: String? = if let pinnedId = pinnedPresentationId {
            presentations.first(where: { $0.id == pinnedId })?.brand
        } else {
            nil
        }

        return RecipeEditorLine(
            id: existingLine?.id ?? UUID(),
            kind: target.kind,
            refId: target.refId,
            refName: target.name,
            quantity: parsedQty,
            unitId: selectedUnit.id,
            unitName: selectedUnit.displayName,
            pinnedPresentationId: pinnedPresentationId,
            pinnedBrandName: brandName
        )
    }
}
