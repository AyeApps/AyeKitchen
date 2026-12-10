import SwiftUI
import TipKit
import KitchenDomain

/// Sección "Inventario" dentro del detalle de un ingrediente.
struct IngredientInventorySection: View {
    let ingredientId: String
    private let store: LocalStore

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var movementSheetMode: StockMovementModel.Mode?
    @State private var showingSettingsSheet = false

    /// Un solo consejo a la vez, en orden de prioridad (con y sin el bloque de marcas).
    @State private var tipsWithSources = TipGroup(.ordered) {
        InventorySourcesTip()
        InventoryActionsTip()
        InventoryMinimumTip()
    }
    @State private var tipsWithoutSources = TipGroup(.ordered) {
        InventoryActionsTip()
        InventoryMinimumTip()
    }

    init(ingredientId: String, store: LocalStore = .shared) {
        self.ingredientId = ingredientId
        self.store = store
    }

    private var stock: IngredientStock? {
        store.data.inventoryList().first(where: { $0.id == ingredientId })
    }

    private var history: [StockMovement] {
        store.data.stockHistory(ingredientId: ingredientId)
    }

    private var hasOrderUse: Bool {
        history.contains { $0.kind == .orderUse }
    }

    private var sources: [SourceStock] {
        store.data.stockBySource(ingredientId: ingredientId)
    }

    private var showsSourcesBlock: Bool {
        let rows = sources
        return rows.count > 1 || rows.first?.presentationId != nil
    }

    private var currentTip: (any Tip)? {
        showsSourcesBlock ? tipsWithSources.currentTip : tipsWithoutSources.currentTip
    }

    var body: some View {
        if let stock {
            Section {
                if stock.isTracked {
                    trackedHeader(stock: stock)
                } else {
                    untrackedHeader
                }

                settingsRows(stock: stock)

                if stock.isTracked {
                    sourcesBlock(stock: stock)
                    actionButtonsRow
                }

                if !history.isEmpty {
                    ForEach(Array(history.prefix(3))) { movement in
                        StockMovementRow(
                            movement: movement,
                            baseUnit: stock.baseUnit,
                            data: store.data
                        )
                    }

                    if history.count > 3 {
                        NavigationLink("Ver todo") {
                            StockHistoryView(ingredientId: ingredientId, store: store)
                        }
                    }
                }

                if stock.isTracked || hasOrderUse {
                    NavigationLink("Uso y niveles") {
                        IngredientUsageHistoryView(ingredientId: ingredientId, store: store)
                    }
                }
            } header: {
                // Las hojas van en el encabezado (una sola vista estable). Sobre el
                // Section se aplicarían a cada fila y se pelean entre sí.
                Text("Inventario")
                    .sheet(item: $movementSheetMode) { mode in
                        StockMovementSheet(ingredientId: ingredientId, mode: mode, store: store)
                    }
                    .sheet(isPresented: $showingSettingsSheet) {
                        InventorySettingsSheet(ingredientId: ingredientId, store: store)
                    }
            } footer: {
                Text("Lo que tienes se calcula con tus compras, ajustes, pedidos y conteos.")
            }
            .animation(Motion.animation(Motion.content, reduceMotion: reduceMotion), value: stock)
        }
    }

    // MARK: - Encabezado con inventario

    private func trackedHeader(stock: IngredientStock) -> some View {
        let onHand = InventoryFormat.nonNegativeOnHand(stock.onHand, baseUnit: stock.baseUnit)

        let summary = VStack(alignment: .leading, spacing: Spacing.xs) {
            Text("Tienes \(onHand.text)")
                .font(.title2.weight(.heavy))
                .monospacedDigit()
                .foregroundStyle(.inkPrimary)

            if onHand.isNegative {
                Text("Tus movimientos restan más de lo que registraste. Cuenta lo que tienes para cuadrarlo.")
                    .font(.subheadline)
                    .foregroundStyle(.inkMuted)
            }

            if let lastCountAt = stock.lastCountAt {
                Text("Último conteo: \(InventoryFormat.relativeDateText(from: lastCountAt))")
                    .font(.subheadline)
                    .foregroundStyle(.inkMuted)
            } else {
                Text("Aún no lo has contado")
                    .font(.subheadline)
                    .foregroundStyle(.inkMuted)
            }
        }
        .accessibilityElement(children: .combine)

        // "Corregir cantidad" abre el mismo conteo: la forma directa de cambiar cuánto tienes.
        let correctButton = Button {
            movementSheetMode = .count
        } label: {
            Label("Corregir cantidad", systemImage: "pencil")
                .font(.subheadline.weight(.semibold))
        }
        .buttonStyle(.borderless)
        .accessibilityHint("Abre el conteo para cambiar cuánto tienes")

        return Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: Spacing.sm) {
                    summary
                    correctButton
                }
            } else {
                HStack(alignment: .top, spacing: Spacing.md) {
                    summary
                    Spacer(minLength: Spacing.sm)
                    correctButton
                }
            }
        }
        .padding(.vertical, Spacing.xs)
    }

    // MARK: - Por marca y a granel

    @ViewBuilder
    private func sourcesBlock(stock: IngredientStock) -> some View {
        let rows = sources
        // Con una sola fuente nula no hay nada que repartir.
        if showsSourcesBlock {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                Text("Por marca y a granel")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.inkPrimary)
                    .accessibilityAddTraits(.isHeader)

                TipView(currentTip as? InventorySourcesTip)
                    .tipBackground(.surfaceCard)

                ForEach(rows) { row in
                    sourceRow(row, baseUnit: stock.baseUnit)
                }

                if rows.contains(where: { $0.expected < 0 }) {
                    Text("Tus movimientos restan más de lo que registraste. Cuenta lo que tienes para cuadrarlo.")
                        .font(.subheadline)
                        .foregroundStyle(.inkMuted)
                }

                Text("Lo que debería haber de cada marca según tus compras, pedidos y conteos.")
                    .font(.footnote)
                    .foregroundStyle(.inkMuted)
            }
            .padding(.vertical, Spacing.xs)
        }
    }

    private func sourceRow(_ row: SourceStock, baseUnit: BaseUnit) -> some View {
        let name = UsageText.brandName(row.presentationId, data: store.data)
        let amount = UsageText.amount(row.expected, baseUnit: baseUnit)

        let amountView = HStack(spacing: Spacing.xs) {
            Text(amount)
                .font(.body.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(.inkPrimary)
            if row.isApproximate {
                Text("aprox.")
                    .font(.footnote)
                    .foregroundStyle(.inkMuted)
            }
        }

        return Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(name).font(.body).foregroundStyle(.inkPrimary)
                    amountView
                }
            } else {
                HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
                    Text(name).font(.body).foregroundStyle(.inkPrimary)
                    Spacer(minLength: Spacing.sm)
                    amountView
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            row.isApproximate
                ? String(localized: "\(name), \(UsageText.spokenAmount(row.expected, baseUnit: baseUnit)), aproximado")
                : "\(name), \(UsageText.spokenAmount(row.expected, baseUnit: baseUnit))"
        )
    }

    // MARK: - Encabezado sin inventario

    private var untrackedHeader: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text("Aún no llevas inventario de este ingrediente.")
                .font(.subheadline)
                .foregroundStyle(.inkMuted)

            TipView(InventoryStartTip())
                .tipBackground(.surfaceCard)

            Button("Contar lo que tengo") {
                movementSheetMode = .count
            }
            .buttonStyle(.kitchenPrimary)
        }
        .padding(.vertical, Spacing.xs)
    }

    // MARK: - Mínimo y merma

    @ViewBuilder
    private func settingsRows(stock: IngredientStock) -> some View {
        if let minStock = stock.minStock {
            let minText = String(localized: "Mínimo: \(Quantity.format(minStock)) \(stock.baseUnit.symbol)")

            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        Text(minText)
                            .font(.body)
                            .monospacedDigit()
                            .foregroundStyle(.inkPrimary)

                        if stock.isBelowMin {
                            Chip(String(localized: "Bajo el mínimo"), tone: .warning)
                        }
                    }
                } else {
                    HStack(alignment: .center, spacing: Spacing.sm) {
                        Text(minText)
                            .font(.body)
                            .monospacedDigit()
                            .foregroundStyle(.inkPrimary)

                        Spacer()

                        if stock.isBelowMin {
                            Chip(String(localized: "Bajo el mínimo"), tone: .warning)
                        }
                    }
                }
            }
            .accessibilityElement(children: .combine)
        }

        if let waste = stock.wastePercent, waste > 0 {
            Text("Merma al preparar: \(waste)%")
                .font(.body)
                .monospacedDigit()
                .foregroundStyle(.inkPrimary)
        }

        Button("Ajustar mínimo y merma") {
            showingSettingsSheet = true
        }
        .font(.body.weight(.semibold))
        .foregroundStyle(Color.accentColor)
        .popoverTip(stock.isTracked ? currentTip as? InventoryMinimumTip : nil, arrowEdge: .top)
    }

    // MARK: - Botones de acción

    @ViewBuilder
    private var actionButtonsRow: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(spacing: Spacing.sm) {
                actionButtons
            }
            .padding(.vertical, Spacing.xs)
            .popoverTip(currentTip as? InventoryActionsTip, arrowEdge: .top)
        } else {
            HStack(spacing: Spacing.sm) {
                actionButtons
            }
            .padding(.vertical, Spacing.xs)
            .popoverTip(currentTip as? InventoryActionsTip, arrowEdge: .top)
        }
    }

    @ViewBuilder
    private var actionButtons: some View {
        Button("Compré") {
            movementSheetMode = .purchase
        }
        .buttonStyle(.kitchenSecondary)

        Button("Contar") {
            movementSheetMode = .count
        }
        .buttonStyle(.kitchenSecondary)

        Button(String(localized: "inventory.adjustments", defaultValue: "Ajustes")) {
            movementSheetMode = .adjust
        }
        .buttonStyle(.kitchenSecondary)
    }
}

// MARK: - Previews

#if DEBUG
private func makeTrackedInventoryPreviewStore() -> LocalStore {
    var data = KitchenData.previewSample
    let ctx = MutationContext()
    _ = try? data.setInventorySettings(ingredientId: "ing-harina", wastePercent: 15, minStock: "2000", ctx: ctx)
    _ = try? data.recordCount(ingredientId: "ing-harina", counted: "1500", ctx: ctx)
    _ = try? data.recordPurchase(ingredientId: "ing-harina", presentationId: "pres-selecta", packages: 1, ctx: ctx)
    _ = try? data.recordStockOut(ingredientId: "ing-harina", kind: .externalUse, quantity: "500", note: "Galletas de muestra", ctx: ctx)
    _ = try? data.recordStockOut(ingredientId: "ing-harina", kind: .waste, quantity: "100", ctx: ctx)
    return LocalStore.preview(data)
}

#Preview("Con inventario - Claro") {
    NavigationStack {
        List {
            IngredientInventorySection(ingredientId: "ing-harina", store: makeTrackedInventoryPreviewStore())
        }
        .listStyle(.insetGrouped)
    }
}

#Preview("Sin inventario - Claro") {
    NavigationStack {
        List {
            IngredientInventorySection(ingredientId: "ing-azucar", store: .preview())
        }
        .listStyle(.insetGrouped)
    }
}

#Preview("Con inventario - AX3") {
    NavigationStack {
        List {
            IngredientInventorySection(ingredientId: "ing-harina", store: makeTrackedInventoryPreviewStore())
        }
        .listStyle(.insetGrouped)
    }
    .dynamicTypeSize(.accessibility3)
}
#endif
