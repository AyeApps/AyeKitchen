import SwiftUI
import KitchenDomain

/// Historial completo de movimientos de inventario de un ingrediente.
struct StockHistoryView: View {
    let ingredientId: String
    private let store: LocalStore

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var movementToDelete: StockMovement?
    @State private var showingDeleteConfirmation = false
    @State private var deleteErrorMessage: String?

    init(ingredientId: String, store: LocalStore = .shared) {
        self.ingredientId = ingredientId
        self.store = store
    }

    private var ingredient: Ingredient? {
        store.data.ingredients.first(where: { $0.id == ingredientId && $0.isActive })
    }

    private var movements: [StockMovement] {
        store.data.stockHistory(ingredientId: ingredientId)
    }

    var body: some View {
        Group {
            if let ingredient {
                if movements.isEmpty {
                    ContentUnavailableView(
                        "Sin movimientos",
                        systemImage: "clock.arrow.circlepath",
                        description: Text("Aquí aparecerán tus compras, ajustes, pedidos y conteos.")
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List {
                        ForEach(movements) { movement in
                            StockMovementRow(
                                movement: movement,
                                baseUnit: ingredient.baseUnit,
                                data: store.data
                            )
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                if movement.kind != .orderUse {
                                    Button(role: .destructive) {
                                        movementToDelete = movement
                                        showingDeleteConfirmation = true
                                    } label: {
                                        Label("Borrar", systemImage: "trash")
                                    }
                                }
                            }
                        }
                    }
                    .listStyle(.insetGrouped)
                    .scrollContentBackground(.hidden)
                    .animation(Motion.animation(Motion.content, reduceMotion: reduceMotion), value: movements)
                }
            } else {
                ContentUnavailableView("Ingrediente no encontrado", systemImage: "questionmark.folder")
            }
        }
        .background(.canvasBackground)
        .navigationTitle("Movimientos")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog(
            "¿Borrar este movimiento?",
            isPresented: $showingDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Borrar", role: .destructive) {
                if let movement = movementToDelete {
                    performDelete(movement)
                }
            }
            Button("Cancelar", role: .cancel) {
                movementToDelete = nil
            }
        } message: {
            Text("Lo que tienes se recalcula sin él.")
        }
        .alert("No se pudo borrar", isPresented: Binding(
            get: { deleteErrorMessage != nil },
            set: { if !$0 { deleteErrorMessage = nil } }
        )) {
            Button("Aceptar", role: .cancel) {
                deleteErrorMessage = nil
            }
        } message: {
            if let deleteErrorMessage {
                Text(deleteErrorMessage)
            }
        }
    }

    private func performDelete(_ movement: StockMovement) {
        do {
            try store.mutate { data, ctx in
                try data.deleteStockMovement(id: movement.id, ctx: ctx)
            }
            Haptics.success()
            movementToDelete = nil
        } catch let domainError as DomainError {
            Haptics.error()
            deleteErrorMessage = domainError.detail
        } catch {
            Haptics.error()
            deleteErrorMessage = error.localizedDescription
        }
    }
}

/// Fila reutilizable para un movimiento de inventario (usada en `IngredientInventorySection` y `StockHistoryView`).
struct StockMovementRow: View {
    let movement: StockMovement
    let baseUnit: BaseUnit
    let data: KitchenData

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let title = rowTitle
        let change = InventoryFormat.signedChange(movement.quantity, baseUnit: baseUnit)
        let dateText = formatDate(movement.occurredAt)
        let note = movement.note?.trimmingCharacters(in: .whitespacesAndNewlines)

        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    HStack(spacing: Spacing.sm) {
                        Image(systemName: iconName)
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.tint)
                            .accessibilityHidden(true)

                        Text(title)
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.inkPrimary)
                    }

                    Text(change)
                        .font(.body.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(.inkPrimary)

                    Text(subtitleLine(dateText: dateText))
                        .font(.subheadline)
                        .foregroundStyle(.inkMuted)

                    if let note, !note.isEmpty {
                        Text(note)
                            .font(.footnote)
                            .foregroundStyle(.inkSecondary)
                    }

                    sourcesList
                }
                .padding(.vertical, Spacing.xs)
            } else {
                HStack(alignment: .top, spacing: Spacing.md) {
                    Image(systemName: iconName)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.tint)
                        .frame(width: 24, alignment: .center)
                        .padding(.top, 2)
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
                            Text(title)
                                .font(.body.weight(.semibold))
                                .foregroundStyle(.inkPrimary)

                            Spacer()

                            Text(change)
                                .font(.body.weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(.inkPrimary)
                        }

                        Text(subtitleLine(dateText: dateText))
                            .font(.subheadline)
                            .foregroundStyle(.inkMuted)

                        if let note, !note.isEmpty {
                            Text(note)
                                .font(.footnote)
                                .foregroundStyle(.inkSecondary)
                        }

                        sourcesList
                    }
                }
                .padding(.vertical, Spacing.xs)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityLabelText(title: title, change: change, dateText: dateText, note: note))
    }

    /// Orígenes de la diferencia de un conteo, una línea cada uno.
    private var sourceLineTexts: [String] {
        guard movement.kind == .count, let sources = movement.sources else { return [] }
        return sources.map { source in
            let brand: String
            if let presId = source.presentationId {
                if let pres = data.presentations.first(where: { $0.id == presId && $0.isActive }) {
                    brand = pres.brand
                } else {
                    brand = String(localized: "Marca borrada")
                }
            } else {
                brand = String(localized: "A granel")
            }
            return "\(source.reason.displayName) · \(brand) · \(Quantity.format(source.quantity)) \(baseUnit.symbol)"
        }
    }

    private func brandLabel(forId id: String?) -> String {
        guard let id else { return String(localized: "A granel") }
        if let pres = data.presentations.first(where: { $0.id == id && $0.isActive }) {
            return pres.brand
        }
        return String(localized: "Marca borrada")
    }

    /// K14: lo contado por fuente en un conteo, una línea cada una.
    private var countedLineTexts: [String] {
        guard movement.kind == .count, let counts = movement.counts else { return [] }
        return counts.map { counted in
            String(localized: "Contado · \(brandLabel(forId: counted.presentationId)) · \(Quantity.format(counted.quantity)) \(baseUnit.symbol)")
        }
    }

    private var detailLineTexts: [String] { sourceLineTexts + countedLineTexts }

    @ViewBuilder
    private var sourcesList: some View {
        ForEach(detailLineTexts, id: \.self) { text in
            Text(text)
                .font(.footnote)
                .foregroundStyle(.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var iconName: String {
        switch movement.kind {
        case .purchase: "cart"
        case .orderUse: "list.clipboard"
        case .externalUse: "arrow.up.right"
        case .waste: "trash"
        case .count: "checklist"
        case .adjustment: "slider.horizontal.3"
        default: "questionmark"
        }
    }

    private var rowTitle: String {
        switch movement.kind {
        case .purchase:
            if let presId = movement.presentationId,
               let pres = data.presentations.first(where: { $0.id == presId }) {
                if let pkgs = movement.packages {
                    return String(localized: "Compra · \(pkgs) × \(pres.brand)")
                }
                return String(localized: "Compra · \(pres.brand)")
            }
            return String(localized: "Compra")
        case .orderUse:
            if let orderId = movement.orderId,
               let order = data.orders.first(where: { $0.id == orderId }) {
                return String(localized: "Pedido de \(order.customerName)")
            }
            return String(localized: "Pedido")
        case .externalUse:
            return String(localized: "Lo usé para otra cosa")
        case .waste:
            return String(localized: "Se echó a perder")
        case .adjustment:
            return String(localized: "Ajuste")
        case .count:
            if let counted = movement.countedQuantity {
                return String(localized: "Conteo: \(Quantity.format(counted)) \(baseUnit.symbol)")
            }
            return String(localized: "Conteo")
        default:
            return String(localized: "Movimiento")
        }
    }

    private func subtitleLine(dateText: String) -> String {
        var parts = [dateText]
        if movement.kind == .purchase {
            if let supplierId = movement.supplierId,
               let supplier = data.suppliers.first(where: { $0.id == supplierId && $0.isActive }) {
                parts.append(supplier.name)
            }
            if let totalCents = movement.totalCents {
                parts.append(Money.format(cents: totalCents))
            }
        }
        switch movement.kind {
        case .adjustment, .waste, .externalUse:
            if let presId = movement.presentationId {
                parts.append(brandLabel(forId: presId))
            }
        case .orderUse:
            if let uses = movement.uses, !uses.isEmpty {
                let recipes = uses.map { "\($0.recipeName) \(Quantity.format($0.quantity)) \(baseUnit.symbol)" }
                parts.append(recipes.joined(separator: " · "))
            }
            if let presId = movement.presentationId {
                parts.append(brandLabel(forId: presId))
            }
        default:
            break
        }
        return parts.joined(separator: " · ")
    }

    private func formatDate(_ date: Date) -> String {
        date.formatted(.dateTime.day().month(.abbreviated).year().hour().minute().locale(KitchenLocale.locale))
    }

    private func accessibilityLabelText(title: String, change: String, dateText: String, note: String?) -> String {
        var parts = [title, change, subtitleLine(dateText: dateText)]
        if let note, !note.isEmpty {
            parts.append(note)
        }
        parts.append(contentsOf: detailLineTexts)
        return parts.joined(separator: ", ")
    }
}

// MARK: - Previews

#if DEBUG
private func makeHistoryPreviewStore() -> LocalStore {
    var data = KitchenData.previewSample
    let ctx = MutationContext()
    _ = try? data.setInventorySettings(ingredientId: "ing-harina", wastePercent: nil, minStock: "1000", ctx: ctx)
    _ = try? data.recordPurchase(ingredientId: "ing-harina", presentationId: "pres-selecta", packages: 2, totalCents: 4700, note: "Bulto", ctx: ctx)
    _ = try? data.recordStockOut(ingredientId: "ing-harina", kind: .externalUse, quantity: "250", note: "Para empanizar", ctx: ctx)
    _ = try? data.recordStockOut(ingredientId: "ing-harina", kind: .waste, quantity: "50", ctx: ctx)
    _ = try? data.consumeOrderStock(orderId: "ord-1", ctx: ctx)
    _ = try? data.recordCount(ingredientId: "ing-harina", counted: "1500", ctx: ctx)
    let onHand = data.stockOnHand(ingredientId: "ing-harina")
    _ = try? data.recordCount(
        ingredientId: "ing-harina",
        counted: Qty.text(onHand + 20),
        note: "Conteo de la semana",
        sources: [
            CountSourceInput(reason: .givenExtra, quantity: "10"),
            CountSourceInput(reason: .leftover, presentationId: "pres-selecta", quantity: "10")
        ],
        ctx: ctx
    )
    return LocalStore.preview(data)
}

private func makeOrderUsePreviewStore() -> LocalStore {
    var data = KitchenData.previewSample
    let ctx = MutationContext()
    _ = try? data.recordPurchase(ingredientId: "ing-harina", presentationId: "pres-selecta", packages: 2, totalCents: 4700, ctx: ctx)
    _ = try? data.consumeOrderStock(orderId: "ord-1", ctx: ctx)
    _ = try? data.recordAdjustment(
        ingredientId: "ing-harina", kind: .waste, direction: .subtract, quantity: "50",
        presentationId: "pres-selecta", ctx: ctx
    )
    return LocalStore.preview(data)
}

#Preview("Descuento de pedido por receta") {
    NavigationStack {
        StockHistoryView(ingredientId: "ing-harina", store: makeOrderUsePreviewStore())
    }
}

#Preview("Claro") {
    NavigationStack {
        StockHistoryView(ingredientId: "ing-harina", store: makeHistoryPreviewStore())
    }
}

#Preview("Letra AX3") {
    NavigationStack {
        StockHistoryView(ingredientId: "ing-harina", store: makeHistoryPreviewStore())
    }
    .dynamicTypeSize(.accessibility3)
}
#endif
