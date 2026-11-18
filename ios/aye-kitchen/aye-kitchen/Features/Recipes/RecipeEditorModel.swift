import Foundation
import SwiftUI
import KitchenDomain
import Observation

/// Modo del editor de receta.
enum RecipeEditorMode: Sendable, Hashable {
    case create
    case edit(recipeId: String)
}

/// Línea de ingrediente o subreceta dentro del editor de receta.
struct RecipeEditorLine: Identifiable, Hashable, Sendable {
    let id: UUID
    var kind: RecipeItemKind
    var refId: String
    var refName: String
    var quantity: String
    var unitId: String?
    var unitName: String?
    var pinnedPresentationId: String?
    var pinnedBrandName: String?

    init(
        id: UUID = UUID(),
        kind: RecipeItemKind,
        refId: String,
        refName: String,
        quantity: String,
        unitId: String? = nil,
        unitName: String? = nil,
        pinnedPresentationId: String? = nil,
        pinnedBrandName: String? = nil
    ) {
        self.id = id
        self.kind = kind
        self.refId = refId
        self.refName = refName
        self.quantity = quantity
        self.unitId = unitId
        self.unitName = unitName
        self.pinnedPresentationId = pinnedPresentationId
        self.pinnedBrandName = pinnedBrandName
    }
}

// MARK: - Mapeo de errores

func userFacingRecipeError(_ error: Error) -> String {
    if let domainError = error as? DomainError {
        switch domainError {
        case .duplicateName:
            return "Ya tienes una receta con ese nombre."
        case .unitNotConvertible(let detail):
            return detail.isEmpty ? "Esa unidad no se puede convertir." : detail
        case .recipeCycle:
            return "Esa receta ya usa a esta. Una receta no puede llevarse a sí misma."
        case .recipeTooDeep:
            return "Hay demasiadas recetas una dentro de otra (máximo 10)."
        case .invalidReference(let detail):
            return detail.isEmpty ? "Uno de los ingredientes o marcas ya no existe." : detail
        default:
            return domainError.localizedDescription
        }
    }
    return error.localizedDescription
}

// MARK: - Formateo de cantidad y unidad

func formatQuantityAndUnit(quantity: String, unitName: String?) -> String {
    UnitName.withQuantity(quantity, name: unitName)
}

// MARK: - ViewModel del Editor de Recetas

@Observable
final class RecipeEditorModel {
    let mode: RecipeEditorMode
    private let store: LocalStore

    var name: String = ""
    var descriptionText: String = ""
    var yieldQuantity: String = "1"
    var yieldUnit: BaseUnit = .pz
    var servings: Int? = nil
    var servingsPerPiece: Int? = nil
    var items: [RecipeEditorLine] = []
    var extraCosts: [ExtraCost] = []
    var allUnits: [KitchenUnit] = []

    var isSaving: Bool = false
    var errorMessage: String? = nil

    // Snapshots para hasUnsavedChanges
    private var initialName: String = ""
    private var initialDescription: String = ""
    private var initialYieldQuantity: String = "1"
    private var initialYieldUnit: BaseUnit = .pz
    private var initialServings: Int? = nil
    private var initialItems: [RecipeEditorLine] = []
    private var initialExtraCosts: [ExtraCost] = []

    var isEditing: Bool {
        if case .edit = mode { return true }
        return false
    }

    var canSave: Bool {
        let cleanName = name.trimmingCharacters(in: .whitespaces)
        guard !cleanName.isEmpty else { return false }
        guard let parsed = Quantity.parse(yieldQuantity), !parsed.isEmpty else { return false }
        return !isSaving
    }

    static func parseIntegerPieces(_ quantityText: String) -> Int? {
        guard let parsed = Quantity.parse(quantityText),
              let dec = Decimal(string: parsed, locale: Locale(identifier: "en_US_POSIX")),
              dec > 0 else {
            return nil
        }
        var rounded = Decimal()
        var copy = dec
        NSDecimalRound(&rounded, &copy, 0, .plain)
        guard rounded == dec else { return nil }
        let intVal = NSDecimalNumber(decimal: dec).intValue
        return intVal > 0 ? intVal : nil
    }

    var integerYieldPieces: Int? {
        guard yieldUnit == .pz else { return nil }
        return Self.parseIntegerPieces(yieldQuantity)
    }

    var isPerPieceMode: Bool {
        guard yieldUnit == .pz else { return false }
        guard integerYieldPieces != nil else { return false }
        return servingsPerPiece != nil
    }

    var hasServings: Bool {
        servings != nil || servingsPerPiece != nil
    }

    /// Total de porciones que se guarda en la receta.
    /// En modo por pieza calcula piezas × porciones por pieza; fuera de él devuelve servings.
    var totalServings: Int? {
        if isPerPieceMode, let pieces = integerYieldPieces, let spp = servingsPerPiece {
            return max(1, pieces * spp)
        }
        return servings
    }

    var servingsCounterSubtitle: String {
        if isPerPieceMode {
            let count = servingsPerPiece ?? 1
            return count == 1 ? "1 porción" : "\(count) porciones"
        } else {
            let count = servings ?? 1
            return count == 1 ? "1 porción" : "\(count) porciones"
        }
    }

    var hasUnsavedChanges: Bool {
        if isEditing {
            if name != initialName { return true }
            if descriptionText != initialDescription { return true }
            if yieldQuantity != initialYieldQuantity { return true }
            if yieldUnit != initialYieldUnit { return true }
            if totalServings != initialServings { return true }
            if extraCosts != initialExtraCosts { return true }

            if items.count != initialItems.count { return true }
            for (idx, item) in items.enumerated() {
                let initItem = initialItems[idx]
                if item.kind != initItem.kind ||
                    item.refId != initItem.refId ||
                    item.quantity != initItem.quantity ||
                    item.unitId != initItem.unitId ||
                    item.pinnedPresentationId != initItem.pinnedPresentationId {
                    return true
                }
            }
            return false
        } else {
            if !name.trimmingCharacters(in: .whitespaces).isEmpty { return true }
            if !descriptionText.trimmingCharacters(in: .whitespaces).isEmpty { return true }
            if yieldQuantity != "1" { return true }
            if yieldUnit != .pz { return true }
            if totalServings != nil { return true }
            if !items.isEmpty { return true }
            if !extraCosts.isEmpty { return true }
            return false
        }
    }

    init(mode: RecipeEditorMode = .create, store: LocalStore = .shared) {
        self.mode = mode
        self.store = store
        let units = store.data.availableKitchenUnits()
        self.allUnits = units

        if case .edit(let recipeId) = mode, let recipe = store.data.recipe(id: recipeId) {
            self.name = recipe.name
            self.descriptionText = recipe.description ?? ""
            self.yieldQuantity = recipe.yieldQuantity
            self.yieldUnit = recipe.yieldUnit
            self.servings = recipe.servings
            self.extraCosts = recipe.extraCosts

            if recipe.yieldUnit == .pz,
               let s = recipe.servings,
               s > 0,
               let pieces = Self.parseIntegerPieces(recipe.yieldQuantity),
               pieces > 0,
               s % pieces == 0 {
                self.servingsPerPiece = s / pieces
            } else {
                self.servingsPerPiece = nil
            }

            var mappedLines: [RecipeEditorLine] = []
            for it in recipe.items {
                let refName: String
                switch it.kind {
                case .ingredient:
                    refName = store.data.ingredients.first(where: { $0.id == it.refId })?.name ?? ""
                case .recipe:
                    refName = store.data.recipes.first(where: { $0.id == it.refId })?.name ?? ""
                }
                let unitName = it.unitId.flatMap { uid in units.first(where: { $0.id == uid })?.name }
                let brandName = it.pinnedPresentationId.flatMap { pid in
                    store.data.presentations.first(where: { $0.id == pid })?.brand
                }

                mappedLines.append(RecipeEditorLine(
                    kind: it.kind,
                    refId: it.refId,
                    refName: refName,
                    quantity: it.quantity,
                    unitId: it.unitId,
                    unitName: unitName,
                    pinnedPresentationId: it.pinnedPresentationId,
                    pinnedBrandName: brandName
                ))
            }
            self.items = mappedLines

            // Guardar snapshot inicial
            self.initialName = recipe.name
            self.initialDescription = recipe.description ?? ""
            self.initialYieldQuantity = recipe.yieldQuantity
            self.initialYieldUnit = recipe.yieldUnit
            self.initialServings = recipe.servings
            self.initialExtraCosts = recipe.extraCosts
            self.initialItems = mappedLines
        }
    }

    func loadTarget(for item: RecipeEditorLine) -> LineTarget? {
        if item.kind == .ingredient {
            if let ing = store.data.ingredients.first(where: { $0.id == item.refId && $0.isActive }) {
                return .ingredient(ing)
            }
        } else {
            if let rec = store.data.recipes.first(where: { $0.id == item.refId && $0.isActive }) {
                return .subrecipe(id: rec.id, name: rec.name, yieldUnit: rec.yieldUnit)
            }
        }
        return nil
    }

    func addLine(_ line: RecipeEditorLine) {
        items.append(line)
    }

    func updateLine(_ line: RecipeEditorLine) {
        if let index = items.firstIndex(where: { $0.id == line.id }) {
            items[index] = line
        }
    }

    func removeLine(_ line: RecipeEditorLine) {
        items.removeAll(where: { $0.id == line.id })
    }

    func addExtraCost(_ cost: ExtraCost) {
        extraCosts.append(cost)
    }

    func removeExtraCost(_ cost: ExtraCost) {
        extraCosts.removeAll(where: { $0.name == cost.name && $0.costCents == cost.costCents })
    }

    func incrementServings() {
        if isPerPieceMode {
            let next = (servingsPerPiece ?? 1) + 1
            setServingsPerPiece(next)
        } else {
            let next = (servings ?? 1) + 1
            setTotalServings(next)
        }
    }

    func decrementServings() {
        if isPerPieceMode {
            if let spp = servingsPerPiece, spp > 1 {
                setServingsPerPiece(spp - 1)
            }
        } else {
            if let s = servings, s > 1 {
                setTotalServings(s - 1)
            }
        }
    }

    func setServingsPerPiece(_ value: Int) {
        let clamped = max(1, value)
        servingsPerPiece = clamped
        if let pieces = integerYieldPieces {
            servings = max(1, pieces * clamped)
        }
    }

    func setTotalServings(_ value: Int) {
        let clamped = max(1, value)
        servings = clamped
        servingsPerPiece = nil
    }

    func turnOnServings() {
        if yieldUnit == .pz, let pieces = integerYieldPieces {
            servingsPerPiece = 1
            servings = max(1, pieces * 1)
        } else {
            servingsPerPiece = nil
            servings = 1
        }
    }

    func turnOffServings() {
        servings = nil
        servingsPerPiece = nil
    }

    func handleYieldUnitChange(from oldUnit: BaseUnit, to newUnit: BaseUnit) {
        guard oldUnit != newUnit else { return }
        guard hasServings else { return }

        if newUnit == .pz {
            if let pieces = integerYieldPieces {
                let currentTotal = servings ?? 1
                if currentTotal > 0 && currentTotal % pieces == 0 {
                    servingsPerPiece = max(1, currentTotal / pieces)
                } else {
                    servingsPerPiece = 1
                }
                servings = max(1, pieces * (servingsPerPiece ?? 1))
            } else {
                servingsPerPiece = nil
            }
        } else {
            let currentTotal = totalServings ?? servings ?? 1
            servings = max(1, currentTotal)
            servingsPerPiece = nil
        }
    }

    func handleYieldQuantityChange(from oldQty: String, to newQty: String) {
        guard oldQty != newQty else { return }
        guard hasServings else { return }
        guard yieldUnit == .pz else { return }

        if let pieces = integerYieldPieces {
            if let spp = servingsPerPiece {
                servings = max(1, pieces * spp)
            } else {
                let currentTotal = servings ?? 1
                if currentTotal > 0 && currentTotal % pieces == 0 {
                    servingsPerPiece = max(1, currentTotal / pieces)
                } else {
                    servingsPerPiece = 1
                }
                servings = max(1, pieces * (servingsPerPiece ?? 1))
            }
        }
    }

    func save() throws -> Recipe {
        isSaving = true
        errorMessage = nil
        defer { isSaving = false }

        let cleanName = name.trimmingCharacters(in: .whitespaces)
        guard !cleanName.isEmpty else {
            throw DomainError.invalidValue(detail: "El nombre es obligatorio")
        }
        guard let parsedYield = Quantity.parse(yieldQuantity) else {
            throw DomainError.invalidValue(detail: "El rendimiento debe ser un número mayor a 0")
        }

        let domainItems = items.map {
            RecipeItem(
                kind: $0.kind,
                refId: $0.refId,
                quantity: $0.quantity,
                unitId: $0.unitId,
                pinnedPresentationId: $0.pinnedPresentationId
            )
        }

        let servingsToSave = totalServings
        self.servings = servingsToSave

        switch mode {
        case .create:
            return try store.mutate { data, ctx in
                try data.createRecipe(
                    name: cleanName,
                    description: descriptionText.isEmpty ? nil : descriptionText,
                    items: domainItems,
                    extraCosts: extraCosts,
                    yieldQuantity: parsedYield,
                    yieldUnit: yieldUnit,
                    servings: servingsToSave,
                    ctx: ctx
                )
            }
        case .edit(let recipeId):
            return try store.mutate { data, ctx in
                try data.updateRecipe(
                    id: recipeId,
                    name: cleanName,
                    description: descriptionText.isEmpty ? nil : descriptionText,
                    items: domainItems,
                    extraCosts: extraCosts,
                    yieldQuantity: parsedYield,
                    yieldUnit: yieldUnit,
                    servings: servingsToSave,
                    ctx: ctx
                )
            }
        }
    }
}
