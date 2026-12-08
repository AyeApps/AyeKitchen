import Foundation
import KitchenDomain
import Observation

/// Modelo de presentación para el detalle de un pedido (MVVM, Regla 5 / Bloque I18 local-first).
@Observable
final class OrderDetailModel {
    enum StockPrompt: Identifiable, Equatable {
        case consume(OrderStatus)
        case giveBack(OrderStatus)

        var id: String {
            switch self {
            case .consume(let status): "consume-\(status.rawValue)"
            case .giveBack(let status): "giveBack-\(status.rawValue)"
            }
        }
    }

    let orderId: String
    var store: LocalStore
    var isWorking = false
    var errorMessage: String?
    var pendingStockPrompt: StockPrompt?

    init(orderId: String, store: LocalStore = .shared) {
        self.orderId = orderId
        self.store = store
    }

    var order: Order? {
        try? store.data.order(id: orderId)
    }

    /// Tandas necesarias y sobrante calculados para este pedido.
    var batchNeeds: [BatchNeed] {
        guard let order else { return [] }
        return store.data.batchNeeds(for: order)
    }

    /// Indica si este pedido ya descontó sus ingredientes del inventario.
    var hasConsumedStock: Bool {
        store.data.hasConsumedStock(orderId: orderId)
    }

    /// Ingredientes con inventario que se descontarían para este pedido.
    var stockPreview: [IngredientNeed] {
        store.data.orderStockPreview(orderId: orderId)
    }

    /// Plan de descuento por ingrediente, receta y marca (K13).
    var stockPlan: [StockPlanLine] {
        store.data.orderStockPlan(orderId: orderId)
    }

    /// Faltantes para surtir este pedido.
    var shortages: [ShoppingItem] {
        store.data.orderShortages(orderId: orderId)
    }

    /// Indica si las recetas del pedido usan algún ingrediente.
    var hasIngredientNeeds: Bool {
        guard let order else { return false }
        return !store.data.ingredientNeeds(for: [order]).items.isEmpty
    }

    /// Decide si debe preguntar antes de cambiar el estado del pedido por inventario.
    func requestStatus(_ newStatus: OrderStatus) {
        guard let currentStatus = order?.status else { return }

        if newStatus == .enProceso && currentStatus != .enProceso && !hasConsumedStock && !stockPreview.isEmpty {
            if stockPlan.isEmpty {
                updateStatus(newStatus, consume: true, giveBack: false)
            } else {
                pendingStockPrompt = .consume(newStatus)
            }
            return
        }

        if (newStatus == .cancelado || newStatus == .pendiente) && currentStatus != newStatus && hasConsumedStock {
            pendingStockPrompt = .giveBack(newStatus)
            return
        }

        updateStatus(newStatus)
    }

    /// Cambia el estado del pedido.
    func updateStatus(_ newStatus: OrderStatus) {
        updateStatus(newStatus, consume: false, giveBack: false)
    }

    /// Cambia el estado del pedido y opcionalmente descuenta o regresa ingredientes en un solo `mutate`.
    func updateStatus(_ newStatus: OrderStatus, consume: Bool, giveBack: Bool, allocations: [StockAllocation]? = nil) {
        isWorking = true
        errorMessage = nil
        defer { isWorking = false }

        do {
            try store.mutate { data, ctx in
                try data.updateOrder(id: orderId, status: newStatus, ctx: ctx)
                if consume {
                    try data.consumeOrderStock(orderId: orderId, allocations: allocations, ctx: ctx)
                }
                if giveBack {
                    data.returnOrderStock(orderId: orderId, ctx: ctx)
                }
            }
        } catch let domainError as DomainError {
            errorMessage = domainError.detail
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Descuenta los ingredientes del pedido sin cambiar su estado.
    func consumeStockNow(allocations: [StockAllocation]? = nil) {
        isWorking = true
        errorMessage = nil
        defer { isWorking = false }

        do {
            try store.mutate { data, ctx in
                try data.consumeOrderStock(orderId: orderId, allocations: allocations, ctx: ctx)
            }
        } catch let domainError as DomainError {
            errorMessage = domainError.detail
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Regresa al inventario los ingredientes descontados sin cambiar el estado.
    func giveBackStockNow() {
        isWorking = true
        errorMessage = nil
        defer { isWorking = false }

        do {
            try store.mutate { data, ctx in
                data.returnOrderStock(orderId: orderId, ctx: ctx)
            }
        } catch let domainError as DomainError {
            errorMessage = domainError.detail
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Borra el pedido en modo soft delete.
    func deleteOrder() throws {
        try deleteOrder(giveBack: false)
    }

    /// Borra el pedido en modo soft delete y, si aplica, regresa sus ingredientes al inventario.
    func deleteOrder(giveBack: Bool) throws {
        isWorking = true
        errorMessage = nil
        defer { isWorking = false }

        do {
            try store.mutate { data, ctx in
                if giveBack {
                    data.returnOrderStock(orderId: orderId, ctx: ctx)
                }
                try data.deleteOrder(id: orderId, ctx: ctx)
            }
        } catch let domainError as DomainError {
            errorMessage = domainError.detail
            throw domainError
        } catch {
            errorMessage = error.localizedDescription
            throw error
        }
    }

    /// Borra un pago registrado.
    func deletePayment(id: String) {
        isWorking = true
        errorMessage = nil
        defer { isWorking = false }

        do {
            try store.mutate { data, ctx in
                try data.deletePayment(orderId: orderId, paymentId: id, ctx: ctx)
            }
        } catch let domainError as DomainError {
            errorMessage = domainError.detail
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
