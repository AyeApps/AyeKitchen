import Foundation

// MARK: - Tipos de compras y comparación de costos (K10)

public struct PurchaseOption: Sendable, Hashable, Identifiable {
    public var id: String
    public var price: StorePrice
    public var packages: Int
    public var totalCents: Int
    public var coveredQuantity: String
    public var leftover: String

    public init(
        id: String,
        price: StorePrice,
        packages: Int,
        totalCents: Int,
        coveredQuantity: String,
        leftover: String
    ) {
        self.id = id
        self.price = price
        self.packages = packages
        self.totalCents = totalCents
        self.coveredQuantity = coveredQuantity
        self.leftover = leftover
    }
}

public struct ShoppingItem: Sendable, Hashable, Identifiable {
    public var id: String
    public var ingredientName: String
    public var baseUnit: BaseUnit
    public var gross: String
    public var onHand: String
    public var missing: String
    public var isTracked: Bool
    public var wastePercent: Int?
    public var recipeNames: [String]
    public var options: [PurchaseOption]
    public var suggested: PurchaseOption?
    public var cheapestPerUnitId: String?

    public init(
        id: String,
        ingredientName: String,
        baseUnit: BaseUnit,
        gross: String,
        onHand: String,
        missing: String,
        isTracked: Bool,
        wastePercent: Int? = nil,
        recipeNames: [String] = [],
        options: [PurchaseOption] = [],
        suggested: PurchaseOption? = nil,
        cheapestPerUnitId: String? = nil
    ) {
        self.id = id
        self.ingredientName = ingredientName
        self.baseUnit = baseUnit
        self.gross = gross
        self.onHand = onHand
        self.missing = missing
        self.isTracked = isTracked
        self.wastePercent = wastePercent
        self.recipeNames = recipeNames
        self.options = options
        self.suggested = suggested
        self.cheapestPerUnitId = cheapestPerUnitId
    }
}

public struct ShoppingStoreGroup: Sendable, Hashable, Identifiable {
    public var id: String
    public var supplierId: String?
    public var title: String
    public var items: [ShoppingItem]
    public var estimatedTotalCents: Int

    public init(
        id: String,
        supplierId: String? = nil,
        title: String,
        items: [ShoppingItem],
        estimatedTotalCents: Int
    ) {
        self.id = id
        self.supplierId = supplierId
        self.title = title
        self.items = items
        self.estimatedTotalCents = estimatedTotalCents
    }
}

public struct ShoppingList: Sendable, Hashable {
    public var orderIds: [String]
    public var groups: [ShoppingStoreGroup]
    public var covered: [IngredientNeed]
    public var unresolved: [UnresolvedNeed]
    public var estimatedTotalCents: Int

    public init(
        orderIds: [String] = [],
        groups: [ShoppingStoreGroup] = [],
        covered: [IngredientNeed] = [],
        unresolved: [UnresolvedNeed] = [],
        estimatedTotalCents: Int = 0
    ) {
        self.orderIds = orderIds
        self.groups = groups
        self.covered = covered
        self.unresolved = unresolved
        self.estimatedTotalCents = estimatedTotalCents
    }
}

public struct NewBrandDraft: Codable, Sendable, Hashable {
    public var brand: String
    public var supplierId: String?
    public var packageQuantity: String
    public var packageUnitId: String?
    public var packCount: Int?
    public var packItemQuantity: String?
    public var packItemUnitId: String?

    public init(
        brand: String,
        supplierId: String? = nil,
        packageQuantity: String,
        packageUnitId: String? = nil,
        packCount: Int? = nil,
        packItemQuantity: String? = nil,
        packItemUnitId: String? = nil
    ) {
        self.brand = brand
        self.supplierId = supplierId
        self.packageQuantity = packageQuantity
        self.packageUnitId = packageUnitId
        self.packCount = packCount
        self.packItemQuantity = packItemQuantity
        self.packItemUnitId = packItemUnitId
    }
}

public struct ShoppingPurchaseDraft: Codable, Sendable, Hashable {
    public var ingredientId: String
    public var presentationId: String?
    public var newBrand: NewBrandDraft?
    public var packages: Int
    public var packagePriceCents: Int

    public init(
        ingredientId: String,
        presentationId: String? = nil,
        newBrand: NewBrandDraft? = nil,
        packages: Int,
        packagePriceCents: Int
    ) {
        self.ingredientId = ingredientId
        self.presentationId = presentationId
        self.newBrand = newBrand
        self.packages = packages
        self.packagePriceCents = packagePriceCents
    }
}

public struct ShoppingTripResult: Sendable, Hashable {
    public var movements: [StockMovement]
    public var priceRecords: [PriceRecord]
    public var expenses: [Expense]
    public var createdPresentations: [Presentation]

    public init(
        movements: [StockMovement] = [],
        priceRecords: [PriceRecord] = [],
        expenses: [Expense] = [],
        createdPresentations: [Presentation] = []
    ) {
        self.movements = movements
        self.priceRecords = priceRecords
        self.expenses = expenses
        self.createdPresentations = createdPresentations
    }
}

public struct RecipeCostChange: Sendable, Hashable, Identifiable {
    public var id: String
    public var recipeName: String
    public var oldBatchCostCents: Int
    public var newBatchCostCents: Int

    public init(
        id: String,
        recipeName: String,
        oldBatchCostCents: Int,
        newBatchCostCents: Int
    ) {
        self.id = id
        self.recipeName = recipeName
        self.oldBatchCostCents = oldBatchCostCents
        self.newBatchCostCents = newBatchCostCents
    }
}

// MARK: - Reglas y consultas de compras

extension KitchenData {

    /// Pedidos activos pendientes o en proceso, dentro del rango de entrega (inclusivo) y sin haber descontado inventario.
    public func shoppingCandidateOrders(from: Date, to: Date) -> [Order] {
        orders
            .filter { ord in
                ord.isActive &&
                (ord.status == .pendiente || ord.status == .enProceso) &&
                ord.deliveryAt >= from &&
                ord.deliveryAt <= to &&
                !hasConsumedStock(orderId: ord.id)
            }
            .sorted { a, b in
                if a.deliveryAt != b.deliveryAt { return a.deliveryAt < b.deliveryAt }
                return a.id < b.id
            }
    }

    /// Arma la lista de compras agrupada por tienda sugerida para los pedidos dados.
    public func shoppingList(for orders: [Order], now: Date = Date()) -> ShoppingList {
        let validOrders = orders.filter { $0.isActive && !hasConsumedStock(orderId: $0.id) }
        let orderIds = validOrders.map(\.id)
        let needs = ingredientNeeds(for: validOrders)

        // Una sola pasada por índice y movimientos (no una por ingrediente).
        let index = costingIndex()
        var onHandByIng: [String: Decimal] = [:]
        var trackedIds: Set<String> = []
        for mov in stockMovements where mov.isActive {
            onHandByIng[mov.ingredientId, default: 0] += Qty.decimal(mov.quantity) ?? 0
            if mov.kind != .orderUse { trackedIds.insert(mov.ingredientId) }
        }
        for ing in ingredients where ing.isActive && ing.minStock != nil {
            trackedIds.insert(ing.id)
        }

        var covered: [IngredientNeed] = []
        var missingItems: [ShoppingItem] = []

        for need in needs.items {
            let grossDec = Qty.decimal(need.gross) ?? 0
            let tracked = trackedIds.contains(need.id)
            let onHandDec = tracked ? max(onHandByIng[need.id] ?? 0, Decimal(0)) : Decimal(0)
            let missingDec = grossDec - onHandDec

            if missingDec <= 0 {
                covered.append(need)
                continue
            }

            let prices = priceComparison(ingredientId: need.id, now: now, index: index)
            let cheapestPerUnitId = prices.first?.presentationId

            var options: [PurchaseOption] = []
            for sp in prices {
                guard let pkgQty = Qty.decimal(sp.packageQuantity), pkgQty > 0 else { continue }
                var ceilVal = Decimal()
                var ratio = missingDec / pkgQty
                NSDecimalRound(&ceilVal, &ratio, 0, .up)
                let pkgs = max(1, NSDecimalNumber(decimal: ceilVal).intValue)
                let totalCents = pkgs * sp.priceCents
                let coveredQtyDec = Decimal(pkgs) * pkgQty
                let leftoverDec = max(Decimal(0), coveredQtyDec - missingDec)

                options.append(
                    PurchaseOption(
                        id: sp.presentationId,
                        price: sp,
                        packages: pkgs,
                        totalCents: totalCents,
                        coveredQuantity: Qty.text(roundDecimal(coveredQtyDec)),
                        leftover: Qty.text(roundDecimal(leftoverDec))
                    )
                )
            }

            options.sort { a, b in
                if a.totalCents != b.totalCents { return a.totalCents < b.totalCents }
                let pa = Qty.decimal(a.price.pricePerBaseUnit) ?? 0
                let pb = Qty.decimal(b.price.pricePerBaseUnit) ?? 0
                if pa != pb { return pa < pb }
                return a.id < b.id
            }

            let suggested = options.first
            missingItems.append(
                ShoppingItem(
                    id: need.id,
                    ingredientName: need.ingredientName,
                    baseUnit: need.baseUnit,
                    gross: need.gross,
                    onHand: Qty.text(roundDecimal(onHandDec)),
                    missing: Qty.text(roundDecimal(missingDec)),
                    isTracked: tracked,
                    wastePercent: need.wastePercent,
                    recipeNames: need.recipeNames,
                    options: options,
                    suggested: suggested,
                    cheapestPerUnitId: cheapestPerUnitId
                )
            )
        }

        // Agrupar por tienda de `suggested`
        struct GroupBucket {
            var id: String
            var supplierId: String?
            var title: String
            var items: [ShoppingItem]
        }

        var bucketsById: [String: GroupBucket] = [:]
        for item in missingItems {
            let groupId: String
            let supplierId: String?
            let title: String

            if let suggested = item.suggested {
                if let sid = suggested.price.supplierId {
                    groupId = sid
                    supplierId = sid
                    title = suggested.price.supplierName ?? sid
                } else {
                    groupId = "none"
                    supplierId = nil
                    title = String(localized: "Sin tienda", bundle: .module)
                }
            } else {
                groupId = "no-price"
                supplierId = nil
                title = String(localized: "Sin precio registrado", bundle: .module)
            }

            if bucketsById[groupId] == nil {
                bucketsById[groupId] = GroupBucket(id: groupId, supplierId: supplierId, title: title, items: [])
            }
            bucketsById[groupId]?.items.append(item)
        }

        let groups: [ShoppingStoreGroup] = bucketsById.values.map { bucket in
            let sortedItems = bucket.items.sorted { a, b in
                let cmp = compareNamesInsensitive(a.ingredientName, b.ingredientName)
                if cmp != .orderedSame { return cmp == .orderedAscending }
                return a.id < b.id
            }
            let total = sortedItems.reduce(0) { $0 + ($1.suggested?.totalCents ?? 0) }
            return ShoppingStoreGroup(
                id: bucket.id,
                supplierId: bucket.supplierId,
                title: bucket.title,
                items: sortedItems,
                estimatedTotalCents: total
            )
        }.sorted { a, b in
            func rank(_ g: ShoppingStoreGroup) -> Int {
                if g.id == "no-price" { return 2 }
                if g.id == "none" { return 1 }
                return 0
            }
            let ra = rank(a)
            let rb = rank(b)
            if ra != rb { return ra < rb }
            let cmp = compareNamesInsensitive(a.title, b.title)
            if cmp != .orderedSame { return cmp == .orderedAscending }
            return a.id < b.id
        }

        let totalEstimated = groups.reduce(0) { $0 + $1.estimatedTotalCents }
        return ShoppingList(
            orderIds: orderIds,
            groups: groups,
            covered: covered,
            unresolved: needs.unresolved,
            estimatedTotalCents: totalEstimated
        )
    }

    /// Guarda todas las compras del modo compras en una sola copia atómica:
    /// marcas nuevas, precios nuevos, movimientos de inventario y un gasto por tienda.
    @discardableResult
    public mutating func completeShoppingTrip(
        purchases: [ShoppingPurchaseDraft],
        spentAt: Date? = nil,
        ctx: MutationContext = MutationContext()
    ) throws -> ShoppingTripResult {
        var copy = self

        guard !purchases.isEmpty else {
            throw DomainError.invalidValue(detail: String(localized: "No hay compras que guardar", bundle: .module))
        }

        let effectiveDate = spentAt ?? ctx.now

        var createdPresentations: [Presentation] = []
        var priceRecords: [PriceRecord] = []
        var movements: [StockMovement] = []
        var expenses: [Expense] = []

        var totalsBySupplier: [String?: Int] = [:]
        var movementIdsBySupplier: [String?: [String]] = [:]

        for draft in purchases {
            let hasPres = draft.presentationId != nil
            let hasNew = draft.newBrand != nil
            guard hasPres != hasNew else {
                throw DomainError.invalidValue(detail: String(localized: "Elige una marca o agrega una nueva", bundle: .module))
            }

            guard draft.packages >= 1 && draft.packages <= 10_000 else {
                throw DomainError.invalidValue(detail: String(localized: "Los paquetes deben ser entre 1 y 10,000", bundle: .module))
            }

            guard draft.packagePriceCents >= 0 else {
                throw DomainError.invalidValue(detail: String(localized: "El precio no puede ser negativo", bundle: .module))
            }

            let presentation: Presentation
            if let nb = draft.newBrand {
                presentation = try copy.createPresentation(
                    ingredientId: draft.ingredientId,
                    brand: nb.brand,
                    supplierId: nb.supplierId,
                    packageQuantity: nb.packageQuantity,
                    packageUnitId: nb.packageUnitId,
                    packCount: nb.packCount,
                    packItemQuantity: nb.packItemQuantity,
                    packItemUnitId: nb.packItemUnitId,
                    ctx: ctx
                )
                createdPresentations.append(presentation)
            } else if let pid = draft.presentationId {
                guard let existing = copy.presentations.active(pid), existing.ingredientId == draft.ingredientId else {
                    throw DomainError.invalidReference(detail: String(localized: "Esa marca no es de este ingrediente", bundle: .module))
                }
                presentation = existing
            } else {
                throw DomainError.invalidValue(detail: String(localized: "Elige una marca o agrega una nueva", bundle: .module))
            }

            let priceRecord = try copy.addPrice(
                presentationId: presentation.id,
                priceCents: draft.packagePriceCents,
                recordedAt: effectiveDate,
                note: "Compra",
                ctx: ctx
            )
            priceRecords.append(priceRecord)

            let totalCents = draft.packages * draft.packagePriceCents
            let movement = try copy.recordPurchase(
                ingredientId: draft.ingredientId,
                presentationId: presentation.id,
                packages: draft.packages,
                totalCents: totalCents,
                occurredAt: effectiveDate,
                ctx: ctx
            )
            movements.append(movement)

            let sid = presentation.supplierId
            totalsBySupplier[sid, default: 0] += totalCents
            movementIdsBySupplier[sid, default: []].append(movement.id)
        }

        // Orden determinista de proveedores (con tienda primero por id, luego sin tienda)
        let sortedSupplierKeys = totalsBySupplier.keys.sorted { a, b in
            switch (a, b) {
            case let (sa?, sb?): return sa < sb
            case (.some, .none): return true
            case (.none, .some): return false
            case (.none, .none): return false
            }
        }

        for sid in sortedSupplierKeys {
            guard let total = totalsBySupplier[sid], total > 0 else { continue }
            let desc: String
            if let sid = sid {
                let name = copy.suppliers.active(sid)?.name ?? sid
                desc = "Compra de ingredientes · \(name)"
            } else {
                desc = "Compra de ingredientes"
            }

            let expense = try copy.createExpense(
                description: desc,
                amountCents: total,
                spentAt: effectiveDate,
                category: "Ingredientes",
                supplierId: sid,
                ctx: ctx
            )
            expenses.append(expense)

            let movIds = Set(movementIdsBySupplier[sid] ?? [])
            for i in 0..<movements.count where movIds.contains(movements[i].id) {
                movements[i].expenseId = expense.id
            }
            for i in 0..<copy.stockMovements.count where movIds.contains(copy.stockMovements[i].id) {
                copy.stockMovements[i].expenseId = expense.id
            }
        }

        self = copy
        return ShoppingTripResult(
            movements: movements,
            priceRecords: priceRecords,
            expenses: expenses,
            createdPresentations: createdPresentations
        )
    }

    /// Recetas activas cuyo costo por tanda cambió respecto a `previous`, ordenadas por mayor diferencia absoluta.
    public func recipeCostChanges(comparedTo previous: KitchenData, now: Date = Date()) -> [RecipeCostChange] {
        let currentIndex = costingIndex()
        let prevIndex = previous.costingIndex()

        var changes: [RecipeCostChange] = []
        for recipe in recipes where recipe.isActive {
            guard let newCost = try? currentIndex.calculateRecipeCost(recipeId: recipe.id, now: now),
                  let oldCost = try? prevIndex.calculateRecipeCost(recipeId: recipe.id, now: now),
                  newCost.batchCostCents != oldCost.batchCostCents else {
                continue
            }
            changes.append(
                RecipeCostChange(
                    id: recipe.id,
                    recipeName: recipe.name,
                    oldBatchCostCents: oldCost.batchCostCents,
                    newBatchCostCents: newCost.batchCostCents
                )
            )
        }

        return changes.sorted { a, b in
            let diffA = abs(a.newBatchCostCents - a.oldBatchCostCents)
            let diffB = abs(b.newBatchCostCents - b.oldBatchCostCents)
            if diffA != diffB { return diffA > diffB }
            let cmp = compareNamesInsensitive(a.recipeName, b.recipeName)
            if cmp != .orderedSame { return cmp == .orderedAscending }
            return a.id < b.id
        }
    }
}
