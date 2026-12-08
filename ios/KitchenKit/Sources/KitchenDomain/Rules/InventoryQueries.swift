import Foundation

// MARK: - Tipos de consulta de inventario (K10)

public struct IngredientStock: Sendable, Hashable, Identifiable {
    public var id: String
    public var ingredientName: String
    public var baseUnit: BaseUnit
    public var onHand: String
    public var minStock: String?
    public var isBelowMin: Bool
    public var isTracked: Bool
    public var wastePercent: Int?
    public var lastCountAt: Date?
    public var lastMovementAt: Date?

    public init(
        id: String,
        ingredientName: String,
        baseUnit: BaseUnit,
        onHand: String,
        minStock: String? = nil,
        isBelowMin: Bool,
        isTracked: Bool,
        wastePercent: Int? = nil,
        lastCountAt: Date? = nil,
        lastMovementAt: Date? = nil
    ) {
        self.id = id
        self.ingredientName = ingredientName
        self.baseUnit = baseUnit
        self.onHand = onHand
        self.minStock = minStock
        self.isBelowMin = isBelowMin
        self.isTracked = isTracked
        self.wastePercent = wastePercent
        self.lastCountAt = lastCountAt
        self.lastMovementAt = lastMovementAt
    }
}

/// K13: una línea del plan de descuento de un pedido (ingrediente, receta y marca).
public struct StockPlanLine: Sendable, Hashable {
    public var ingredientId: String
    public var ingredientName: String
    public var baseUnit: BaseUnit
    public var recipeId: String
    public var recipeName: String
    /// Nulo = a granel o sin marca.
    public var presentationId: String?
    /// Bruto (con merma) en la unidad base.
    public var quantity: String

    public init(ingredientId: String, ingredientName: String, baseUnit: BaseUnit, recipeId: String,
                recipeName: String, presentationId: String? = nil, quantity: String) {
        self.ingredientId = ingredientId
        self.ingredientName = ingredientName
        self.baseUnit = baseUnit
        self.recipeId = recipeId
        self.recipeName = recipeName
        self.presentationId = presentationId
        self.quantity = quantity
    }
}

/// K13: la fuente elegida para una línea del plan (ingrediente y receta); nulo = a granel o sin marca.
public struct StockAllocation: Sendable, Hashable {
    public var ingredientId: String
    public var recipeId: String
    public var presentationId: String?

    public init(ingredientId: String, recipeId: String, presentationId: String? = nil) {
        self.ingredientId = ingredientId
        self.recipeId = recipeId
        self.presentationId = presentationId
    }
}

public struct IngredientNeed: Sendable, Hashable, Identifiable {
    public var id: String
    public var ingredientName: String
    public var baseUnit: BaseUnit
    public var usable: String
    public var gross: String
    public var wastePercent: Int?
    public var recipeNames: [String]

    public init(
        id: String,
        ingredientName: String,
        baseUnit: BaseUnit,
        usable: String,
        gross: String,
        wastePercent: Int? = nil,
        recipeNames: [String] = []
    ) {
        self.id = id
        self.ingredientName = ingredientName
        self.baseUnit = baseUnit
        self.usable = usable
        self.gross = gross
        self.wastePercent = wastePercent
        self.recipeNames = recipeNames
    }
}

public struct UnresolvedNeed: Sendable, Hashable, Identifiable {
    public var id: String
    public var recipeName: String
    public var itemName: String
    public var reason: String

    public init(id: String, recipeName: String, itemName: String, reason: String) {
        self.id = id
        self.recipeName = recipeName
        self.itemName = itemName
        self.reason = reason
    }
}

public struct IngredientNeeds: Sendable, Hashable {
    public var items: [IngredientNeed]
    public var unresolved: [UnresolvedNeed]

    public init(items: [IngredientNeed] = [], unresolved: [UnresolvedNeed] = []) {
        self.items = items
        self.unresolved = unresolved
    }
}

public struct StorePrice: Sendable, Hashable, Identifiable {
    public var id: String
    public var presentationId: String
    public var brand: String
    public var supplierId: String?
    public var supplierName: String?
    public var packageQuantity: String
    public var priceCents: Int
    public var pricePerBaseUnit: String
    public var recordedAt: Date
    public var isStale: Bool
    public var ageDays: Int?

    public init(
        id: String,
        presentationId: String,
        brand: String,
        supplierId: String? = nil,
        supplierName: String? = nil,
        packageQuantity: String,
        priceCents: Int,
        pricePerBaseUnit: String,
        recordedAt: Date,
        isStale: Bool,
        ageDays: Int? = nil
    ) {
        self.id = id
        self.presentationId = presentationId
        self.brand = brand
        self.supplierId = supplierId
        self.supplierName = supplierName
        self.packageQuantity = packageQuantity
        self.priceCents = priceCents
        self.pricePerBaseUnit = pricePerBaseUnit
        self.recordedAt = recordedAt
        self.isStale = isStale
        self.ageDays = ageDays
    }
}

// MARK: - Helpers internos

func roundDecimal(_ value: Decimal, scale: Int = 4) -> Decimal {
    var result = Decimal()
    var input = value
    NSDecimalRound(&result, &input, scale, .plain)
    return result
}

func compareNamesInsensitive(_ lhs: String, _ rhs: String) -> ComparisonResult {
    lhs.compare(rhs, options: [.caseInsensitive, .diacriticInsensitive])
}

// MARK: - Consultas de inventario

extension KitchenData {

    /// Suma de `quantity` de los movimientos activos de un ingrediente (0 si no hay).
    public func stockOnHand(ingredientId: String) -> Decimal {
        stockMovements.reduce(Decimal(0)) { sum, mov in
            guard mov.isActive && mov.ingredientId == ingredientId else { return sum }
            return sum + (Qty.decimal(mov.quantity) ?? 0)
        }
    }

    /// Verdadero si el ingrediente tiene mínimo configurado o al menos un movimiento activo que no sea `orderUse`.
    public func isTracked(ingredientId: String) -> Bool {
        guard let ing = ingredients.active(ingredientId) else { return false }
        if ing.minStock != nil { return true }
        return stockMovements.contains { mov in
            mov.isActive && mov.ingredientId == ingredientId && mov.kind != .orderUse
        }
    }

    /// Lista de inventario para todos los ingredientes activos.
    public func inventoryList(now: Date = Date()) -> [IngredientStock] {
        var movsByIng: [String: [StockMovement]] = [:]
        for mov in stockMovements where mov.isActive {
            movsByIng[mov.ingredientId, default: []].append(mov)
        }

        let items: [IngredientStock] = ingredients.filter { $0.isActive }.map { ing in
            let movs = movsByIng[ing.id] ?? []
            let onHandDec = movs.reduce(Decimal(0)) { $0 + (Qty.decimal($1.quantity) ?? 0) }
            let tracked = (ing.minStock != nil) || movs.contains { $0.kind != .orderUse }
            let minDec = ing.minStock.flatMap { Qty.decimal($0) }
            let isBelowMin = minDec.map { onHandDec < $0 } ?? false
            let lastCountAt = movs.filter { $0.kind == .count }.map(\.occurredAt).max()
            let lastMovementAt = movs.map(\.occurredAt).max()

            return IngredientStock(
                id: ing.id,
                ingredientName: ing.name,
                baseUnit: ing.baseUnit,
                onHand: Qty.text(roundDecimal(onHandDec)),
                minStock: ing.minStock,
                isBelowMin: isBelowMin,
                isTracked: tracked,
                wastePercent: ing.wastePercent,
                lastCountAt: lastCountAt,
                lastMovementAt: lastMovementAt
            )
        }

        return items.sorted { a, b in
            if a.isBelowMin != b.isBelowMin { return a.isBelowMin }
            if a.isTracked != b.isTracked { return a.isTracked }
            let cmp = compareNamesInsensitive(a.ingredientName, b.ingredientName)
            if cmp != .orderedSame { return cmp == .orderedAscending }
            return a.id < b.id
        }
    }

    /// Ingredientes activos cuyo inventario está por debajo del mínimo.
    public func lowStockIngredients(now: Date = Date()) -> [IngredientStock] {
        inventoryList(now: now).filter { $0.isBelowMin }
    }

    /// Movimientos activos de un ingrediente, del más reciente al más viejo.
    public func stockHistory(ingredientId: String) -> [StockMovement] {
        stockMovements
            .filter { $0.isActive && $0.ingredientId == ingredientId }
            .sorted { a, b in
                if a.occurredAt != b.occurredAt { return a.occurredAt > b.occurredAt }
                if a.createdAt != b.createdAt { return a.createdAt > b.createdAt }
                return a.id > b.id
            }
    }

    /// Verdadero si existe al menos un movimiento `.orderUse` activo para ese pedido.
    public func hasConsumedStock(orderId: String) -> Bool {
        stockMovements.contains { $0.isActive && $0.kind == .orderUse && $0.orderId == orderId }
    }

    /// Necesidades de ingredientes para un conjunto de pedidos (tandas completas + subrecetas + merma).
    public func ingredientNeeds(for orders: [Order]) -> IngredientNeeds {
        let batches = batchNeeds(for: orders)
        let index = costingIndex()

        var usableByIng: [String: Decimal] = [:]
        var recipeNamesByIng: [String: [String]] = [:]
        var unresolved: [UnresolvedNeed] = []
        var seenUnresolvedIds: Set<String> = []

        func addUnresolved(recipeId: String, itemId: String, recipeName: String, itemName: String, reason: String) {
            let uid = "\(recipeId):\(itemId)"
            guard !seenUnresolvedIds.contains(uid) else { return }
            seenUnresolvedIds.insert(uid)
            unresolved.append(UnresolvedNeed(id: uid, recipeName: recipeName, itemName: itemName, reason: reason))
        }

        func expand(recipe: Recipe, multiplier: Decimal, topRecipeName: String, depth: Int) {
            for item in recipe.items {
                let itemQty = Qty.decimal(item.quantity) ?? 0
                switch item.kind {
                case .ingredient:
                    guard let ing = index.ingredientsById[item.refId] else {
                        let name = ingredients.first(where: { $0.id == item.refId })?.name ?? item.refId
                        addUnresolved(recipeId: recipe.id, itemId: item.refId, recipeName: recipe.name, itemName: name, reason: "Ingrediente no encontrado")
                        continue
                    }
                    do {
                        let qtyInBase = try index.convertToBase(quantity: itemQty, unitId: item.unitId, ingredient: ing)
                        usableByIng[ing.id, default: 0] += qtyInBase * multiplier
                        if !(recipeNamesByIng[ing.id]?.contains(topRecipeName) ?? false) {
                            recipeNamesByIng[ing.id, default: []].append(topRecipeName)
                        }
                    } catch let err as DomainError {
                        addUnresolved(recipeId: recipe.id, itemId: item.refId, recipeName: recipe.name, itemName: ing.name, reason: err.detail)
                    } catch {
                        addUnresolved(recipeId: recipe.id, itemId: item.refId, recipeName: recipe.name, itemName: ing.name, reason: error.localizedDescription)
                    }

                case .recipe:
                    guard depth < 10 else {
                        let subName = recipes.first(where: { $0.id == item.refId })?.name ?? item.refId
                        addUnresolved(recipeId: recipe.id, itemId: item.refId, recipeName: recipe.name, itemName: subName, reason: "Demasiados niveles de subrecetas")
                        continue
                    }
                    guard let subrecipe = index.recipesById[item.refId] else {
                        let subName = recipes.first(where: { $0.id == item.refId })?.name ?? item.refId
                        addUnresolved(recipeId: recipe.id, itemId: item.refId, recipeName: recipe.name, itemName: subName, reason: "Subreceta no encontrada")
                        continue
                    }
                    do {
                        let qtyInYield = try index.convertBetweenBaseUnits(
                            quantity: itemQty,
                            unitId: item.unitId,
                            targetBaseUnit: subrecipe.yieldUnit
                        )
                        let yieldQty = Qty.decimal(subrecipe.yieldQuantity) ?? 0
                        guard yieldQty > 0 else {
                            addUnresolved(recipeId: recipe.id, itemId: subrecipe.id, recipeName: recipe.name, itemName: subrecipe.name, reason: "Rendimiento inválido en subreceta")
                            continue
                        }
                        let proportion = (qtyInYield / yieldQty) * multiplier
                        expand(recipe: subrecipe, multiplier: proportion, topRecipeName: topRecipeName, depth: depth + 1)
                    } catch let err as DomainError {
                        addUnresolved(recipeId: recipe.id, itemId: subrecipe.id, recipeName: recipe.name, itemName: subrecipe.name, reason: err.detail)
                    } catch {
                        addUnresolved(recipeId: recipe.id, itemId: subrecipe.id, recipeName: recipe.name, itemName: subrecipe.name, reason: error.localizedDescription)
                    }
                }
            }
        }

        for batch in batches {
            guard batch.wholeBatches > 0, let recipe = index.recipesById[batch.recipeId] else { continue }
            expand(recipe: recipe, multiplier: Decimal(batch.wholeBatches), topRecipeName: recipe.name, depth: 1)
        }

        var items: [IngredientNeed] = []
        for (ingId, usableDec) in usableByIng where usableDec > 0 {
            guard let ing = index.ingredientsById[ingId] else { continue }
            let grossDec: Decimal
            if let w = ing.wastePercent, w >= 1 && w <= 90 {
                grossDec = (usableDec * Decimal(100)) / Decimal(100 - w)
            } else {
                grossDec = usableDec
            }
            items.append(
                IngredientNeed(
                    id: ing.id,
                    ingredientName: ing.name,
                    baseUnit: ing.baseUnit,
                    usable: Qty.text(roundDecimal(usableDec)),
                    gross: Qty.text(roundDecimal(grossDec)),
                    wastePercent: ing.wastePercent,
                    recipeNames: recipeNamesByIng[ing.id] ?? []
                )
            )
        }

        items.sort { a, b in
            let cmp = compareNamesInsensitive(a.ingredientName, b.ingredientName)
            if cmp != .orderedSame { return cmp == .orderedAscending }
            return a.id < b.id
        }

        return IngredientNeeds(items: items, unresolved: unresolved)
    }

    /// Lo que `consumeOrderStock` descontaría para un pedido (solo ingredientes con inventario).
    public func orderStockPreview(orderId: String) -> [IngredientNeed] {
        guard let order = orders.active(orderId) else { return [] }
        return ingredientNeeds(for: [order]).items.filter { isTracked(ingredientId: $0.id) }
    }

    /// K13: lo que `consumeOrderStock` descuenta, por receta de primer nivel y por marca.
    /// Solo ingredientes con inventario. La suma de `quantity` por ingrediente es igual al `gross` de `orderStockPreview`.
    public func orderStockPlan(orderId: String) -> [StockPlanLine] {
        guard let order = orders.active(orderId) else { return [] }
        let preview = orderStockPreview(orderId: orderId)
        guard !preview.isEmpty else { return [] }
        let index = costingIndex()

        // Recetas de primer nivel en orden de aparición.
        var recipeIds: [String] = []
        for item in order.items where !recipeIds.contains(item.recipeId) { recipeIds.append(item.recipeId) }

        var lines: [StockPlanLine] = []
        for recipeId in recipeIds {
            var partial = order
            partial.items = order.items.filter { $0.recipeId == recipeId }
            let needs = ingredientNeeds(for: [partial]).items.filter { isTracked(ingredientId: $0.id) }
            for need in needs {
                guard let gross = Qty.decimal(need.gross), gross > 0 else { continue }
                let recipeName = index.recipesById[recipeId]?.name
                    ?? partial.items.first?.recipeName ?? recipeId
                lines.append(StockPlanLine(
                    ingredientId: need.id,
                    ingredientName: need.ingredientName,
                    baseUnit: need.baseUnit,
                    recipeId: recipeId,
                    recipeName: recipeName,
                    presentationId: stockPlanPresentation(recipeId: recipeId, ingredientId: need.id, index: index),
                    quantity: need.gross
                ))
            }
        }

        // El redondeo por receta puede diferir en milésimas del total: el residuo va a la última línea del ingrediente.
        for need in preview {
            guard let total = Qty.decimal(need.gross) else { continue }
            let idxs = lines.indices.filter { lines[$0].ingredientId == need.id }
            guard let last = idxs.last else { continue }
            let sum = idxs.reduce(Decimal(0)) { $0 + (Qty.decimal(lines[$1].quantity) ?? 0) }
            let residual = total - sum
            if residual != 0 {
                lines[last].quantity = Qty.text((Qty.decimal(lines[last].quantity) ?? 0) + residual)
            }
        }

        lines.sort { a, b in
            let cmp = compareNamesInsensitive(a.ingredientName, b.ingredientName)
            if cmp != .orderedSame { return cmp == .orderedAscending }
            if a.ingredientId != b.ingredientId { return a.ingredientId < b.ingredientId }
            return a.recipeId < b.recipeId
        }
        return lines
    }

    /// Marca que una receta usa para un ingrediente: la fijada en el renglón si es válida, si no la vigente, si no nulo.
    /// Si hay varios renglones del ingrediente (o en subrecetas) se usa el primero encontrado.
    private func stockPlanPresentation(recipeId: String, ingredientId: String, index: CostingIndex) -> String? {
        func firstItem(in recipe: Recipe, depth: Int) -> RecipeItem? {
            for item in recipe.items {
                if item.kind == .ingredient && item.refId == ingredientId { return item }
            }
            guard depth < 10 else { return nil }
            for item in recipe.items where item.kind == .recipe {
                if let sub = index.recipesById[item.refId], let found = firstItem(in: sub, depth: depth + 1) {
                    return found
                }
            }
            return nil
        }
        if let recipe = index.recipesById[recipeId],
           let item = firstItem(in: recipe, depth: 1),
           let pinnedId = item.pinnedPresentationId,
           let pinned = index.presentationsById[pinnedId],
           pinned.ingredientId == ingredientId {
            return pinned.id
        }
        return index.currentPresentation(for: ingredientId)?.presentation.id
    }

    /// Faltantes para surtir un pedido. Vacío si el pedido no existe o ya descontó su inventario.
    public func orderShortages(orderId: String) -> [ShoppingItem] {
        guard let order = orders.active(orderId), !hasConsumedStock(orderId: orderId) else { return [] }
        let list = shoppingList(for: [order])
        return list.groups
            .flatMap(\.items)
            .sorted { a, b in
                let cmp = compareNamesInsensitive(a.ingredientName, b.ingredientName)
                if cmp != .orderedSame { return cmp == .orderedAscending }
                return a.id < b.id
            }
    }

    /// Comparación de precios por marca activa de un ingrediente, ordenada por menor precio por unidad base.
    public func priceComparison(ingredientId: String, now: Date = Date()) -> [StorePrice] {
        priceComparison(ingredientId: ingredientId, now: now, index: costingIndex())
    }

    /// Igual que `priceComparison(ingredientId:now:)` con un índice ya armado (la lista de compras arma uno solo).
    func priceComparison(ingredientId: String, now: Date, index: CostingIndex) -> [StorePrice] {
        guard let presList = index.presentationsByIngredient[ingredientId] else { return [] }

        var entries: [(pricePerBase: Decimal, item: StorePrice)] = []
        for pres in presList {
            guard let pr = index.latestPriceByPresentation[pres.id],
                  let pkgQty = Qty.decimal(pres.packageQuantity),
                  pkgQty > 0 else {
                continue
            }
            let perBase = roundDecimal(Decimal(pr.priceCents) / pkgQty)
            let supplierName = pres.supplierId.flatMap { index.suppliersById[$0]?.name }
            let staleness = index.computePriceStaleness(priceAt: pr.recordedAt, now: now)
            let item = StorePrice(
                id: pres.id,
                presentationId: pres.id,
                brand: pres.brand,
                supplierId: pres.supplierId,
                supplierName: supplierName,
                packageQuantity: pres.packageQuantity,
                priceCents: pr.priceCents,
                pricePerBaseUnit: Qty.text(perBase),
                recordedAt: pr.recordedAt,
                isStale: staleness.isStale,
                ageDays: staleness.ageDays
            )
            entries.append((perBase, item))
        }

        entries.sort { a, b in
            if a.pricePerBase != b.pricePerBase { return a.pricePerBase < b.pricePerBase }
            if a.item.recordedAt != b.item.recordedAt { return a.item.recordedAt > b.item.recordedAt }
            return a.item.presentationId < b.item.presentationId
        }
        return entries.map(\.item)
    }
}
