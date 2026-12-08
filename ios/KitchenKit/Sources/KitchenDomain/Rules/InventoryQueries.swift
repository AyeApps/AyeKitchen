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

// MARK: - K14: inventario por fuente e historial de uso

/// K14: cuánto se espera que haya de un ingrediente en una fuente (una marca o a granel).
public struct SourceStock: Sendable, Hashable, Identifiable {
    /// Nulo = a granel o sin marca.
    public var presentationId: String?
    /// Esperado en la unidad base (exacto: la suma de todas las fuentes es `stockOnHand`).
    public var expected: Decimal
    /// Verdadero si en el cálculo se repartió algo por primero-entra-primero-sale (datos sin fuente conocida).
    public var isApproximate: Bool

    public var id: String { presentationId ?? "bulk" }

    public init(presentationId: String? = nil, expected: Decimal, isApproximate: Bool = false) {
        self.presentationId = presentationId
        self.expected = expected
        self.isApproximate = isApproximate
    }
}

/// K14: un uso de un ingrediente en un pedido.
public struct UsageEntry: Sendable, Hashable, Identifiable {
    public var movementId: String
    public var orderId: String?
    public var date: Date
    /// Positiva, en la unidad base.
    public var quantity: Decimal

    public var id: String { movementId + "|" + String(describing: quantity) }

    public init(movementId: String, orderId: String?, date: Date, quantity: Decimal) {
        self.movementId = movementId
        self.orderId = orderId
        self.date = date
        self.quantity = quantity
    }
}

/// K14: uso de un ingrediente por una receta, de una marca.
public struct BrandUsage: Sendable, Hashable, Identifiable {
    /// Nulo = a granel o sin marca.
    public var presentationId: String?
    public var total: Decimal
    public var orderCount: Int
    public var lastUsedAt: Date
    /// Del más reciente al más viejo.
    public var uses: [UsageEntry]

    public var id: String { presentationId ?? "bulk" }

    public init(presentationId: String?, total: Decimal, orderCount: Int, lastUsedAt: Date, uses: [UsageEntry]) {
        self.presentationId = presentationId
        self.total = total
        self.orderCount = orderCount
        self.lastUsedAt = lastUsedAt
        self.uses = uses
    }
}

/// K14: uso de un ingrediente por una receta. `recipeId` nulo = "Sin detalle de receta" (datos anteriores a K13).
public struct RecipeUsage: Sendable, Hashable, Identifiable {
    public var recipeId: String?
    public var recipeName: String
    public var total: Decimal
    public var orderCount: Int
    public var lastUsedAt: Date
    public var brands: [BrandUsage]

    public var id: String { recipeId ?? "no-detail" }

    public init(recipeId: String?, recipeName: String, total: Decimal, orderCount: Int, lastUsedAt: Date, brands: [BrandUsage]) {
        self.recipeId = recipeId
        self.recipeName = recipeName
        self.total = total
        self.orderCount = orderCount
        self.lastUsedAt = lastUsedAt
        self.brands = brands
    }
}

extension KitchenData {

    /// Texto de la receta especial para descuentos anteriores a K13.
    public static let usageWithoutRecipeName = "Sin detalle de receta"

    /// K14: cuánto se espera que haya en cada fuente (marca o a granel). La suma es exactamente `stockOnHand`.
    /// Solo devuelve fuentes con saldo distinto de cero o con alguna compra; la fuente nula siempre.
    public func stockBySource(ingredientId: String) -> [SourceStock] {
        typealias Source = String?
        var balance: [Source: Decimal] = [:]
        var firstSeen: [Source: Int] = [:]
        var approximate: Set<Source> = []
        var purchased: Set<Source> = []
        var seq = 0

        func touch(_ s: Source) {
            if firstSeen[s] == nil { seq += 1; firstSeen[s] = seq }
        }
        func total() -> Decimal { balance.values.reduce(Decimal(0), +) }
        /// Fuentes con saldo positivo, de la más vieja a la más nueva; la nula cuenta como la más nueva.
        func fifoOrder(excluding ex: Source?) -> [Source] {
            balance.keys
                .filter { key in (balance[key] ?? 0) > 0 && (ex == nil || key != ex!) }
                .sorted { a, b in
                    if (a == nil) != (b == nil) { return b == nil }
                    let fa = firstSeen[a] ?? Int.max, fb = firstSeen[b] ?? Int.max
                    if fa != fb { return fa < fb }
                    return (a ?? "") < (b ?? "")
                }
        }
        /// Quita `amount` de las fuentes con saldo (primero entra, primero sale); devuelve lo que no se pudo cubrir.
        func fifo(_ amount: Decimal, excluding: Source?) -> Decimal {
            var remaining = amount
            for s in fifoOrder(excluding: excluding) where remaining > 0 {
                let available = balance[s] ?? 0
                let take = min(available, remaining)
                balance[s] = available - take
                remaining -= take
                approximate.insert(s)
            }
            return remaining
        }
        /// Ninguna fuente queda negativa mientras otra tenga con qué cubrirla; el faltante final queda en la nula.
        func normalize() {
            let negatives = balance.keys.filter { $0 != nil && (balance[$0] ?? 0) < 0 }
            for s in negatives {
                let shortfall = -(balance[s] ?? 0)
                balance[s] = 0
                let rem = fifo(shortfall, excluding: .some(s))
                if rem > 0 { balance[nil, default: 0] -= rem }
            }
            if let nilBalance = balance[nil], nilBalance < 0 {
                let rem = fifo(-nilBalance, excluding: .some(nil))
                balance[nil] = -rem
            }
        }
        func add(_ s: Source, _ amount: Decimal) {
            balance[s, default: 0] += amount
            touch(s)
        }
        func subtract(_ s: Source, _ amount: Decimal) {
            balance[s, default: 0] -= amount
        }
        /// Aplica un cambio sin fuente conocida: suma va a la nula, resta se reparte primero-entra-primero-sale.
        func applyUnknown(_ delta: Decimal) {
            if delta > 0 {
                add(nil, delta)
            } else if delta < 0 {
                let rem = fifo(-delta, excluding: nil)
                if rem > 0 { balance[nil, default: 0] -= rem }
            }
        }

        balance[nil] = 0
        let movements = stockMovements
            .filter { $0.isActive && $0.ingredientId == ingredientId }
            .sorted { a, b in
                if a.occurredAt != b.occurredAt { return a.occurredAt < b.occurredAt }
                if a.createdAt != b.createdAt { return a.createdAt < b.createdAt }
                return a.id < b.id
            }

        for mov in movements {
            let delta = Qty.decimal(mov.quantity) ?? 0
            let expectedTotal = total() + delta

            switch mov.kind {
            case .count:
                if let counts = mov.counts, !counts.isEmpty {
                    for c in counts {
                        balance[c.presentationId] = Qty.decimal(c.quantity) ?? 0
                        touch(c.presentationId)
                    }
                    applyUnknown(expectedTotal - total())
                } else if delta != 0 {
                    var explained: Decimal = 0
                    let sign: Decimal = delta > 0 ? 1 : -1
                    for src in mov.sources ?? [] {
                        let q = Qty.decimal(src.quantity) ?? 0
                        guard q > 0 else { continue }
                        let part = min(q, delta < 0 ? -delta - explained : delta - explained)
                        guard part > 0 else { continue }
                        explained += part
                        if sign > 0 { add(src.presentationId, part) } else { subtract(src.presentationId, part) }
                    }
                    applyUnknown(delta - sign * explained)
                }
            case .purchase:
                if delta > 0 {
                    add(mov.presentationId, delta)
                    purchased.insert(mov.presentationId)
                } else if delta < 0 {
                    subtract(mov.presentationId, -delta)
                }
            case .orderUse:
                if delta < 0 {
                    if mov.uses != nil || mov.presentationId != nil {
                        subtract(mov.presentationId, -delta)
                    } else {
                        applyUnknown(delta)
                    }
                } else if delta > 0 {
                    add(mov.presentationId, delta)
                }
            default:
                if delta > 0 {
                    add(mov.presentationId, delta)
                } else if delta < 0 {
                    subtract(mov.presentationId, -delta)
                }
            }
            normalize()
        }

        var rows: [(order: Int, row: SourceStock)] = []
        for (s, value) in balance where s == nil || value != 0 || purchased.contains(s) {
            rows.append((s == nil ? Int.max : (firstSeen[s] ?? Int.max - 1),
                         SourceStock(presentationId: s, expected: value, isApproximate: approximate.contains(s))))
        }
        rows.sort { a, b in
            if a.order != b.order { return a.order < b.order }
            return (a.row.presentationId ?? "") < (b.row.presentationId ?? "")
        }
        return rows.map(\.row)
    }

    /// K14: historial de uso en pedidos de un ingrediente, por receta y dentro de cada receta por marca.
    /// Las recetas van de mayor a menor total usado. Los descuentos anteriores a K13 (sin `uses`) van en
    /// "Sin detalle de receta". No incluye mermas, ajustes ni usos fuera de la app.
    public func usageHistory(ingredientId: String) -> [RecipeUsage] {
        struct Key: Hashable { var recipeId: String?; var presentationId: String? }
        var entries: [Key: [UsageEntry]] = [:]
        var names: [String?: String] = [:]

        for mov in stockMovements where mov.isActive && mov.ingredientId == ingredientId && mov.kind == .orderUse {
            if let uses = mov.uses {
                for use in uses {
                    guard let q = Qty.decimal(use.quantity), q > 0 else { continue }
                    names[use.recipeId] = names[use.recipeId] ?? use.recipeName
                    entries[Key(recipeId: use.recipeId, presentationId: mov.presentationId), default: []]
                        .append(UsageEntry(movementId: mov.id, orderId: mov.orderId, date: mov.occurredAt, quantity: q))
                }
            } else {
                guard let delta = Qty.decimal(mov.quantity), delta < 0 else { continue }
                names[nil] = Self.usageWithoutRecipeName
                entries[Key(recipeId: nil, presentationId: mov.presentationId), default: []]
                    .append(UsageEntry(movementId: mov.id, orderId: mov.orderId, date: mov.occurredAt, quantity: -delta))
            }
        }

        func orderCount(_ list: [UsageEntry]) -> Int {
            Set(list.map { $0.orderId ?? "mov:" + $0.movementId }).count
        }

        var byRecipe: [String?: [BrandUsage]] = [:]
        for (key, list) in entries {
            let sorted = list.sorted { a, b in
                if a.date != b.date { return a.date > b.date }
                return a.movementId > b.movementId
            }
            byRecipe[key.recipeId, default: []].append(BrandUsage(
                presentationId: key.presentationId,
                total: sorted.reduce(Decimal(0)) { $0 + $1.quantity },
                orderCount: orderCount(sorted),
                lastUsedAt: sorted[0].date,
                uses: sorted
            ))
        }

        var result: [RecipeUsage] = byRecipe.map { recipeId, brands in
            let sortedBrands = brands.sorted { a, b in
                if a.total != b.total { return a.total > b.total }
                return (a.presentationId ?? "") < (b.presentationId ?? "")
            }
            let all = sortedBrands.flatMap(\.uses)
            return RecipeUsage(
                recipeId: recipeId,
                recipeName: names[recipeId] ?? Self.usageWithoutRecipeName,
                total: sortedBrands.reduce(Decimal(0)) { $0 + $1.total },
                orderCount: orderCount(all),
                lastUsedAt: all.map(\.date).max() ?? Date.distantPast,
                brands: sortedBrands
            )
        }
        result.sort { a, b in
            if a.total != b.total { return a.total > b.total }
            let cmp = compareNamesInsensitive(a.recipeName, b.recipeName)
            if cmp != .orderedSame { return cmp == .orderedAscending }
            return (a.recipeId ?? "") < (b.recipeId ?? "")
        }
        return result
    }
}
