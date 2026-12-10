import Foundation

// MARK: - Reglas de escritura de inventario (K10)

extension KitchenData {

    private static func validateInventoryNote(_ note: String?) throws -> String? {
        guard let trimmed = note?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
            return nil
        }
        guard trimmed.count <= 200 else {
            throw DomainError.invalidValue(detail: String(localized: "La nota no puede tener más de 200 caracteres", bundle: .module))
        }
        return trimmed
    }

    private func parseAndConvertToBase(quantity: String, unitId: String?, ingredient: Ingredient) throws -> Decimal {
        guard let parsed = Qty.decimal(quantity) else {
            throw DomainError.invalidValue(detail: String(localized: "Escribe una cantidad válida", bundle: .module))
        }
        return try costingIndex().convertToBase(quantity: parsed, unitId: unitId, ingredient: ingredient)
    }

    /// Configura el porcentaje de merma y el mínimo de existencias de un ingrediente.
    @discardableResult
    public mutating func setInventorySettings(
        ingredientId: String,
        wastePercent: Int?,
        minStock: String?,
        minStockUnitId: String? = nil,
        ctx: MutationContext = MutationContext()
    ) throws -> Ingredient {
        var copy = self

        guard let idx = copy.ingredients.activeIndex(of: ingredientId) else {
            throw DomainError.notFound(detail: String(localized: "Ingrediente no encontrado", bundle: .module))
        }
        var ingredient = copy.ingredients[idx]

        let finalWaste: Int?
        if let w = wastePercent, w != 0 {
            guard w >= 1 && w <= 90 else {
                throw DomainError.invalidValue(detail: String(localized: "La merma debe ser entre 1% y 90%", bundle: .module))
            }
            finalWaste = w
        } else {
            finalWaste = nil
        }

        let finalMinStock: String?
        if let rawMin = minStock?.trimmingCharacters(in: .whitespacesAndNewlines), !rawMin.isEmpty {
            guard let parsed = Qty.decimal(rawMin) else {
                throw DomainError.invalidValue(detail: String(localized: "Escribe una cantidad válida", bundle: .module))
            }
            if parsed < 0 {
                throw DomainError.invalidValue(detail: String(localized: "El mínimo no puede ser negativo", bundle: .module))
            }
            if parsed == 0 {
                finalMinStock = nil
            } else {
                let converted = try copy.costingIndex().convertToBase(
                    quantity: parsed,
                    unitId: minStockUnitId,
                    ingredient: ingredient
                )
                finalMinStock = Qty.text(converted)
            }
        } else {
            finalMinStock = nil
        }

        ingredient.wastePercent = finalWaste
        ingredient.minStock = finalMinStock
        ingredient.updatedAt = ctx.now
        copy.ingredients[idx] = ingredient
        self = copy
        return ingredient
    }

    /// Registra una compra de inventario (con marca y paquetes, o con cantidad directa).
    @discardableResult
    public mutating func recordPurchase(
        ingredientId: String,
        presentationId: String? = nil,
        packages: Int? = nil,
        quantity: String? = nil,
        unitId: String? = nil,
        totalCents: Int? = nil,
        occurredAt: Date? = nil,
        note: String? = nil,
        supplierId: String? = nil,
        ctx: MutationContext = MutationContext()
    ) throws -> StockMovement {
        var copy = self

        guard let ingredient = copy.ingredients.active(ingredientId) else {
            throw DomainError.notFound(detail: String(localized: "Ingrediente no encontrado", bundle: .module))
        }

        if let sid = supplierId, !copy.suppliers.contains(where: { $0.id == sid && $0.isActive }) {
            throw DomainError.invalidReference(detail: String(localized: "Esa tienda o puesto no existe", bundle: .module))
        }

        if let total = totalCents, total < 0 {
            throw DomainError.invalidValue(detail: String(localized: "El total no puede ser negativo", bundle: .module))
        }

        let cleanNote = try Self.validateInventoryNote(note)

        let finalQtyInBase: Decimal
        let finalPresId: String?
        let finalPackages: Int?

        if let presId = presentationId {
            guard let pres = copy.presentations.active(presId), pres.ingredientId == ingredientId else {
                throw DomainError.invalidReference(detail: String(localized: "Esa marca no es de este ingrediente", bundle: .module))
            }
            if packages == nil, let qtyStr = quantity {
                // K11: compra a granel con marca opcional.
                let qtyInBase = try copy.parseAndConvertToBase(quantity: qtyStr, unitId: unitId, ingredient: ingredient)
                guard qtyInBase > 0 else {
                    throw DomainError.invalidValue(detail: String(localized: "La cantidad debe ser mayor que cero", bundle: .module))
                }
                finalQtyInBase = qtyInBase
                finalPresId = presId
                finalPackages = nil
            } else {
                guard let pkgs = packages, pkgs >= 1 && pkgs <= 10_000 else {
                    throw DomainError.invalidValue(detail: String(localized: "Los paquetes deben ser entre 1 y 10,000", bundle: .module))
                }
                let pkgQty = Qty.decimal(pres.packageQuantity) ?? 0
                finalQtyInBase = Decimal(pkgs) * pkgQty
                finalPresId = presId
                finalPackages = pkgs
            }
        } else {
            guard let qtyStr = quantity else {
                throw DomainError.invalidValue(detail: String(localized: "Escribe una cantidad válida", bundle: .module))
            }
            let qtyInBase = try copy.parseAndConvertToBase(quantity: qtyStr, unitId: unitId, ingredient: ingredient)
            guard qtyInBase > 0 else {
                throw DomainError.invalidValue(detail: String(localized: "La cantidad debe ser mayor que cero", bundle: .module))
            }
            finalQtyInBase = qtyInBase
            finalPresId = nil
            finalPackages = nil
        }

        let movement = StockMovement(
            id: ctx.newId(),
            ingredientId: ingredientId,
            kind: .purchase,
            quantity: Qty.text(finalQtyInBase),
            countedQuantity: nil,
            presentationId: finalPresId,
            packages: finalPackages,
            totalCents: totalCents,
            orderId: nil,
            expenseId: nil,
            note: cleanNote,
            occurredAt: occurredAt ?? ctx.now,
            createdAt: ctx.now,
            updatedAt: ctx.now,
            supplierId: supplierId
        )

        copy.stockMovements.append(movement)
        self = copy
        return movement
    }

    /// Registra una salida de inventario por consumo de fuera (`.externalUse`) o merma (`.waste`).
    @discardableResult
    public mutating func recordStockOut(
        ingredientId: String,
        kind: StockMovementKind,
        quantity: String,
        unitId: String? = nil,
        occurredAt: Date? = nil,
        note: String? = nil,
        ctx: MutationContext = MutationContext()
    ) throws -> StockMovement {
        var copy = self

        guard let ingredient = copy.ingredients.active(ingredientId) else {
            throw DomainError.notFound(detail: String(localized: "Ingrediente no encontrado", bundle: .module))
        }

        guard kind == .externalUse || kind == .waste else {
            throw DomainError.invalidValue(detail: String(localized: "Tipo de salida no válido", bundle: .module))
        }

        let cleanNote = try Self.validateInventoryNote(note)
        let qtyInBase = try copy.parseAndConvertToBase(quantity: quantity, unitId: unitId, ingredient: ingredient)
        guard qtyInBase > 0 else {
            throw DomainError.invalidValue(detail: String(localized: "La cantidad debe ser mayor que cero", bundle: .module))
        }

        let movement = StockMovement(
            id: ctx.newId(),
            ingredientId: ingredientId,
            kind: kind,
            quantity: Qty.text(-qtyInBase),
            note: cleanNote,
            occurredAt: occurredAt ?? ctx.now,
            createdAt: ctx.now,
            updatedAt: ctx.now
        )

        copy.stockMovements.append(movement)
        self = copy
        return movement
    }

    /// Dirección de un ajuste de inventario (K11).
    public enum AdjustmentDirection: Sendable, Hashable {
        case subtract
        case add
    }

    /// Registra una merma, un uso fuera de la app (solo restan) o un ajuste (suma o resta).
    @discardableResult
    public mutating func recordAdjustment(
        ingredientId: String,
        kind: StockMovementKind,
        direction: AdjustmentDirection,
        quantity: String,
        unitId: String? = nil,
        occurredAt: Date? = nil,
        note: String? = nil,
        presentationId: String? = nil,
        ctx: MutationContext = MutationContext()
    ) throws -> StockMovement {
        var copy = self

        guard let ingredient = copy.ingredients.active(ingredientId) else {
            throw DomainError.notFound(detail: String(localized: "Ingrediente no encontrado", bundle: .module))
        }

        if let presId = presentationId {
            guard let pres = copy.presentations.active(presId), pres.ingredientId == ingredientId else {
                throw DomainError.invalidReference(detail: String(localized: "Esa marca no es de este ingrediente", bundle: .module))
            }
        }

        guard kind == .externalUse || kind == .waste || kind == .adjustment else {
            throw DomainError.invalidValue(detail: String(localized: "Tipo de movimiento no válido", bundle: .module))
        }
        if kind != .adjustment && direction == .add {
            throw DomainError.invalidValue(detail: String(localized: "La merma y el uso fuera de la app solo restan", bundle: .module))
        }

        let cleanNote = try Self.validateInventoryNote(note)
        let qtyInBase = try copy.parseAndConvertToBase(quantity: quantity, unitId: unitId, ingredient: ingredient)
        guard qtyInBase > 0 else {
            throw DomainError.invalidValue(detail: String(localized: "La cantidad debe ser mayor que cero", bundle: .module))
        }

        let movement = StockMovement(
            id: ctx.newId(),
            ingredientId: ingredientId,
            kind: kind,
            quantity: Qty.text(direction == .add ? qtyInBase : -qtyInBase),
            presentationId: presentationId,
            note: cleanNote,
            occurredAt: occurredAt ?? ctx.now,
            createdAt: ctx.now,
            updatedAt: ctx.now
        )

        copy.stockMovements.append(movement)
        self = copy
        return movement
    }

    /// Registra un conteo físico; guarda `countedQuantity` y la diferencia respecto a lo que había.
    @discardableResult
    public mutating func recordCount(
        ingredientId: String,
        counted: String,
        unitId: String? = nil,
        occurredAt: Date? = nil,
        note: String? = nil,
        sources: [CountSourceInput]? = nil,
        countedBySource: [CountBySourceInput]? = nil,
        ctx: MutationContext = MutationContext()
    ) throws -> StockMovement {
        var copy = self

        guard let ingredient = copy.ingredients.active(ingredientId) else {
            throw DomainError.notFound(detail: String(localized: "Ingrediente no encontrado", bundle: .module))
        }

        let cleanNote = try Self.validateInventoryNote(note)
        let countedInBase = try copy.parseAndConvertToBase(quantity: counted, unitId: unitId, ingredient: ingredient)
        guard countedInBase >= 0 else {
            throw DomainError.invalidValue(detail: String(localized: "Lo contado no puede ser negativo", bundle: .module))
        }

        let currentOnHand = copy.stockOnHand(ingredientId: ingredientId)
        let diff = countedInBase - currentOnHand

        var savedSources: [StockSource]?
        if let sources, !sources.isEmpty {
            guard diff != 0 else {
                throw DomainError.invalidValue(detail: String(localized: "No hay diferencia que explicar", bundle: .module))
            }
            var list: [StockSource] = []
            var sum: Decimal = 0
            for input in sources {
                let reason = input.reason
                if diff > 0, reason == .waste || reason == .used {
                    throw DomainError.invalidValue(detail: String(localized: "Ese motivo solo aplica cuando falta producto", bundle: .module))
                }
                if diff < 0, reason == .givenExtra || reason == .leftover {
                    throw DomainError.invalidValue(detail: String(localized: "Ese motivo solo aplica cuando sobra producto", bundle: .module))
                }
                if let presId = input.presentationId {
                    guard let pres = copy.presentations.active(presId), pres.ingredientId == ingredientId else {
                        throw DomainError.invalidReference(detail: String(localized: "Esa marca no es de este ingrediente", bundle: .module))
                    }
                }
                let inBase = try copy.parseAndConvertToBase(quantity: input.quantity, unitId: input.unitId, ingredient: ingredient)
                guard inBase > 0 else {
                    throw DomainError.invalidValue(detail: String(localized: "La cantidad debe ser mayor que cero", bundle: .module))
                }
                sum += inBase
                list.append(StockSource(
                    reason: reason,
                    presentationId: input.presentationId,
                    quantity: Qty.text(inBase),
                    note: try Self.validateInventoryNote(input.note)
                ))
            }
            let magnitude = diff < 0 ? -diff : diff
            guard sum <= magnitude else {
                throw DomainError.invalidValue(detail: String(localized: "Lo explicado no puede pasar de la diferencia", bundle: .module))
            }
            savedSources = list
        }

        var savedCounts: [StockCounted]?
        if let countedBySource, !countedBySource.isEmpty {
            var list: [StockCounted] = []
            var seen: Set<String> = []
            var sum: Decimal = 0
            for input in countedBySource {
                if let presId = input.presentationId {
                    guard let pres = copy.presentations.active(presId), pres.ingredientId == ingredientId else {
                        throw DomainError.invalidReference(detail: String(localized: "Esa marca no es de este ingrediente", bundle: .module))
                    }
                }
                let key = input.presentationId ?? "\u{0}bulk"
                guard seen.insert(key).inserted else {
                    throw DomainError.invalidValue(detail: String(localized: "No repitas la misma marca en el conteo", bundle: .module))
                }
                let inBase = try copy.parseAndConvertToBase(quantity: input.quantity, unitId: input.unitId, ingredient: ingredient)
                guard inBase >= 0 else {
                    throw DomainError.invalidValue(detail: String(localized: "Lo contado no puede ser negativo", bundle: .module))
                }
                sum += inBase
                list.append(StockCounted(presentationId: input.presentationId, quantity: Qty.text(inBase)))
            }
            guard sum == countedInBase else {
                throw DomainError.invalidValue(detail: String(localized: "El total contado no coincide con la suma de las marcas", bundle: .module))
            }
            savedCounts = list
        }

        let movement = StockMovement(
            id: ctx.newId(),
            ingredientId: ingredientId,
            kind: .count,
            quantity: Qty.text(diff),
            countedQuantity: Qty.text(countedInBase),
            note: cleanNote,
            occurredAt: occurredAt ?? ctx.now,
            createdAt: ctx.now,
            updatedAt: ctx.now,
            sources: savedSources,
            counts: savedCounts
        )

        copy.stockMovements.append(movement)
        self = copy
        return movement
    }

    /// Suma las líneas de un conteo (cantidades sueltas con su unidad y paquetes por marca, con medios)
    /// y devuelve el total en la unidad base del ingrediente. No guarda nada: el total se pasa a `recordCount`.
    public func countTotalInBase(
        ingredientId: String,
        looseLines: [CountLooseLine],
        packageLines: [CountPackageLine]
    ) throws -> Decimal {
        guard let ingredient = ingredients.active(ingredientId) else {
            throw DomainError.notFound(detail: String(localized: "Ingrediente no encontrado", bundle: .module))
        }
        guard !looseLines.isEmpty || !packageLines.isEmpty else {
            throw DomainError.invalidValue(detail: String(localized: "Escribe una cantidad válida", bundle: .module))
        }

        var total: Decimal = 0

        for line in looseLines {
            let inBase = try parseAndConvertToBase(quantity: line.quantity, unitId: line.unitId, ingredient: ingredient)
            guard inBase >= 0 else {
                throw DomainError.invalidValue(detail: String(localized: "Lo contado no puede ser negativo", bundle: .module))
            }
            total += inBase
        }

        for line in packageLines {
            guard let pres = presentations.active(line.presentationId), pres.ingredientId == ingredientId else {
                throw DomainError.invalidReference(detail: String(localized: "Esa marca no es de este ingrediente", bundle: .module))
            }
            guard let pkgs = Qty.decimal(line.packages), pkgs > 0, pkgs <= 10_000 else {
                throw DomainError.invalidValue(detail: String(localized: "Los paquetes deben ser entre 0.5 y 10,000", bundle: .module))
            }
            let pkgQty = Qty.decimal(pres.packageQuantity) ?? 0
            total += pkgs * pkgQty
        }

        return total
    }

    /// Borra un movimiento de inventario (soft delete).
    public mutating func deleteStockMovement(
        id: String,
        ctx: MutationContext = MutationContext()
    ) throws {
        var copy = self

        guard let idx = copy.stockMovements.activeIndex(of: id) else {
            throw DomainError.notFound(detail: String(localized: "Movimiento no encontrado", bundle: .module))
        }

        copy.stockMovements[idx].deletedAt = ctx.now
        copy.stockMovements[idx].updatedAt = ctx.now
        self = copy
    }

    /// Descuenta del inventario los ingredientes con inventario necesarios para un pedido.
    @discardableResult
    public mutating func consumeOrderStock(
        orderId: String,
        allocations: [StockAllocation]? = nil,
        ctx: MutationContext = MutationContext()
    ) throws -> [StockMovement] {
        var copy = self

        guard copy.orders.active(orderId) != nil else {
            throw DomainError.notFound(detail: String(localized: "Pedido no encontrado", bundle: .module))
        }

        guard !copy.hasConsumedStock(orderId: orderId) else {
            throw DomainError.invalidValue(detail: String(localized: "Este pedido ya descontó sus ingredientes", bundle: .module))
        }

        var plan = copy.orderStockPlan(orderId: orderId)

        // K13: las elecciones reemplazan la fuente de su línea (la cantidad no cambia).
        for choice in allocations ?? [] {
            if let presId = choice.presentationId {
                guard let pres = copy.presentations.active(presId), pres.ingredientId == choice.ingredientId else {
                    throw DomainError.invalidReference(detail: String(localized: "Esa marca no es de este ingrediente", bundle: .module))
                }
            }
            guard let i = plan.firstIndex(where: { $0.ingredientId == choice.ingredientId && $0.recipeId == choice.recipeId }) else {
                throw DomainError.invalidValue(detail: String(localized: "Esa elección no corresponde a este pedido", bundle: .module))
            }
            plan[i].presentationId = choice.presentationId
        }

        guard !plan.isEmpty else { return [] }

        // Un movimiento por ingrediente y fuente, en el orden del plan.
        struct GroupKey: Hashable { var ingredientId: String; var presentationId: String? }
        var order: [GroupKey] = []
        var groups: [GroupKey: [StockPlanLine]] = [:]
        for line in plan {
            let key = GroupKey(ingredientId: line.ingredientId, presentationId: line.presentationId)
            if groups[key] == nil { order.append(key) }
            groups[key, default: []].append(line)
        }

        var created: [StockMovement] = []
        for key in order {
            let lines = groups[key] ?? []
            var total: Decimal = 0
            var uses: [StockUse] = []
            for line in lines {
                let q = Qty.decimal(line.quantity) ?? 0
                total += q
                if let j = uses.firstIndex(where: { $0.recipeId == line.recipeId }) {
                    uses[j].quantity = Qty.text((Qty.decimal(uses[j].quantity) ?? 0) + q)
                } else {
                    uses.append(StockUse(recipeId: line.recipeId, recipeName: line.recipeName, quantity: Qty.text(q)))
                }
            }
            let movement = StockMovement(
                id: ctx.newId(),
                ingredientId: key.ingredientId,
                kind: .orderUse,
                quantity: Qty.text(-total),
                presentationId: key.presentationId,
                orderId: orderId,
                occurredAt: ctx.now,
                createdAt: ctx.now,
                updatedAt: ctx.now,
                uses: uses
            )
            copy.stockMovements.append(movement)
            created.append(movement)
        }

        self = copy
        return created
    }

    /// Marca como borrados todos los movimientos `.orderUse` activos de un pedido y devuelve cuántos.
    @discardableResult
    public mutating func returnOrderStock(
        orderId: String,
        ctx: MutationContext = MutationContext()
    ) -> Int {
        var copy = self
        var count = 0

        for i in 0..<copy.stockMovements.count {
            if copy.stockMovements[i].isActive &&
                copy.stockMovements[i].kind == .orderUse &&
                copy.stockMovements[i].orderId == orderId {
                copy.stockMovements[i].deletedAt = ctx.now
                copy.stockMovements[i].updatedAt = ctx.now
                count += 1
            }
        }

        self = copy
        return count
    }
}

/// K12: un origen de la diferencia de un conteo, tal como lo escribe la persona (cantidad en texto y su unidad).
public struct CountSourceInput: Sendable, Hashable {
    public var reason: StockSourceReason
    public var presentationId: String?
    public var quantity: String
    public var unitId: String?
    public var note: String?

    public init(reason: StockSourceReason, presentationId: String? = nil, quantity: String,
                unitId: String? = nil, note: String? = nil) {
        self.reason = reason
        self.presentationId = presentationId
        self.quantity = quantity
        self.unitId = unitId
        self.note = note
    }
}

/// K14: lo contado de una fuente en un conteo, tal como lo escribe la persona (nulo = a granel o sin marca).
public struct CountBySourceInput: Sendable, Hashable {
    public var presentationId: String?
    public var quantity: String
    public var unitId: String?

    public init(presentationId: String? = nil, quantity: String, unitId: String? = nil) {
        self.presentationId = presentationId
        self.quantity = quantity
        self.unitId = unitId
    }
}

/// Línea suelta de un conteo: cantidad en texto y su unidad (nulo = unidad base).
public struct CountLooseLine: Sendable, Hashable {
    public var quantity: String
    public var unitId: String?

    public init(quantity: String, unitId: String?) {
        self.quantity = quantity
        self.unitId = unitId
    }
}

/// Línea de paquetes de un conteo: marca y número de paquetes en texto decimal (admite medios).
public struct CountPackageLine: Sendable, Hashable {
    public var presentationId: String
    public var packages: String

    public init(presentationId: String, packages: String) {
        self.presentationId = presentationId
        self.packages = packages
    }
}
