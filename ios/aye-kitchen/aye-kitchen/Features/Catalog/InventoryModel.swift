import Foundation
import KitchenDomain
import Observation

/// Modelo para la lista general de inventario (`InventoryView`).
/// Calcula `inventoryList` una sola vez por cada `store.revision`.
@Observable final class InventoryModel {
    let store: LocalStore
    var query: String = ""

    @ObservationIgnored private var cachedRevision: Int?
    @ObservationIgnored private var cachedItems: [IngredientStock] = []

    init(store: LocalStore = .shared) {
        self.store = store
    }

    var allItems: [IngredientStock] {
        if cachedRevision != store.revision {
            cachedItems = store.data.inventoryList()
            cachedRevision = store.revision
        }
        return cachedItems
    }

    var hasAnyIngredient: Bool {
        !allItems.isEmpty
    }

    var filteredItems: [IngredientStock] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return allItems }
        return allItems.filter {
            $0.ingredientName.localizedCaseInsensitiveContains(trimmed)
        }
    }

    var belowMinItems: [IngredientStock] {
        filteredItems.filter { $0.isBelowMin }
    }

    var trackedItems: [IngredientStock] {
        filteredItems.filter { $0.isTracked && !$0.isBelowMin }
    }

    var untrackedItems: [IngredientStock] {
        filteredItems.filter { !$0.isTracked }
    }
}
