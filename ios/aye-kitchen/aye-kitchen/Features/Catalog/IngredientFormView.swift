import SwiftUI
import TipKit
import KitchenDomain

/// Modo del formulario de ingrediente.
enum IngredientFormMode: Sendable, Equatable {
    case create
    case edit(ingredientId: String)

    var title: String {
        switch self {
        case .create: String(localized: "Nuevo ingrediente")
        case .edit: String(localized: "Editar ingrediente")
        }
    }
}

/// Equivalencia en edición dentro del formulario.
struct FormConversion: Identifiable, Hashable, Sendable {
    let id: String
    let unitId: String
    let unitName: String
    let unitAbbreviation: String
    var quantityText: String
    var isInvalid: Bool = false
    let originalQuantityInBase: String?
    let originalShownText: String?
}

/// Borrador del formulario de ingrediente (I42).
struct IngredientFormDraft: Codable, Equatable {
    struct ConversionDraft: Codable, Equatable {
        var unitId: String
        var quantityText: String
        var autoAppliedText: String?
    }

    struct PackageSizeDraft: Codable, Equatable {
        var isBulk: Bool
        var quantityText: String
        var unitId: String?
        var packItemQuantityText: String
        var packItemUnitId: String?
    }

    var name: String
    var baseUnit: BaseUnit
    var group: String
    var notes: String
    var conversions: [ConversionDraft]

    // Primera marca (solo en create)
    var brandText: String? = nil
    var selectedSupplierId: String? = nil
    var packageSize: PackageSizeDraft? = nil
    var priceText: String? = nil
}

// MARK: - ViewModel

@Observable final class IngredientFormModel {
    let mode: IngredientFormMode
    let store: LocalStore
    let usesDraft: Bool

    var name: String = ""
    var baseUnit: BaseUnit = .g
    let originalBaseUnit: BaseUnit?
    let originalName: String?
    let originalUpdatedAt: Date?
    var group: String = ""
    var notes: String = ""
    var conversions: [FormConversion] = []
    var errorMessage: String? = nil

    // Campos para la sección "Primera marca" en modo .create
    var brandText: String = ""
    var selectedSupplier: SupplierSelection = .none
    var packageSize: PackageSizeInput
    var priceText: String = ""
    var isPackageQuantityInvalid: Bool = false
    var isPriceInvalid: Bool = false
    var hasSavedIngredientWithoutPrice: Bool = false

    // Estado para llenado automático (solo en memoria, no se guarda)
    var appliedSuggestion: IngredientSuggestion? = nil
    var autoAppliedGroup: String? = nil
    var hasManuallyChangedBaseUnit: Bool = false
    var autoAppliedConversions: [String: String] = [:]

    // Estado de borrador (I42)
    var restoredDraftSavedAt: Date? = nil
    var hasSuccessfullySaved: Bool = false
    var hasDiscardedChanges: Bool = false
    var hasSavedDraft: Bool = false
    private(set) var cleanDraft: IngredientFormDraft? = nil

    func resolveConversionQuantityInBase(for conversion: FormConversion) -> String? {
        if let originalBaseUnit,
           originalBaseUnit == baseUnit,
           let origInBase = conversion.originalQuantityInBase,
           let origShown = conversion.originalShownText,
           conversion.quantityText == origShown {
            return origInBase
        }
        guard let parsed = Quantity.parse(conversion.quantityText) else {
            return nil
        }
        return ConversionDisplay.quantityInBase(fromShown: parsed, baseUnit: baseUnit)
    }

    private var currentConversions: [IngredientConversion] {
        conversions.compactMap { conv -> IngredientConversion? in
            guard let qty = resolveConversionQuantityInBase(for: conv) else { return nil }
            return IngredientConversion(unitId: conv.unitId, quantityInBase: qty)
        }
    }

    var isCreateMode: Bool {
        if case .create = mode { return true }
        return false
    }

    var draftKey: DraftStore.Key {
        switch mode {
        case .create:
            return .new(.ingredient)
        case .edit(let id):
            return .edit(.ingredient, id: id)
        }
    }

    func currentDraft() -> IngredientFormDraft {
        let convDrafts = conversions.map { conv in
            IngredientFormDraft.ConversionDraft(
                unitId: conv.unitId,
                quantityText: conv.quantityText,
                autoAppliedText: autoAppliedConversions[conv.unitId]
            )
        }

        let pkgDraft: IngredientFormDraft.PackageSizeDraft? = isCreateMode ? IngredientFormDraft.PackageSizeDraft(
            isBulk: packageSize.isBulk,
            quantityText: packageSize.quantityText,
            unitId: packageSize.selectedUnit?.id,
            packItemQuantityText: packageSize.packItemQuantityText,
            packItemUnitId: packageSize.selectedPackItemUnit?.id
        ) : nil

        return IngredientFormDraft(
            name: name,
            baseUnit: baseUnit,
            group: group,
            notes: notes,
            conversions: convDrafts,
            brandText: isCreateMode ? brandText : nil,
            selectedSupplierId: isCreateMode ? selectedSupplier.supplierId : nil,
            packageSize: pkgDraft,
            priceText: isCreateMode ? priceText : nil
        )
    }

    var hasChanges: Bool {
        guard let clean = cleanDraft else { return false }
        return currentDraft() != clean
    }

    init(
        mode: IngredientFormMode,
        initialName: String = "",
        store: LocalStore = .shared,
        usesDraft: Bool = true
    ) {
        self.mode = mode
        self.store = store
        self.usesDraft = usesDraft

        switch mode {
        case .create:
            self.name = initialName
            self.baseUnit = .g
            self.originalBaseUnit = nil
            self.originalName = nil
            self.originalUpdatedAt = nil
            self.selectedSupplier = .none
            self.packageSize = PackageSizeInput(store: store, baseUnit: .g, conversions: [], quantityText: "")
            if !initialName.isEmpty {
                applySuggestionIfNeeded()
            }
        case .edit(let ingredientId):
            if let ingredient = store.data.ingredients.first(where: { $0.id == ingredientId && $0.isActive }) {
                self.name = ingredient.name
                self.baseUnit = ingredient.baseUnit
                self.originalBaseUnit = ingredient.baseUnit
                self.originalName = ingredient.name
                self.originalUpdatedAt = ingredient.updatedAt
                self.group = ingredient.group ?? ""
                self.notes = ingredient.notes ?? ""
                let index = store.data.costingIndex()
                self.conversions = ingredient.conversions.map {
                    let unit = index.unitsById[$0.unitId]
                    let uName = unit?.displayName ?? $0.unitId
                    let uAbbr = unit?.displayAbbreviation ?? $0.unitId
                    let shown = ConversionDisplay.shownAmount(quantityInBase: $0.quantityInBase, baseUnit: ingredient.baseUnit)
                    let shownText = Quantity.format(shown ?? $0.quantityInBase)
                    return FormConversion(
                        id: $0.unitId,
                        unitId: $0.unitId,
                        unitName: uName,
                        unitAbbreviation: uAbbr,
                        quantityText: shownText,
                        isInvalid: false,
                        originalQuantityInBase: $0.quantityInBase,
                        originalShownText: shownText
                    )
                }
                let currentConvs = ingredient.conversions
                self.packageSize = PackageSizeInput(store: store, baseUnit: ingredient.baseUnit, conversions: currentConvs)
            } else {
                self.originalBaseUnit = nil
                self.originalName = nil
                self.originalUpdatedAt = nil
                self.packageSize = PackageSizeInput(store: store, baseUnit: .g, conversions: [])
            }
        }

        // Snapshot inicial limpio antes de cargar borrador
        self.cleanDraft = self.currentDraft()

        // Cargar borrador si aplica
        if usesDraft {
            if let draft = DraftStore.shared.load(draftKey, as: IngredientFormDraft.self, currentUpdatedAt: originalUpdatedAt) {
                applyDraft(draft.value, isRestoring: true)
                self.restoredDraftSavedAt = draft.savedAt
            }
        }
    }

    func saveDraft() {
        guard usesDraft, hasChanges else { return }
        DraftStore.shared.save(currentDraft(), for: draftKey, baseUpdatedAt: originalUpdatedAt)
        hasSavedDraft = true
    }

    func discardDraft() {
        if usesDraft {
            DraftStore.shared.discard(draftKey)
        }
        restoredDraftSavedAt = nil
        resetToClean()
    }

    func resetToClean() {
        guard let clean = cleanDraft else { return }
        applyDraft(clean, isRestoring: false)
        restoredDraftSavedAt = nil
        errorMessage = nil
    }

    func applyDraft(_ draft: IngredientFormDraft, isRestoring: Bool) {
        self.name = draft.name
        self.group = draft.group
        self.notes = draft.notes

        if draft.baseUnit != self.baseUnit {
            self.baseUnit = draft.baseUnit
        }

        let availableUnits = store.data.availableKitchenUnits()
        var restoredConversions: [FormConversion] = []
        autoAppliedConversions.removeAll()

        for convDraft in draft.conversions {
            let unit = availableUnits.first(where: { $0.id == convDraft.unitId })
            let uName = unit?.displayName ?? convDraft.unitId
            let uAbbr = unit?.displayAbbreviation ?? convDraft.unitId

            let originalInBase: String?
            let originalShown: String?
            if case .edit(let id) = mode,
               let ing = store.data.ingredients.first(where: { $0.id == id && $0.isActive }),
               let origConv = ing.conversions.first(where: { $0.unitId == convDraft.unitId }) {
                originalInBase = origConv.quantityInBase
                let shown = ConversionDisplay.shownAmount(quantityInBase: origConv.quantityInBase, baseUnit: ing.baseUnit)
                originalShown = Quantity.format(shown ?? origConv.quantityInBase)
            } else {
                originalInBase = nil
                originalShown = nil
            }

            restoredConversions.append(
                FormConversion(
                    id: convDraft.unitId,
                    unitId: convDraft.unitId,
                    unitName: uName,
                    unitAbbreviation: uAbbr,
                    quantityText: convDraft.quantityText,
                    isInvalid: false,
                    originalQuantityInBase: originalInBase,
                    originalShownText: originalShown
                )
            )
            if let autoText = convDraft.autoAppliedText {
                autoAppliedConversions[convDraft.unitId] = autoText
            }
        }
        self.conversions = restoredConversions
        self.packageSize.updateBaseUnit(draft.baseUnit, conversions: currentConversions)

        if isCreateMode {
            self.brandText = draft.brandText ?? ""
            if let supplierId = draft.selectedSupplierId,
               let supplier = store.data.activeSuppliers().first(where: { $0.id == supplierId }) {
                self.selectedSupplier = .existing(id: supplier.id, name: supplier.name)
            } else {
                self.selectedSupplier = .none
            }

            if let pkg = draft.packageSize {
                packageSize.isBulk = pkg.isBulk
                packageSize.quantityText = pkg.quantityText
                if let uId = pkg.unitId,
                   let u = availableUnits.first(where: { $0.id == uId }) {
                    packageSize.selectedUnit = u
                }
                packageSize.packItemQuantityText = pkg.packItemQuantityText
                if let puId = pkg.packItemUnitId,
                   let pu = availableUnits.first(where: { $0.id == puId }) {
                    packageSize.selectedPackItemUnit = pu
                }
            } else {
                packageSize.isBulk = false
                packageSize.quantityText = ""
                packageSize.selectDefaultUnit()
                packageSize.packItemQuantityText = ""
                packageSize.selectDefaultPackItemUnit()
            }
            self.priceText = draft.priceText ?? ""

            if isRestoring {
                // Requisito 1: Al restaurar, que el llenado automático no pise lo restaurado:
                // lo restaurado cuenta como escrito por la persona (marca el selector de medida como tocado si el borrador lo trae distinto al de por defecto).
                if draft.baseUnit != .g {
                    self.hasManuallyChangedBaseUnit = true
                }

                if let suggestion = IngredientSuggestions.match(name: draft.name) {
                    self.appliedSuggestion = suggestion
                    let suggestedGroup = store.data.catalogGroupTitle(for: suggestion.group)
                    if draft.group == suggestedGroup {
                        self.autoAppliedGroup = suggestedGroup
                    } else {
                        self.autoAppliedGroup = nil
                    }
                } else {
                    self.appliedSuggestion = nil
                    self.autoAppliedGroup = nil
                }
            } else {
                self.hasManuallyChangedBaseUnit = false
                self.appliedSuggestion = nil
                self.autoAppliedGroup = nil
                if !name.isEmpty {
                    applySuggestionIfNeeded()
                }
            }
        }
    }

    /// Sugerencia automática por nombre en modo crear.
    func applySuggestionIfNeeded() {
        guard isCreateMode else { return }
        guard let suggestion = IngredientSuggestions.match(name: name) else { return }
        guard suggestion != appliedSuggestion else { return }

        // Grupo: si group está vacío o es igual al que se puso solo antes, ponlo con catalogGroupTitle(for: sugerencia.group)
        let trimmedGroup = group.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedGroup.isEmpty || group == autoAppliedGroup {
            let title = store.data.catalogGroupTitle(for: suggestion.group)
            self.group = title
            self.autoAppliedGroup = title
        }

        // Cómo se mide: si la sugerencia trae baseUnit y la persona no ha tocado el selector, llama onBaseUnitChanged(to:)
        if let suggestedBase = suggestion.baseUnit,
           !hasManuallyChangedBaseUnit,
           suggestedBase != baseUnit {
            onBaseUnitChanged(to: suggestedBase)
        }

        // Equivalencias: primero quita las que se pusieron solas antes y cuyo quantityText sigue igual al texto con que se pusieron
        conversions.removeAll { conv in
            if let initialText = autoAppliedConversions[conv.unitId], conv.quantityText == initialText {
                return true
            }
            return false
        }
        autoAppliedConversions.removeAll()

        // Luego, por cada SuggestedConversion: busca la unidad por unitId en store.data.availableKitchenUnits();
        // si no existe, si su base es igual a la del ingrediente o si ya hay una fila con ese unitId, sáltala.
        // Si no, agrega la fila igual que addConversion(for:) pero con quantityText = Quantity.format(shownAmount), y recuérdala como puesta sola.
        let availableUnits = store.data.availableKitchenUnits()
        var existingUnitIds = Set(conversions.map(\.unitId))

        for suggested in suggestion.conversions {
            guard let unit = availableUnits.first(where: { $0.id == suggested.unitId }) else { continue }
            guard unit.baseUnit != baseUnit else { continue }
            guard !existingUnitIds.contains(unit.id) else { continue }

            let formattedText = Quantity.format(suggested.shownAmount)
            conversions.append(
                FormConversion(
                    id: unit.id,
                    unitId: unit.id,
                    unitName: unit.displayName,
                    unitAbbreviation: unit.displayAbbreviation,
                    quantityText: formattedText,
                    isInvalid: false,
                    originalQuantityInBase: nil,
                    originalShownText: nil
                )
            )
            existingUnitIds.insert(unit.id)
            autoAppliedConversions[unit.id] = formattedText
        }

        packageSize.updateConversions(currentConversions)
        appliedSuggestion = suggestion
    }

    /// Equivalencias comunes aplicables en modo editar.
    var applicableCommonConversions: [SuggestedConversion] {
        guard case .edit = mode, let savedName = originalName else { return [] }
        guard let suggestion = IngredientSuggestions.match(name: savedName) else { return [] }
        guard suggestion.baseUnit == nil || suggestion.baseUnit == baseUnit else { return [] }

        let availableUnits = store.data.availableKitchenUnits()
        let existingUnitIds = Set(conversions.map(\.unitId))

        return suggestion.conversions.filter { suggested in
            guard let unit = availableUnits.first(where: { $0.id == suggested.unitId }) else { return false }
            guard unit.baseUnit != baseUnit else { return false }
            guard !existingUnitIds.contains(suggested.unitId) else { return false }
            return true
        }
    }

    /// Agrega a mano las equivalencias comunes en modo editar.
    func addCommonConversions() {
        let toAdd = applicableCommonConversions
        guard !toAdd.isEmpty else { return }

        let availableUnits = store.data.availableKitchenUnits()
        for suggested in toAdd {
            guard let unit = availableUnits.first(where: { $0.id == suggested.unitId }) else { continue }
            let formattedText = Quantity.format(suggested.shownAmount)
            conversions.append(
                FormConversion(
                    id: unit.id,
                    unitId: unit.id,
                    unitName: unit.displayName,
                    unitAbbreviation: unit.displayAbbreviation,
                    quantityText: formattedText,
                    isInvalid: false,
                    originalQuantityInBase: nil,
                    originalShownText: nil
                )
            )
            autoAppliedConversions[unit.id] = formattedText
        }
        packageSize.updateConversions(currentConversions)
    }

    /// Verdadero si la equivalencia se puso sola (o por comunes) y su texto no ha cambiado.
    func isConversionSuggested(_ conversion: FormConversion) -> Bool {
        guard let initialText = autoAppliedConversions[conversion.unitId] else { return false }
        return conversion.quantityText == initialText
    }

    /// Solo unidades con baseUnit distinta a la del ingrediente y que aún no estén agregadas.
    var availableUnits: [KitchenUnit] {
        let usedIds = Set(conversions.map(\.unitId))
        return store.data.availableKitchenUnits().filter { unit in
            unit.baseUnit != baseUnit && !usedIds.contains(unit.id)
        }
    }

    var baseUnitHelpText: String {
        switch baseUnit {
        case .g:
            String(localized: "Harina, azúcar, mantequilla, queso. En tus recetas usas g, kg o tazas.")
        case .ml:
            String(localized: "Leche, aceite, crema, vainilla. En tus recetas usas ml, litros o cucharadas.")
        case .pz:
            String(localized: "Huevos, latas, tortillas: lo que cuentas uno por uno.")
        }
    }

    var saveButtonTitle: String {
        if hasSavedIngredientWithoutPrice {
            return String(localized: "Listo")
        }
        return String(localized: "Guardar")
    }

    var isSaveDisabled: Bool {
        if hasSavedIngredientWithoutPrice {
            return false
        }
        return name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func onBaseUnitChanged(to newBaseUnit: BaseUnit) {
        self.baseUnit = newBaseUnit
        let matchingIds = Set(store.data.availableKitchenUnits().filter { $0.baseUnit == newBaseUnit }.map(\.id))
        conversions.removeAll { matchingIds.contains($0.unitId) }
        packageSize.updateBaseUnit(newBaseUnit, conversions: currentConversions)
    }

    func addConversion(for unit: KitchenUnit) {
        guard !conversions.contains(where: { $0.unitId == unit.id }) else { return }
        conversions.append(
            FormConversion(
                id: unit.id,
                unitId: unit.id,
                unitName: unit.displayName,
                unitAbbreviation: unit.displayAbbreviation,
                quantityText: "",
                isInvalid: false,
                originalQuantityInBase: nil,
                originalShownText: nil
            )
        )
        packageSize.updateConversions(currentConversions)
    }

    func removeConversion(id: String) {
        conversions.removeAll { $0.id == id }
        packageSize.updateConversions(currentConversions)
    }

    func save(onIngredientCreated: ((Ingredient) -> Void)? = nil) -> Ingredient? {
        errorMessage = nil

        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { return nil }

        // Validar cada cantidad
        var hasInvalidQuantity = false
        for index in conversions.indices {
            if resolveConversionQuantityInBase(for: conversions[index]) == nil {
                conversions[index].isInvalid = true
                hasInvalidQuantity = true
            } else {
                conversions[index].isInvalid = false
            }
        }

        if hasInvalidQuantity {
            errorMessage = String(localized: "Revisa las cantidades marcadas en las equivalencias.")
            return nil
        }

        let trimmedBrand = brandText.trimmingCharacters(in: .whitespacesAndNewlines)
        let hasPackageInput = !packageSize.quantityText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !packageSize.packItemQuantityText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let trimmedPrice = priceText.trimmingCharacters(in: .whitespacesAndNewlines)
        let hasSupplier = selectedSupplier.supplierId != nil

        let hasAnyBrandInput = !trimmedBrand.isEmpty || hasPackageInput || !trimmedPrice.isEmpty || hasSupplier
        let shouldCreatePresentation = isCreateMode && hasAnyBrandInput
        var presentationPriceCents: Int? = nil

        if shouldCreatePresentation {
            let parsedCents = RecordPriceModel.parsePriceCents(trimmedPrice)
            let priceValid = parsedCents != nil
            let qtyValid = packageSize.isValid

            isPriceInvalid = !priceValid
            isPackageQuantityInvalid = !qtyValid

            if !priceValid || !qtyValid {
                errorMessage = String(localized: "Revisa el precio y el tamaño del paquete.")
                return nil
            }

            presentationPriceCents = parsedCents
        } else {
            isPriceInvalid = false
            isPackageQuantityInvalid = false
        }

        let trimmedGroup = group.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalGroup: String?
        if trimmedGroup.isEmpty {
            finalGroup = nil
        } else {
            let excludingId: String? = switch mode {
            case .create: nil
            case .edit(let id): id
            }
            if let existing = store.data.existingCatalogGroup(matching: trimmedGroup, excludingIngredientId: excludingId) {
                finalGroup = existing
            } else {
                finalGroup = trimmedGroup
            }
        }

        let trimmedNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalNotes: String? = trimmedNotes.isEmpty ? nil : trimmedNotes

        let conversionInputs = conversions.compactMap { conv -> IngredientConversion? in
            guard let qty = resolveConversionQuantityInBase(for: conv) else { return nil }
            return IngredientConversion(unitId: conv.unitId, quantityInBase: qty)
        }

        do {
            switch mode {
            case .create:
                let createdIngredient: Ingredient = try store.mutate { data, ctx in
                    try data.createIngredient(
                        name: trimmedName,
                        baseUnit: baseUnit,
                        group: finalGroup,
                        notes: finalNotes,
                        conversions: conversionInputs,
                        ctx: ctx
                    )
                }

                if shouldCreatePresentation {
                    let trimmedBrand = brandText.trimmingCharacters(in: .whitespacesAndNewlines)
                    let finalBrand = trimmedBrand.isEmpty ? "Sin marca" : trimmedBrand
                    do {
                        if packageSize.isPiecesMode {
                            guard let pieces = packageSize.packCount,
                                  let packItemQty = Quantity.parse(packageSize.packItemQuantityText) else {
                                return nil
                            }
                            try store.mutate { data, ctx in
                                try data.createPresentation(
                                    ingredientId: createdIngredient.id,
                                    brand: finalBrand,
                                    supplierId: selectedSupplier.supplierId,
                                    packageQuantity: "\(pieces)",
                                    packageUnitId: nil,
                                    packCount: pieces,
                                    packItemQuantity: packItemQty,
                                    packItemUnitId: packageSize.selectedPackItemUnit?.id,
                                    barcode: nil,
                                    priceCents: presentationPriceCents,
                                    ctx: ctx
                                )
                            }
                        } else {
                            guard let parsedQty = Quantity.parse(packageSize.quantityText),
                                  let unit = packageSize.selectedUnit else {
                                return nil
                            }
                            try store.mutate { data, ctx in
                                try data.createPresentation(
                                    ingredientId: createdIngredient.id,
                                    brand: finalBrand,
                                    supplierId: selectedSupplier.supplierId,
                                    packageQuantity: parsedQty,
                                    packageUnitId: unit.id,
                                    packCount: nil,
                                    packItemQuantity: nil,
                                    packItemUnitId: nil,
                                    barcode: nil,
                                    priceCents: presentationPriceCents,
                                    ctx: ctx
                                )
                            }
                        }
                        hasSuccessfullySaved = true
                        if usesDraft {
                            DraftStore.shared.discard(draftKey)
                        }
                        return createdIngredient
                    } catch {
                        hasSavedIngredientWithoutPrice = true
                        hasSuccessfullySaved = true
                        if usesDraft {
                            DraftStore.shared.discard(draftKey)
                        }
                        onIngredientCreated?(createdIngredient)
                        errorMessage = String(localized: "Guardamos el ingrediente, pero no el precio. Agrégalo desde Marcas en el ingrediente.")
                        return nil
                    }
                } else {
                    hasSuccessfullySaved = true
                    if usesDraft {
                        DraftStore.shared.discard(draftKey)
                    }
                    return createdIngredient
                }

            case .edit(let ingredientId):
                let response: Ingredient = try store.mutate { data, ctx in
                    try data.updateIngredient(
                        id: ingredientId,
                        name: trimmedName,
                        baseUnit: baseUnit,
                        group: .some(finalGroup),
                        notes: .some(finalNotes),
                        conversions: conversionInputs,
                        ctx: ctx
                    )
                }
                hasSuccessfullySaved = true
                if usesDraft {
                    DraftStore.shared.discard(draftKey)
                }
                return response
            }
        } catch let domainError as DomainError {
            handleDomainError(domainError)
            return nil
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    private func handleDomainError(_ error: DomainError) {
        switch error.code {
        case "DUPLICATE_NAME":
            errorMessage = String(localized: "Ya tienes un ingrediente con ese nombre.")
        case "IN_USE":
            errorMessage = String(localized: "No se puede: ya tiene marcas o una receta lo usa con esa medida.")
        case "INVALID_REFERENCE":
            errorMessage = String(localized: "Una de las unidades ya no existe. Vuelve a abrir el formulario.")
        default:
            errorMessage = error.detail
        }
    }
}

// MARK: - Vista del formulario

struct IngredientFormView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var model: IngredientFormModel
    var onSave: ((Ingredient) -> Void)?

    @State private var showingUnitPicker = false
    @State private var showingBaseUnitHelp = false
    @State private var showingConversionsHelp = false
    @State private var showingCancelConfirmation = false

    init(
        mode: IngredientFormMode,
        initialName: String = "",
        store: LocalStore = .shared,
        usesDraft: Bool = true,
        onSave: ((Ingredient) -> Void)? = nil
    ) {
        self._model = State(initialValue: IngredientFormModel(
            mode: mode,
            initialName: initialName,
            store: store,
            usesDraft: usesDraft
        ))
        self.onSave = onSave
    }

    #if DEBUG
    init(previewModel: IngredientFormModel) {
        self._model = State(initialValue: previewModel)
        self.onSave = nil
    }
    #endif

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if let savedAt = model.restoredDraftSavedAt {
                        DraftRestoredBanner(savedAt: savedAt) {
                            withAnimation(Motion.animation(Motion.content, reduceMotion: reduceMotion)) {
                                model.discardDraft()
                            }
                        }
                        .listRowInsets(EdgeInsets(top: Spacing.xs, leading: Spacing.lg, bottom: Spacing.xs, trailing: Spacing.lg))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                    }

                    nameField
                        .listRowInsets(EdgeInsets(top: Spacing.xs, leading: Spacing.lg, bottom: Spacing.xs, trailing: Spacing.lg))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)

                    groupField
                        .listRowInsets(EdgeInsets(top: Spacing.xs, leading: Spacing.lg, bottom: Spacing.xs, trailing: Spacing.lg))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)

                    notesField
                        .listRowInsets(EdgeInsets(top: Spacing.xs, leading: Spacing.lg, bottom: Spacing.xs, trailing: Spacing.lg))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)

                    if !model.isCreateMode {
                        buyingUnitField
                            .listRowInsets(EdgeInsets(top: Spacing.xs, leading: Spacing.lg, bottom: Spacing.xs, trailing: Spacing.lg))
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                    }
                }

                if model.isCreateMode {
                    Section {
                        brandField
                            .listRowInsets(EdgeInsets(top: Spacing.xs, leading: Spacing.lg, bottom: Spacing.xs, trailing: Spacing.lg))
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)

                        storePickerField
                            .listRowInsets(EdgeInsets(top: Spacing.xs, leading: Spacing.lg, bottom: Spacing.xs, trailing: Spacing.lg))
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)

                        buyingUnitField
                            .listRowInsets(EdgeInsets(top: Spacing.xs, leading: Spacing.lg, bottom: Spacing.xs, trailing: Spacing.lg))
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)

                        TipView(BrandPackageSizeTip())
                            .tipBackground(.surfaceCard)
                            .listRowInsets(EdgeInsets(top: Spacing.xs, leading: Spacing.lg, bottom: Spacing.xs, trailing: Spacing.lg))
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)

                        PackageSizeField(input: model.packageSize, isInvalid: model.isPackageQuantityInvalid)
                            .listRowInsets(EdgeInsets(top: Spacing.xs, leading: Spacing.lg, bottom: Spacing.xs, trailing: Spacing.lg))
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)

                        priceField
                            .listRowInsets(EdgeInsets(top: Spacing.xs, leading: Spacing.lg, bottom: Spacing.xs, trailing: Spacing.lg))
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                    } header: {
                        Text("Primera marca")
                    } footer: {
                        Text("El ingrediente es general, como harina de trigo; aquí va la marca que compras, dónde y a cuánto. La marca, la tienda, el paquete y el precio son opcionales; puedes agregar más marcas después.")
                    }
                }

                Section {
                    TipView(IngredientConversionsTip())
                        .tipBackground(.surfaceCard)

                    // Que no parezca un ejemplo: estos valores ya están puestos y se guardan (usuario, 2026-11-18).
                    if let autofillName = autofilledConversionsName {
                        Label("Autorrellenado para \(autofillName). Son medidas comunes; cámbialas si las tuyas son distintas.", systemImage: "wand.and.stars")
                            .font(.footnote)
                            .foregroundStyle(.inkMuted)
                            .transition(.opacity)
                    }

                    if model.conversions.isEmpty {
                        Text("Aún no agregas equivalencias.")
                            .font(.subheadline)
                            .foregroundStyle(.inkMuted)
                    } else {
                        ForEach($model.conversions) { $conversion in
                            conversionRow(for: $conversion)
                                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                    Button(role: .destructive) {
                                        withAnimation(Motion.animation(Motion.content, reduceMotion: reduceMotion)) {
                                            model.removeConversion(id: conversion.id)
                                        }
                                    } label: {
                                        Label("Quitar", systemImage: "trash")
                                    }
                                }
                        }
                    }

                    if !model.applicableCommonConversions.isEmpty {
                        Button {
                            withAnimation(Motion.animation(Motion.content, reduceMotion: reduceMotion)) {
                                model.addCommonConversions()
                            }
                        } label: {
                            Text("Agregar equivalencias comunes (\(model.applicableCommonConversions.count))")
                        }
                        .buttonStyle(.kitchenSecondary)
                    }

                    Button {
                        showingUnitPicker = true
                    } label: {
                        HStack(spacing: Spacing.xs) {
                            Image(systemName: "plus.circle.fill")
                            Text("Agregar equivalencia")
                        }
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Color.accentColor)
                    }
                    .disabled(model.availableUnits.isEmpty)
                } header: {
                    equivalenciasHeader
                }

                Section {
                    if let errorMessage = model.errorMessage {
                        Text(errorMessage)
                            .font(.subheadline)
                            .foregroundStyle(.warningText)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, Spacing.xs)
                    }

                    Button(model.saveButtonTitle) {
                        if model.hasSavedIngredientWithoutPrice {
                            dismiss()
                            return
                        }
                        if let saved = model.save(onIngredientCreated: onSave) {
                            onSave?(saved)
                            Haptics.success()
                            dismiss()
                        }
                    }
                    .buttonStyle(.kitchenPrimary)
                    .disabled(model.isSaveDisabled)
                }
                .listRowInsets(EdgeInsets(top: Spacing.md, leading: Spacing.lg, bottom: Spacing.xxl, trailing: Spacing.lg))
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(.canvasBackground)
            .navigationTitle(model.mode.title)
            .navigationBarTitleDisplayMode(.inline)
            .keyboardDismissable()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") {
                        if model.hasSavedIngredientWithoutPrice {
                            dismiss()
                            return
                        }
                        if model.usesDraft && model.hasChanges {
                            showingCancelConfirmation = true
                        } else {
                            if model.usesDraft {
                                model.discardDraft()
                            }
                            dismiss()
                        }
                    }
                }
            }
            .confirmationDialog(
                "¿Qué hacemos con lo que escribiste?",
                isPresented: $showingCancelConfirmation,
                titleVisibility: .visible
            ) {
                Button("Guardar borrador") {
                    model.saveDraft()
                    dismiss()
                }
                Button("Descartar cambios", role: .destructive) {
                    model.hasDiscardedChanges = true
                    model.discardDraft()
                    dismiss()
                }
                Button("Seguir editando", role: .cancel) {}
            }
            .onDisappear {
                guard model.usesDraft else { return }
                // Se vuelve a guardar aunque ya hubiera borrador (por ejemplo, del paso a segundo plano): trae lo último.
                if model.hasSuccessfullySaved || model.hasDiscardedChanges {
                    return
                }
                if model.hasChanges {
                    model.saveDraft()
                } else {
                    model.discardDraft()
                }
            }
            .onChange(of: scenePhase) { _, newPhase in
                guard model.usesDraft else { return }
                if newPhase == .background {
                    if !model.hasSuccessfullySaved && !model.hasDiscardedChanges && model.hasChanges {
                        model.saveDraft()
                    }
                }
            }
            .sheet(isPresented: $showingUnitPicker) {
                UnitPickerSheet(units: model.availableUnits) { unit in
                    withAnimation(Motion.animation(Motion.content, reduceMotion: reduceMotion)) {
                        model.addConversion(for: unit)
                    }
                }
            }
            .sheet(isPresented: $showingBaseUnitHelp) {
                BaseUnitHelpSheet()
                    .presentationDetents([.medium, .large])
            }
            .sheet(isPresented: $showingConversionsHelp) {
                ConversionsHelpSheet()
            }
            .onChange(of: model.name) { _, _ in
                guard model.isCreateMode else { return }
                withAnimation(Motion.animation(Motion.content, reduceMotion: reduceMotion)) {
                    model.applySuggestionIfNeeded()
                }
            }
        }
    }

    // MARK: - Subvistas

    /// Nombre del ingrediente (como lo escribió la persona) si alguna equivalencia sigue autorrellenada; nulo si no.
    private var autofilledConversionsName: String? {
        guard model.conversions.contains(where: { model.isConversionSuggested($0) }) else { return nil }
        let trimmed = model.name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? String(localized: "este ingrediente") : trimmed
    }

    private var nameField: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            KitchenTextField(label: String(localized: "Nombre"), text: $model.name)

            if model.isCreateMode, model.appliedSuggestion != nil {
                Text("Llenamos el grupo, cómo se mide y las equivalencias con valores comunes. Cámbialos si los tuyos son distintos; para más precisión, pésalo en tu báscula.")
                    .font(.footnote)
                    .foregroundStyle(.inkMuted)
                    .padding(.horizontal, Spacing.xs)
                    .transition(.opacity)
            }
        }
    }

    private var buyingUnitField: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            buyingUnitHeader

            if dynamicTypeSize.isAccessibilitySize {
                Picker("¿Cómo lo mides en tus recetas?", selection: Binding(
                    get: { model.baseUnit },
                    set: {
                        model.hasManuallyChangedBaseUnit = true
                        model.onBaseUnitChanged(to: $0)
                    }
                )) {
                    Text("Se pesa (g)").tag(BaseUnit.g)
                    Text("Es líquido (ml)").tag(BaseUnit.ml)
                    Text("Se cuenta (piezas)").tag(BaseUnit.pz)
                }
                .pickerStyle(.menu)
                .padding(.horizontal, Spacing.md)
                .frame(minHeight: 48)
                .background(.surfaceInput, in: .rect(cornerRadius: Radius.control))
                .overlay {
                    RoundedRectangle(cornerRadius: Radius.control)
                        .strokeBorder(Color.borderInput, lineWidth: 1.5)
                }
            } else {
                Picker("¿Cómo lo mides en tus recetas?", selection: Binding(
                    get: { model.baseUnit },
                    set: {
                        model.hasManuallyChangedBaseUnit = true
                        model.onBaseUnitChanged(to: $0)
                    }
                )) {
                    Text("Se pesa").tag(BaseUnit.g)
                    Text("Es líquido").tag(BaseUnit.ml)
                    Text("Se cuenta").tag(BaseUnit.pz)
                }
                .pickerStyle(.segmented)
            }

            Text(model.baseUnitHelpText)
                .font(.footnote)
                .foregroundStyle(.inkMuted)
        }
    }

    @ViewBuilder
    private var buyingUnitHeader: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text("¿Cómo lo mides en tus recetas?")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.inkPrimary)

                Button {
                    showingBaseUnitHelp = true
                } label: {
                    HStack(spacing: Spacing.xs) {
                        Image(systemName: "questionmark.circle")
                        Text("¿Cuál elijo?")
                    }
                    .font(.subheadline)
                    .foregroundStyle(.tint)
                }
                .buttonStyle(.plain)
            }
        } else {
            HStack {
                Text("¿Cómo lo mides en tus recetas?")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.inkPrimary)

                Spacer()

                Button {
                    showingBaseUnitHelp = true
                } label: {
                    HStack(spacing: Spacing.xs) {
                        Image(systemName: "questionmark.circle")
                        Text("¿Cuál elijo?")
                    }
                    .font(.subheadline)
                    .foregroundStyle(.tint)
                }
                .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder
    private var equivalenciasHeader: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text("Equivalencias")
                Button {
                    showingConversionsHelp = true
                } label: {
                    HStack(spacing: Spacing.xs) {
                        Image(systemName: "questionmark.circle")
                        Text("¿Qué es esto?")
                    }
                    .font(.subheadline)
                    .foregroundStyle(.tint)
                }
                .buttonStyle(.plain)
            }
            .textCase(nil)
        } else {
            HStack {
                Text("Equivalencias")
                Spacer()
                Button {
                    showingConversionsHelp = true
                } label: {
                    HStack(spacing: Spacing.xs) {
                        Image(systemName: "questionmark.circle")
                        Text("¿Qué es esto?")
                    }
                    .font(.subheadline)
                    .foregroundStyle(.tint)
                }
                .buttonStyle(.plain)
            }
            .textCase(nil)
        }
    }

    private var groupField: some View {
        let suggestions = model.store.data.catalogGroupSuggestions(matching: model.group)
        let hasAnyGroups = !model.store.data.catalogGroupSuggestions().isEmpty

        return VStack(alignment: .leading, spacing: Spacing.xs) {
            KitchenTextField(
                label: String(localized: "Grupo"),
                text: $model.group,
                capitalization: .words
            )

            if !suggestions.isEmpty {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text("Grupos usados:")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.inkMuted)
                        .padding(.horizontal, Spacing.xs)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: Spacing.sm) {
                            ForEach(suggestions, id: \.self) { grp in
                                let isSelected = KitchenData.catalogGroupKey(model.group) == KitchenData.catalogGroupKey(grp)
                                Button {
                                    model.group = grp
                                } label: {
                                    Text(grp)
                                        .font(.footnote.weight(.bold))
                                        .foregroundStyle(isSelected ? .accentTextDeep : .inkPrimary)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 7)
                                        .background(isSelected ? .accentSoftStrong : .neutralSoft, in: .capsule)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding(.top, Spacing.xs)
            } else if !hasAnyGroups {
                Text("Ejemplo: Lácteos, Harinas…")
                    .font(.footnote)
                    .foregroundStyle(.inkMuted)
                    .padding(.horizontal, Spacing.xs)
            }
        }
    }

    private var notesField: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text("Notas")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.inkPrimary)

            TextField("", text: $model.notes, axis: .vertical)
                .font(.body)
                .foregroundStyle(.inkPrimary)
                .lineLimit(3...6)
                .padding(14)
                .frame(minHeight: 88, alignment: .topLeading)
                .background(.surfaceInput, in: .rect(cornerRadius: Radius.card))
                .overlay {
                    RoundedRectangle(cornerRadius: Radius.card)
                        .strokeBorder(Color.borderInput, lineWidth: 1.5)
                }
        }
    }

    @ViewBuilder
    private func conversionRow(for conversion: Binding<FormConversion>) -> some View {
        let isPerPiece = ConversionDisplay.isPerPiece(model.baseUnit)
        let leftLabel = isPerPiece ? String(localized: "1 pieza =") : String(localized: "1 \(conversion.wrappedValue.unitName) =")
        let rightLabel = isPerPiece ? conversion.wrappedValue.unitAbbreviation : model.baseUnit.symbol
        let isSuggested = model.isConversionSuggested(conversion.wrappedValue)

        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(leftLabel)
                    .font(.body)
                    .foregroundStyle(.inkPrimary)

                HStack(spacing: Spacing.xs) {
                    TextField("0", text: conversion.quantityText)
                        .font(.body)
                        .keyboardType(.decimalPad)
                        .padding(.horizontal, Spacing.md)
                        .frame(minHeight: 44)
                        .background(.surfaceInput, in: .rect(cornerRadius: Radius.control))
                        .overlay {
                            RoundedRectangle(cornerRadius: Radius.control)
                                .strokeBorder(
                                    conversion.wrappedValue.isInvalid ? Color.warningText : Color.borderInput,
                                    lineWidth: conversion.wrappedValue.isInvalid ? 2 : 1
                                )
                        }

                    Text(rightLabel)
                        .font(.body.weight(.medium))
                        .foregroundStyle(.inkPrimary)
                }

                if isSuggested {
                    Text("Autorrellenado")
                        .font(.caption)
                        .foregroundStyle(.inkMuted)
                        .transition(.opacity)
                }
            }
            .padding(.vertical, Spacing.xs)
        } else {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: Spacing.sm) {
                    Text(leftLabel)
                        .font(.body)
                        .foregroundStyle(.inkPrimary)

                    Spacer()

                    TextField("0", text: conversion.quantityText)
                        .font(.body)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .padding(.horizontal, Spacing.md)
                        .frame(width: 90, height: 44)
                        .background(.surfaceInput, in: .rect(cornerRadius: Radius.control))
                        .overlay {
                            RoundedRectangle(cornerRadius: Radius.control)
                                .strokeBorder(
                                    conversion.wrappedValue.isInvalid ? Color.warningText : Color.borderInput,
                                    lineWidth: conversion.wrappedValue.isInvalid ? 2 : 1
                                )
                        }

                    Text(rightLabel)
                        .font(.body.weight(.medium))
                        .foregroundStyle(.inkPrimary)
                }

                if isSuggested {
                    Text("Autorrellenado")
                        .font(.caption)
                        .foregroundStyle(.inkMuted)
                        .transition(.opacity)
                }
            }
            .padding(.vertical, Spacing.xs)
        }
    }

    private var brandField: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            KitchenTextField(
                label: String(localized: "Marca"),
                text: $model.brandText
            )
            Text("Ej. Selecta, Lala…")
                .font(.footnote)
                .foregroundStyle(.inkMuted)
                .padding(.horizontal, Spacing.xs)
        }
    }

    private var storePickerField: some View {
        StorePickerField(
            selection: $model.selectedSupplier,
            store: model.store,
            onError: { model.errorMessage = $0 }
        )
    }

    private var priceField: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text("Precio")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.inkPrimary)
                .accessibilityHidden(true)

            HStack(spacing: Spacing.xs) {
                Text(verbatim: Money.currentSymbol)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.inkMuted)
                    .accessibilityHidden(true)

                TextField("", text: $model.priceText)
                    .keyboardType(.decimalPad)
                    .font(.body)
                    .foregroundStyle(.inkPrimary)
                    .accessibilityLabel("Precio")
            }
            .padding(.horizontal, 18)
            .frame(minHeight: 56)
            .background(.surfaceInput, in: .rect(cornerRadius: Radius.card))
            .overlay {
                RoundedRectangle(cornerRadius: Radius.card)
                    .strokeBorder(
                        model.isPriceInvalid ? Color.warningText : Color.borderInput,
                        lineWidth: model.isPriceInvalid ? 2 : 1.5
                    )
            }

            if model.packageSize.isPiecesMode {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text("Es el precio de todo el paquete.")
                        .font(.footnote)
                        .foregroundStyle(.inkMuted)

                    let trimmedPrice = model.priceText.trimmingCharacters(in: .whitespaces)
                    if let parsedCents = RecordPriceModel.parsePriceCents(trimmedPrice),
                       let pieces = model.packageSize.packCount,
                       pieces > 0 {
                        let perItemCents = CostingMath.roundToCents(Decimal(parsedCents) / Decimal(pieces))
                        Text("Sale a \(Money.format(cents: perItemCents)) cada pieza")
                            .font(.footnote)
                            .foregroundStyle(.inkMuted)
                    }
                }
                .padding(.horizontal, Spacing.xs)
            }
        }
    }
}

// MARK: - Hoja para elegir unidad

struct UnitPickerSheet: View {
    let units: [KitchenUnit]
    let onSelect: (KitchenUnit) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if units.isEmpty {
                    ContentUnavailableView(
                        "No hay más unidades",
                        systemImage: "scalemass",
                        description: Text("Ya agregaste todas las unidades disponibles para este tipo de ingrediente.")
                    )
                } else {
                    List(units) { unit in
                        Button {
                            onSelect(unit)
                            dismiss()
                        } label: {
                            HStack {
                                Text(unit.displayName)
                                    .font(.body)
                                    .foregroundStyle(.inkPrimary)
                                Spacer()
                                Text(unit.displayAbbreviation)
                                    .font(.subheadline)
                                    .foregroundStyle(.inkMuted)
                            }
                        }
                    }
                    .listStyle(.insetGrouped)
                    .scrollContentBackground(.hidden)
                }
            }
            .background(.canvasBackground)
            .navigationTitle("Elegir unidad")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") {
                        dismiss()
                    }
                }
            }
        }
    }
}

// MARK: - Previews

#if DEBUG
#Preview("Nuevo ingrediente") {
    IngredientFormView(mode: .create, store: .preview())
}

#Preview("Nuevo ingrediente - AX3") {
    IngredientFormView(mode: .create, store: .preview())
        .dynamicTypeSize(.accessibility3)
}

#Preview("Nuevo con borrador") {
    let model = IngredientFormModel(mode: .create, store: .preview())
    model.name = "Harina de trigo"
    model.brandText = "Selecta"
    model.priceText = "34.50"
    model.restoredDraftSavedAt = .now.addingTimeInterval(-300)
    return IngredientFormView(previewModel: model)
}

#Preview("Nuevo con borrador - AX3") {
    let model = IngredientFormModel(mode: .create, store: .preview())
    model.name = "Harina de trigo"
    model.brandText = "Selecta"
    model.priceText = "34.50"
    model.restoredDraftSavedAt = .now.addingTimeInterval(-300)
    return IngredientFormView(previewModel: model)
        .dynamicTypeSize(.accessibility3)
}

#Preview("Nuevo con sugerencia") {
    IngredientFormView(mode: .create, initialName: "Harina de trigo", store: .preview())
}

#Preview("Editar ingrediente") {
    IngredientFormView(mode: .edit(ingredientId: "ing-harina"), store: .preview())
}

#Preview("Letra AX3") {
    IngredientFormView(mode: .edit(ingredientId: "ing-harina"), store: .preview())
        .dynamicTypeSize(.accessibility3)
}
#endif
