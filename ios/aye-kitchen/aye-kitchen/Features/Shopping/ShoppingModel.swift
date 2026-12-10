import Foundation
import KitchenDomain
import Observation

/// Rango de fechas para seleccionar pedidos candidatos en el modo compras.
enum ShoppingRangeChoice: String, Codable, CaseIterable, Identifiable, Sendable {
    case week
    case twoWeeks
    case custom

    var id: String { rawValue }

    var label: String {
        switch self {
        case .week: String(localized: "7 días")
        case .twoWeeks: String(localized: "14 días")
        case .custom: String(localized: "Elegir")
        }
    }

    var daysAhead: Int {
        switch self {
        case .week: 7
        case .twoWeeks: 14
        case .custom: 60
        }
    }
}

/// Borrador del flujo de compras guardado en `DraftStore` (.new(.shopping)).
struct ShoppingTripDraft: Codable, Equatable, Sendable {
    var rangeChoice: ShoppingRangeChoice
    var selectedOrderIds: [String]
    var purchases: [String: ShoppingPurchaseDraft]
    var startedAt: Date
}

/// Modelo compartido para todo el flujo de lista de compras y modo compras.
@Observable
final class ShoppingModel {
    let store: LocalStore

    var rangeChoice: ShoppingRangeChoice
    var selectedOrderIds: [String]
    var purchases: [String: ShoppingPurchaseDraft]
    var startedAt: Date

    private(set) var restoredDraftSavedAt: Date?
    private(set) var candidateOrders: [Order] = []
    private(set) var list: ShoppingList = ShoppingList()

    private var lastRevision: Int = -1
    private var isCompleted: Bool = false

    /// Verdadero en cuanto la compra se guardó: evita guardarla dos veces (doble toque).
    var isTripCompleted: Bool { isCompleted }

    init(store: LocalStore = .shared, restoreDraft: Bool = true) {
        self.store = store

        if restoreDraft,
           let draft = DraftStore.shared.load(.new(.shopping), as: ShoppingTripDraft.self) {
            self.rangeChoice = draft.value.rangeChoice
            self.startedAt = draft.value.startedAt
            self.restoredDraftSavedAt = draft.savedAt
            self.selectedOrderIds = Self.sanitizedOrderIds(draft.value.selectedOrderIds, in: store.data)
            self.purchases = Self.sanitizedPurchases(draft.value.purchases, in: store.data)
            self.recomputeCandidateOrders()
            self.recomputeList()
        } else {
            self.rangeChoice = .week
            self.startedAt = Date()
            self.restoredDraftSavedAt = nil
            self.purchases = [:]
            self.selectedOrderIds = []
            self.recomputeCandidateOrders()
            self.selectedOrderIds = self.candidateOrders.map(\.id)
            self.recomputeList()
        }
        self.lastRevision = store.revision
    }

    // MARK: - Acciones de configuración y selección

    func selectRange(_ choice: ShoppingRangeChoice) {
        rangeChoice = choice
        recomputeCandidateOrders()
        if choice == .custom {
            selectedOrderIds = []
        } else {
            selectedOrderIds = candidateOrders.map(\.id)
        }
        recomputeList()
    }

    func isOrderSelected(_ orderId: String) -> Bool {
        selectedOrderIds.contains(orderId)
    }

    func setOrderSelected(_ orderId: String, isSelected: Bool) {
        if isSelected {
            if !selectedOrderIds.contains(orderId) {
                selectedOrderIds.append(orderId)
            }
        } else {
            selectedOrderIds.removeAll { $0 == orderId }
        }
        recomputeList()
    }

    // MARK: - Acciones del carrito

    func savePurchase(_ draft: ShoppingPurchaseDraft) {
        purchases[draft.ingredientId] = draft
        saveDraft()
    }

    func removePurchase(ingredientId: String) {
        purchases.removeValue(forKey: ingredientId)
        saveDraft()
    }

    func resetTrip() {
        purchases = [:]
        restoredDraftSavedAt = nil
        startedAt = Date()
        isCompleted = false
        DraftStore.shared.discard(.new(.shopping))
    }

    func discardRestoredDraft() {
        restoredDraftSavedAt = nil
        isCompleted = false
        DraftStore.shared.discard(.new(.shopping))
        rangeChoice = .week
        purchases = [:]
        startedAt = Date()
        recomputeCandidateOrders()
        selectedOrderIds = candidateOrders.map(\.id)
        recomputeList()
    }

    func markTripCompleted() {
        isCompleted = true
        restoredDraftSavedAt = nil
        DraftStore.shared.discard(.new(.shopping))
    }

    func saveDraftOnBackground() {
        guard !isCompleted else { return }
        let hasCartItems = !purchases.isEmpty
        let hasCustomSelection = rangeChoice != .week || Set(selectedOrderIds) != Set(candidateOrders.map(\.id))
        if hasCartItems || hasCustomSelection || restoredDraftSavedAt != nil {
            saveDraft()
        }
    }

    func handleStoreRevisionChange() {
        guard store.revision != lastRevision else { return }
        lastRevision = store.revision
        selectedOrderIds = Self.sanitizedOrderIds(selectedOrderIds, in: store.data)
        purchases = Self.sanitizedPurchases(purchases, in: store.data)
        recomputeCandidateOrders()
        recomputeList()
    }

    // MARK: - Helpers de vista

    func brandName(for purchase: ShoppingPurchaseDraft) -> String {
        if let newBrand = purchase.newBrand {
            return newBrand.brand
        }
        if let presId = purchase.presentationId,
           let pres = store.data.presentations.first(where: { $0.id == presId }) {
            return pres.brand
        }
        return String(localized: "Marca")
    }

    func ingredientName(for ingredientId: String) -> String {
        store.data.ingredients.first(where: { $0.id == ingredientId })?.name ?? String(localized: "Ingrediente")
    }

    /// Construye un `ShoppingItem` de respaldo cuando una compra ya está en el carrito pero salió de la lista.
    func fallbackShoppingItem(for purchase: ShoppingPurchaseDraft) -> ShoppingItem? {
        guard let ing = store.data.ingredients.first(where: { $0.id == purchase.ingredientId && $0.isActive }) else {
            return nil
        }
        let prices = store.data.priceComparison(ingredientId: ing.id, now: Date())
        let options = prices.map { sp in
            PurchaseOption(
                id: sp.presentationId,
                price: sp,
                packages: 1,
                totalCents: sp.priceCents,
                coveredQuantity: sp.packageQuantity,
                leftover: sp.packageQuantity
            )
        }
        return ShoppingItem(
            id: ing.id,
            ingredientName: ing.name,
            baseUnit: ing.baseUnit,
            gross: "0",
            onHand: Qty.text(store.data.stockOnHand(ingredientId: ing.id)),
            missing: "0",
            isTracked: store.data.isTracked(ingredientId: ing.id),
            wastePercent: ing.wastePercent,
            recipeNames: [],
            options: options,
            suggested: options.first,
            cheapestPerUnitId: prices.first?.presentationId
        )
    }

    // MARK: - Cálculos internos

    private func saveDraft() {
        guard !isCompleted else { return }
        let draft = ShoppingTripDraft(
            rangeChoice: rangeChoice,
            selectedOrderIds: selectedOrderIds,
            purchases: purchases,
            startedAt: startedAt
        )
        DraftStore.shared.save(draft, for: .new(.shopping))
    }

    private func recomputeCandidateOrders() {
        var calendar = Calendar(identifier: .gregorian)
        if let tz = TimeZone(identifier: store.data.settings.timezone) {
            calendar.timeZone = tz
        } else {
            calendar.timeZone = .current
        }

        let now = Date()
        let startOfToday = calendar.startOfDay(for: now)
        let days = rangeChoice.daysAhead
        let endDayStart = calendar.date(byAdding: .day, value: days + 1, to: startOfToday)
            ?? startOfToday.addingTimeInterval(Double(days + 1) * 86_400)
        let endOfRange = endDayStart.addingTimeInterval(-0.001)

        candidateOrders = store.data.shoppingCandidateOrders(from: startOfToday, to: endOfRange)
    }

    private func recomputeList() {
        let selectedSet = Set(selectedOrderIds)
        let chosenOrders = store.data.orders.filter { ord in
            selectedSet.contains(ord.id) &&
            ord.isActive &&
            (ord.status == .pendiente || ord.status == .enProceso) &&
            !store.data.hasConsumedStock(orderId: ord.id)
        }
        list = store.data.shoppingList(for: chosenOrders, now: Date())
    }

    private static func sanitizedOrderIds(_ orderIds: [String], in data: KitchenData) -> [String] {
        var validIds: [String] = []
        var seen = Set<String>()
        for id in orderIds where !seen.contains(id) {
            seen.insert(id)
            if let ord = data.orders.first(where: { $0.id == id && $0.isActive }),
               (ord.status == .pendiente || ord.status == .enProceso),
               !data.hasConsumedStock(orderId: id) {
                validIds.append(id)
            }
        }
        return validIds
    }

    private static func sanitizedPurchases(
        _ raw: [String: ShoppingPurchaseDraft],
        in data: KitchenData
    ) -> [String: ShoppingPurchaseDraft] {
        var cleaned: [String: ShoppingPurchaseDraft] = [:]
        for (ingId, draft) in raw {
            guard data.ingredients.contains(where: { $0.id == ingId && $0.isActive }) else {
                continue
            }
            if let presId = draft.presentationId {
                guard data.presentations.contains(where: { $0.id == presId && $0.isActive && $0.ingredientId == ingId }) else {
                    continue
                }
                cleaned[ingId] = draft
            } else if var newBrand = draft.newBrand {
                if let sid = newBrand.supplierId,
                   !data.suppliers.contains(where: { $0.id == sid && $0.isActive }) {
                    newBrand.supplierId = nil
                }
                var updatedDraft = draft
                updatedDraft.newBrand = newBrand
                cleaned[ingId] = updatedDraft
            }
        }
        return cleaned
    }
}
