import Foundation
import SwiftUI
import KitchenDomain
import Observation

/// Borrador del formulario de pedido (Bloque I44).
struct OrderFormDraftItem: Codable, Equatable, Sendable {
    var recipeId: String
    var soldBy: OrderSoldBy
    var quantityText: String
    var unitPriceText: String
    var hasCustomPrice: Bool
}

struct OrderFormDraft: Codable, Equatable, Sendable {
    var customerId: String?
    var customerName: String
    var customerPhone: String
    var deliveryAt: Date
    var notes: String
    var items: [OrderFormDraftItem]
}

/// Línea de producto en el borrador del formulario (Bloque I18 local-first).
struct DraftOrderItem: Identifiable, Hashable {
    let id: UUID
    var recipeId: String
    var recipeName: String
    var soldBy: OrderSoldBy
    var yieldQuantity: Decimal?
    var yieldUnit: BaseUnit
    var quantityText: String
    var unitPriceText: String
    var suggestedPriceBatchCents: Int?
    var suggestedPriceUnitCents: Int?
    var hasCustomPrice: Bool
    var costCalculationFailed: Bool

    init(
        id: UUID = UUID(),
        recipeId: String,
        recipeName: String,
        soldBy: OrderSoldBy = .batch,
        yieldQuantity: Decimal? = nil,
        yieldUnit: BaseUnit = .pz,
        quantityText: String = "1",
        unitPriceText: String = "",
        suggestedPriceBatchCents: Int? = nil,
        suggestedPriceUnitCents: Int? = nil,
        hasCustomPrice: Bool = false,
        costCalculationFailed: Bool = false
    ) {
        self.id = id
        self.recipeId = recipeId
        self.recipeName = recipeName
        self.soldBy = soldBy
        self.yieldQuantity = yieldQuantity
        self.yieldUnit = yieldUnit
        self.quantityText = quantityText
        self.unitPriceText = unitPriceText
        self.suggestedPriceBatchCents = suggestedPriceBatchCents
        self.suggestedPriceUnitCents = suggestedPriceUnitCents
        self.hasCustomPrice = hasCustomPrice
        self.costCalculationFailed = costCalculationFailed
    }

    /// La receta rinde más de 1 unidad.
    var yieldsMultiple: Bool {
        guard let yield = yieldQuantity else { return false }
        return yield > 1
    }

    /// Título de la primera opción del selector de modo según yieldUnit ("Por pieza", "Por g", "Por ml").
    var unitOptionTitle: String {
        switch yieldUnit {
        case .pz:
            return String(localized: "Por pieza")
        case .g:
            return String(localized: "Por g")
        case .ml:
            return String(localized: "Por ml")
        }
    }

    /// Etiqueta del campo de cantidad según el modo elegido.
    var quantityLabel: String {
        switch soldBy {
        case .unit:
            switch yieldUnit {
            case .pz:
                return String(localized: "Piezas")
            case .g:
                return String(localized: "Gramos")
            case .ml:
                return String(localized: "Mililitros")
            }
        case .batch:
            return String(localized: "Tandas")
        }
    }

    /// Texto "1 tanda = 12 pz" con lo que rinde la receta.
    var yieldSummary: String? {
        guard let yield = yieldQuantity else { return nil }
        let formatted = Quantity.format(DraftOrderItem.formatQuantityForInput(yield))
        return String(localized: "1 tanda = \(formatted) \(yieldUnit.symbol)")
    }

    /// Etiqueta del campo de precio según el modo elegido.
    var priceLabel: String {
        switch soldBy {
        case .unit:
            switch yieldUnit {
            case .pz:
                return String(localized: "Precio por pieza")
            case .g:
                return String(localized: "Precio por g")
            case .ml:
                return String(localized: "Precio por ml")
            }
        case .batch:
            return String(localized: "Precio por tanda")
        }
    }

    /// Precio sugerido correspondiente al modo actual.
    var currentSuggestedPriceCents: Int? {
        switch soldBy {
        case .unit:
            return suggestedPriceUnitCents
        case .batch:
            return suggestedPriceBatchCents
        }
    }

    /// Texto de ayuda debajo del campo de precio ("Tu precio $15.00" o "Te sugerimos cobrar $15.00").
    var priceHelperText: String? {
        guard let price = currentSuggestedPriceCents else { return nil }
        if hasCustomPrice {
            return String(localized: "Tu precio \(Money.format(cents: price))")
        } else {
            return String(localized: "Te sugerimos cobrar \(Money.format(cents: price))")
        }
    }

    /// Cantidad parseada con Quantity.parse; nil si no es un número > 0.
    var parsedQuantity: Decimal? {
        guard let valid = Quantity.parse(quantityText) else { return nil }
        return Decimal(string: valid, locale: Locale(identifier: "en_US_POSIX"))
    }

    /// Validez de la cantidad para guardar.
    var isQuantityValid: Bool {
        Quantity.parse(quantityText) != nil
    }

    /// Cantidad inválida o cero para marcar el campo en la vista.
    var isQuantityInvalid: Bool {
        !isQuantityValid
    }

    /// El botón decrementar del Stepper se desactiva cuando la cantidad es 1 o menor.
    var canDecrementQuantity: Bool {
        guard let current = parsedQuantity else { return false }
        return current > 1
    }

    mutating func incrementQuantity() {
        if let current = parsedQuantity {
            let next = current + 1
            quantityText = DraftOrderItem.formatQuantityForInput(next)
        } else {
            quantityText = "1"
        }
    }

    mutating func decrementQuantity() {
        guard let current = parsedQuantity, current > 1 else { return }
        let next = max(Decimal(1), current - 1)
        quantityText = DraftOrderItem.formatQuantityForInput(next)
    }

    /// Cambia el modo entre .batch y .unit según la regla del bloque I12 / I18.
    mutating func changeMode(to newMode: OrderSoldBy) {
        guard newMode != soldBy else { return }
        soldBy = newMode
        switch newMode {
        case .batch:
            quantityText = "1"
            if let suggested = suggestedPriceBatchCents {
                unitPriceText = CurrencyMath.formatForInput(cents: suggested)
            } else {
                unitPriceText = ""
            }
        case .unit:
            if let yield = yieldQuantity {
                quantityText = DraftOrderItem.formatQuantityForInput(yield)
            } else {
                quantityText = "1"
            }
            if let suggested = suggestedPriceUnitCents {
                unitPriceText = CurrencyMath.formatForInput(cents: suggested)
            } else {
                unitPriceText = ""
            }
        }
    }

    static func formatQuantityForInput(_ decimal: Decimal) -> String {
        NSDecimalNumber(decimal: decimal).description(withLocale: Locale(identifier: "en_US_POSIX"))
    }
}

/// Modelo de presentación para el formulario de nuevo o editar pedido (MVVM, Regla 5 / Bloque I18 local-first).
@Observable
final class OrderFormModel {
    enum Mode: Equatable, Sendable {
        case create
        case edit(orderId: String)
    }

    let mode: Mode
    var store: LocalStore
    let usesDraft: Bool

    var customerId: String? = nil
    var customerName: String = ""
    var customerPhone: String = ""
    var deliveryAt: Date
    var notes: String = ""
    var items: [DraftOrderItem] = []

    var draftSavedAt: Date?
    var omittedRecipesCount: Int = 0

    var isSaving = false
    var errorMessage: String?
    private(set) var isFinished = false

    // Snapshots del estado con el que abrió el formulario (sin borrador)
    private var baseCustomerId: String?
    private var baseCustomerName: String = ""
    private var baseCustomerPhone: String = ""
    private var baseDeliveryAt: Date
    private var baseNotes: String = ""
    private var baseItems: [DraftOrderItem] = []
    private var baseUpdatedAt: Date?

    var isEditing: Bool {
        if case .edit = mode { return true }
        return false
    }

    var editingOrderId: String? {
        if case .edit(let id) = mode { return id }
        return nil
    }

    var canSave: Bool {
        let hasValidCustomer = (customerId != nil) || (isEditing && !customerName.trimmingCharacters(in: .whitespaces).isEmpty)
        guard hasValidCustomer else { return false }
        guard !items.isEmpty else { return false }
        for item in items {
            guard let cents = CurrencyMath.parseCents(from: item.unitPriceText), cents >= 0 else {
                return false
            }
            guard item.isQuantityValid else { return false }
        }
        return !isSaving
    }

    /// Hay al menos una línea de una receta que rinde más de 1 (regla de OrderSoldByTip).
    var hasRecipeYieldingSeveral: Bool {
        items.contains(where: \.yieldsMultiple)
    }

    /// ID de la primera línea que tiene selector (rinden más de 1).
    var firstYieldingSeveralItemId: UUID? {
        items.first(where: \.yieldsMultiple)?.id
    }

    /// Hay cambios si cualquiera de los campos es distinto de como abrió el formulario.
    /// En "nuevo", la fecha de entrega por defecto no cuenta como cambio por sí sola.
    var hasChanges: Bool {
        if customerId != baseCustomerId { return true }
        if customerName != baseCustomerName { return true }
        if customerPhone != baseCustomerPhone { return true }
        if notes != baseNotes { return true }
        if hasItemsChanged { return true }

        // La fecha de entrega por defecto en "nuevo" no cuenta como cambio por sí sola.
        if abs(deliveryAt.timeIntervalSince(baseDeliveryAt)) >= 60 {
            return true
        }

        return false
    }

    private var hasItemsChanged: Bool {
        if items.count != baseItems.count { return true }
        for (item, baseItem) in zip(items, baseItems) {
            if item.recipeId != baseItem.recipeId { return true }
            if item.soldBy != baseItem.soldBy { return true }
            if item.quantityText != baseItem.quantityText { return true }
            if item.unitPriceText != baseItem.unitPriceText { return true }
            if item.hasCustomPrice != baseItem.hasCustomPrice { return true }
        }
        return false
    }

    var draftKey: DraftStore.Key {
        Self.draftKey(for: mode)
    }

    private static func draftKey(for mode: Mode) -> DraftStore.Key {
        switch mode {
        case .create:
            return .new(.order)
        case .edit(let orderId):
            return .edit(.order, id: orderId)
        }
    }

    init(
        mode: Mode = .create,
        store: LocalStore = .shared,
        usesDraft: Bool = true,
        draftItems: [DraftOrderItem]? = nil,
        initialDraftSavedAt: Date? = nil,
        omittedRecipesCount: Int = 0
    ) {
        self.mode = mode
        self.store = store
        self.usesDraft = usesDraft

        switch mode {
        case .create:
            self.customerId = nil
            self.customerName = ""
            self.customerPhone = ""
            let calendar = Calendar.current
            let tomorrow = calendar.date(byAdding: .day, value: 1, to: Date.now) ?? Date.now
            let defaultDelivery = calendar.date(bySettingHour: 16, minute: 0, second: 0, of: tomorrow) ?? tomorrow
            self.deliveryAt = defaultDelivery
            self.notes = ""
            self.items = []

            self.baseCustomerId = nil
            self.baseCustomerName = ""
            self.baseCustomerPhone = ""
            self.baseDeliveryAt = defaultDelivery
            self.baseNotes = ""
            self.baseItems = []
            self.baseUpdatedAt = nil

        case .edit(let orderId):
            if let order = try? store.data.order(id: orderId) {
                self.customerId = order.customerId
                self.customerName = order.customerName
                self.customerPhone = order.customerPhone ?? ""
                self.deliveryAt = order.deliveryAt
                self.notes = order.notes ?? ""

                let costing = store.data.costingIndex()
                let loadedItems: [DraftOrderItem] = order.items.map { item in
                    let rec = store.data.recipe(id: item.recipeId)
                    let yieldDec = rec.flatMap { Decimal(string: $0.yieldQuantity, locale: Locale(identifier: "en_US_POSIX")) }
                    let yieldUnit = rec?.yieldUnit ?? (item.unitLabel ?? .pz)

                    var batchPrice: Int? = nil
                    var unitPrice: Int? = nil
                    var hasCustomPrice = false
                    if let rec {
                        if let cost = try? costing.calculateRecipeCost(recipe: rec, version: nil, now: Date()) {
                            hasCustomPrice = (rec.salePriceCents != nil)
                            batchPrice = store.data.defaultLinePriceCents(recipeId: rec.id, soldBy: .batch, cost: cost)
                            unitPrice = store.data.defaultLinePriceCents(recipeId: rec.id, soldBy: .unit, cost: cost)
                        }
                    }

                    return DraftOrderItem(
                        recipeId: item.recipeId,
                        recipeName: item.recipeName,
                        soldBy: item.soldBy,
                        yieldQuantity: yieldDec,
                        yieldUnit: yieldUnit,
                        quantityText: item.quantity,
                        unitPriceText: CurrencyMath.formatForInput(cents: item.unitPriceCents),
                        suggestedPriceBatchCents: batchPrice,
                        suggestedPriceUnitCents: unitPrice,
                        hasCustomPrice: hasCustomPrice,
                        costCalculationFailed: false
                    )
                }

                self.items = loadedItems
                self.baseCustomerId = order.customerId
                self.baseCustomerName = order.customerName
                self.baseCustomerPhone = order.customerPhone ?? ""
                self.baseDeliveryAt = order.deliveryAt
                self.baseNotes = order.notes ?? ""
                self.baseItems = loadedItems
                self.baseUpdatedAt = order.updatedAt
            } else {
                let now = Date.now
                self.customerId = nil
                self.customerName = ""
                self.customerPhone = ""
                self.deliveryAt = now
                self.notes = ""
                self.items = []

                self.baseCustomerId = nil
                self.baseCustomerName = ""
                self.baseCustomerPhone = ""
                self.baseDeliveryAt = now
                self.baseNotes = ""
                self.baseItems = []
                self.baseUpdatedAt = nil
            }
        }

        if let draftItems {
            self.items = draftItems
            self.baseItems = draftItems
        }

        // Cargar borrador si aplica
        if usesDraft && draftItems == nil {
            let key = Self.draftKey(for: mode)
            if let saved = DraftStore.shared.load(key, as: OrderFormDraft.self, currentUpdatedAt: baseUpdatedAt) {
                applyDraft(saved.value)
                self.draftSavedAt = saved.savedAt
            }
        }

        if let initialDraftSavedAt {
            self.draftSavedAt = initialDraftSavedAt
            self.omittedRecipesCount = omittedRecipesCount
        }
    }

    /// Selecciona un cliente de KitchenKit.
    func selectCustomer(_ customer: Customer) {
        self.customerId = customer.id
        self.customerName = customer.name
        self.customerPhone = customer.phone ?? ""
    }

    /// Reconstruye una línea de producto con sus precios sugeridos y rendimientos, igual que al agregar la receta.
    func makeDraftOrderItem(recipe: Recipe) -> DraftOrderItem {
        let yieldQty = Decimal(string: recipe.yieldQuantity, locale: Locale(identifier: "en_US_POSIX")) ?? 1
        let startsAsUnit = yieldQty > 1
        let initialSoldBy: OrderSoldBy = startsAsUnit ? .unit : .batch
        let initialQuantityText = startsAsUnit ? DraftOrderItem.formatQuantityForInput(yieldQty) : "1"

        let costing = store.data.costingIndex()
        let cost = try? costing.calculateRecipeCost(recipe: recipe, version: nil, now: Date())

        let hasCustomPrice = (cost != nil && recipe.salePriceCents != nil)
        let batchPrice = cost.map { store.data.defaultLinePriceCents(recipeId: recipe.id, soldBy: .batch, cost: $0) }
        let unitPrice = cost.map { store.data.defaultLinePriceCents(recipeId: recipe.id, soldBy: .unit, cost: $0) }

        let initialPriceCents = startsAsUnit ? unitPrice : batchPrice
        let initialPriceText: String
        if let cents = initialPriceCents {
            initialPriceText = CurrencyMath.formatForInput(cents: cents)
        } else {
            initialPriceText = ""
        }

        return DraftOrderItem(
            recipeId: recipe.id,
            recipeName: recipe.name,
            soldBy: initialSoldBy,
            yieldQuantity: yieldQty,
            yieldUnit: recipe.yieldUnit,
            quantityText: initialQuantityText,
            unitPriceText: initialPriceText,
            suggestedPriceBatchCents: batchPrice,
            suggestedPriceUnitCents: unitPrice,
            hasCustomPrice: hasCustomPrice,
            costCalculationFailed: cost == nil
        )
    }

    /// Agrega una receta seleccionada:
    /// Si yieldQuantity > 1, empieza por pieza con cantidad igual al rendimiento y precio por unidad.
    /// Si rinde 1, empieza por tanda con cantidad 1 y precio por tanda.
    func addRecipe(_ recipeItem: RecipeListItem) {
        items.append(makeDraftOrderItem(recipe: recipeItem.recipe))
    }

    /// Aplica un borrador recuperado, reconstruyendo cada línea activa y omitiendo las recetas borradas o inexistentes.
    private func applyDraft(_ draft: OrderFormDraft) {
        self.customerName = draft.customerName
        self.customerPhone = draft.customerPhone
        if let custId = draft.customerId {
            if (try? store.data.customer(id: custId)) != nil {
                self.customerId = custId
            } else {
                self.customerId = nil
            }
        } else {
            self.customerId = nil
        }

        self.deliveryAt = draft.deliveryAt
        self.notes = draft.notes

        var restoredItems: [DraftOrderItem] = []
        var omitted = 0

        for draftItem in draft.items {
            if let recipe = store.data.recipe(id: draftItem.recipeId) {
                var item = makeDraftOrderItem(recipe: recipe)
                item.soldBy = draftItem.soldBy
                item.quantityText = draftItem.quantityText
                item.unitPriceText = draftItem.unitPriceText
                item.hasCustomPrice = draftItem.hasCustomPrice
                restoredItems.append(item)
            } else {
                omitted += 1
            }
        }

        self.items = restoredItems
        self.omittedRecipesCount = omitted
    }

    /// Elimina una línea de producto.
    func removeItem(id: UUID) {
        items.removeAll { $0.id == id }
    }

    /// Guarda el borrador si los borradores están activos.
    func saveDraft() {
        guard usesDraft else { return }
        let draft = OrderFormDraft(
            customerId: customerId,
            customerName: customerName,
            customerPhone: customerPhone,
            deliveryAt: deliveryAt,
            notes: notes,
            items: items.map {
                OrderFormDraftItem(
                    recipeId: $0.recipeId,
                    soldBy: $0.soldBy,
                    quantityText: $0.quantityText,
                    unitPriceText: $0.unitPriceText,
                    hasCustomPrice: $0.hasCustomPrice
                )
            }
        )
        DraftStore.shared.save(draft, for: draftKey, baseUpdatedAt: baseUpdatedAt)
    }

    /// Guarda el borrador solo si hay cambios y no se ha finalizado la sesión del formulario.
    func saveDraftIfNeeded() {
        guard usesDraft, !isFinished, hasChanges else { return }
        saveDraft()
    }

    /// Descartar desde el aviso: borra el borrador y vuelve los campos a como abrió el formulario.
    func discardDraftAndReset() {
        if usesDraft {
            DraftStore.shared.discard(draftKey)
        }
        customerId = baseCustomerId
        customerName = baseCustomerName
        customerPhone = baseCustomerPhone
        deliveryAt = baseDeliveryAt
        notes = baseNotes
        items = baseItems
        draftSavedAt = nil
        omittedRecipesCount = 0
    }

    /// Descartar cambios y cerrar.
    func cancelAndDiscardChanges() {
        if usesDraft {
            DraftStore.shared.discard(draftKey)
        }
        isFinished = true
    }

    /// Cancelar sin cambios: borra cualquier borrador de esa llave y cierra.
    func cancelWithoutChanges() {
        if usesDraft {
            DraftStore.shared.discard(draftKey)
        }
        isFinished = true
    }

    func markFinished() {
        isFinished = true
    }

    /// Manejo al desaparecer la vista (por ejemplo deslizar hacia abajo).
    func handleDisappear() {
        guard !isFinished else { return }
        if hasChanges {
            saveDraft()
        } else {
            if usesDraft {
                DraftStore.shared.discard(draftKey)
            }
        }
    }

    /// Guarda el pedido aplicando las reglas de KitchenKit.
    func save() throws -> Order {
        isSaving = true
        errorMessage = nil
        defer { isSaving = false }

        let payloadItems = items.compactMap { item -> OrderItemDraft? in
            guard let cents = CurrencyMath.parseCents(from: item.unitPriceText) else { return nil }
            guard let quantityString = Quantity.parse(item.quantityText) else { return nil }
            return OrderItemDraft(
                recipeId: item.recipeId,
                soldBy: item.soldBy,
                quantity: quantityString,
                unitPriceCents: cents
            )
        }

        let trimmedName = customerName.trimmingCharacters(in: .whitespaces)
        let trimmedPhone = customerPhone.trimmingCharacters(in: .whitespaces)
        let phoneValue = trimmedPhone.isEmpty ? nil : trimmedPhone
        let trimmedNotes = notes.trimmingCharacters(in: .whitespaces)
        let notesValue = trimmedNotes.isEmpty ? nil : trimmedNotes

        do {
            if let editingOrderId {
                let updated = try store.mutate { data, ctx in
                    try data.updateOrder(
                        id: editingOrderId,
                        customerId: customerId,
                        customerName: trimmedName.isEmpty ? nil : trimmedName,
                        customerPhone: phoneValue,
                        deliveryAt: deliveryAt,
                        status: nil,
                        notes: notesValue,
                        items: payloadItems,
                        ctx: ctx
                    )
                }
                if usesDraft {
                    DraftStore.shared.discard(draftKey)
                }
                isFinished = true
                return updated
            } else {
                let created = try store.mutate { data, ctx in
                    try data.createOrder(
                        customerId: customerId,
                        customerName: trimmedName.isEmpty ? nil : trimmedName,
                        customerPhone: phoneValue,
                        deliveryAt: deliveryAt,
                        items: payloadItems,
                        notes: notesValue,
                        ctx: ctx
                    )
                }
                if usesDraft {
                    DraftStore.shared.discard(draftKey)
                }
                isFinished = true
                return created
            }
        } catch let domainError as DomainError {
            switch domainError.code {
            case "PAYMENT_EXCEEDS_BALANCE":
                errorMessage = String(localized: "Con este cambio el total quedaría por debajo de lo que ya te pagaron.")
            case "CUSTOMER_REQUIRED":
                errorMessage = String(localized: "Elige un cliente o escribe su nombre.")
            case "INVALID_REFERENCE":
                errorMessage = String(localized: "Una de las recetas ya no existe.")
            default:
                errorMessage = domainError.detail
            }
            throw domainError
        } catch {
            errorMessage = error.localizedDescription
            throw error
        }
    }
}
