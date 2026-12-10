import SwiftUI
import TipKit
import KitchenDomain

/// I59: hoja con el plan de descuento de un pedido (por ingrediente, por receta y por marca).
struct StockDeductionSheet: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let lines: [StockPlanLine]
    let store: LocalStore
    let confirmTitle: String
    /// Si existe, se ofrece "Solo cambiar el estado" como botón secundario.
    let onSkip: (() -> Void)?
    /// Recibe solo las filas que la persona cambió respecto del plan.
    let onConfirm: ([StockAllocation]) -> Void
    let onCancel: () -> Void

    /// Elección por fila (ingrediente y receta). Cadena vacía = a granel o sin marca.
    @State private var choices: [String: String]

    init(
        lines: [StockPlanLine],
        store: LocalStore,
        confirmTitle: String,
        onSkip: (() -> Void)? = nil,
        onConfirm: @escaping ([StockAllocation]) -> Void,
        onCancel: @escaping () -> Void
    ) {
        self.lines = lines
        self.store = store
        self.confirmTitle = confirmTitle
        self.onSkip = onSkip
        self.onConfirm = onConfirm
        self.onCancel = onCancel
        var initial: [String: String] = [:]
        for line in lines {
            initial[Self.key(line.ingredientId, line.recipeId)] = line.presentationId ?? ""
        }
        self._choices = State(initialValue: initial)
    }

    private static func key(_ ingredientId: String, _ recipeId: String) -> String {
        "\(ingredientId)|\(recipeId)"
    }

    private func key(_ line: StockPlanLine) -> String {
        Self.key(line.ingredientId, line.recipeId)
    }

    /// Ingredientes en orden de aparición, con sus filas.
    private var groups: [(ingredientId: String, name: String, lines: [StockPlanLine])] {
        var order: [String] = []
        var map: [String: [StockPlanLine]] = [:]
        for line in lines {
            if map[line.ingredientId] == nil { order.append(line.ingredientId) }
            map[line.ingredientId, default: []].append(line)
        }
        return order.compactMap { id in
            guard let rows = map[id], let first = rows.first else { return nil }
            return (id, first.ingredientName, rows)
        }
    }

    private func isChanged(_ line: StockPlanLine) -> Bool {
        (choices[key(line)] ?? "") != (line.presentationId ?? "")
    }

    private func brands(for ingredientId: String) -> [CatalogPresentation] {
        (try? store.data.presentations(forIngredient: ingredientId)) ?? []
    }

    private func brandLabel(_ presentation: CatalogPresentation) -> String {
        let pkg = packageText(for: presentation)
        if let supplier = presentation.supplierName?.trimmingCharacters(in: .whitespacesAndNewlines), !supplier.isEmpty {
            return "\(presentation.brand) · \(supplier) · \(pkg)"
        }
        return "\(presentation.brand) · \(pkg)"
    }

    private func selectedLabel(for line: StockPlanLine) -> String {
        let id = choices[key(line)] ?? ""
        if id.isEmpty { return String(localized: "A granel o sin marca") }
        if let found = brands(for: line.ingredientId).first(where: { $0.id == id }) {
            return found.brand
        }
        return String(localized: "A granel o sin marca")
    }

    private func quantityText(_ line: StockPlanLine) -> String {
        "\(Quantity.format(line.quantity)) \(line.baseUnit.symbol)"
    }

    private func changedAllocations() -> [StockAllocation] {
        lines.filter(isChanged).map { line in
            let id = choices[key(line)] ?? ""
            return StockAllocation(ingredientId: line.ingredientId, recipeId: line.recipeId,
                                   presentationId: id.isEmpty ? nil : id)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.xl) {
                    Text("Elige de qué marca sale cada ingrediente. Puedes cambiarla si ese día usaste otra.")
                        .font(.subheadline)
                        .foregroundStyle(.inkMuted)

                    TipView(StockDeductionTip())
                        .tipBackground(.surfaceCard)

                    ForEach(groups, id: \.ingredientId) { group in
                        VStack(alignment: .leading, spacing: Spacing.md) {
                            Text(group.name)
                                .font(.headline)
                                .foregroundStyle(.inkPrimary)
                                .accessibilityAddTraits(.isHeader)
                            VStack(alignment: .leading, spacing: Spacing.lg) {
                                ForEach(group.lines, id: \.recipeId) { line in
                                    row(line)
                                }
                            }
                            .softCard()
                        }
                    }

                    VStack(spacing: Spacing.md) {
                        Button(confirmTitle) {
                            KitchenTips.markDeductionConfirmed()
                            onConfirm(changedAllocations())
                        }
                        .buttonStyle(.kitchenPrimary)

                        if let onSkip {
                            Button("Solo cambiar el estado") {
                                onSkip()
                            }
                            .buttonStyle(.kitchenSecondary)
                        }
                    }
                }
                .padding(.horizontal, Spacing.xl)
                .padding(.top, Spacing.lg)
                .padding(.bottom, Spacing.xxl)
                .animation(Motion.animation(Motion.content, reduceMotion: reduceMotion), value: choices)
            }
            .background(.canvasBackground)
            .navigationTitle("Descontar del inventario")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") {
                        onCancel()
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func row(_ line: StockPlanLine) -> some View {
        let changed = isChanged(line)
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.sm))
            : AnyLayout(HStackLayout(alignment: .center, spacing: Spacing.md))
        layout {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(line.recipeName)
                    .font(.body)
                    .foregroundStyle(.inkPrimary)
                Text(quantityText(line))
                    .font(.subheadline)
                    .monospacedDigit()
                    .foregroundStyle(.inkMuted)
                if changed {
                    Text("Cambiada")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.inkMuted)
                }
            }
            if !dynamicTypeSize.isAccessibilitySize {
                Spacer(minLength: Spacing.sm)
            }
            brandMenu(line)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            changed
                ? String(localized: "\(line.ingredientName), para \(line.recipeName), \(quantityText(line)), de \(selectedLabel(for: line)), cambiada")
                : String(localized: "\(line.ingredientName), para \(line.recipeName), \(quantityText(line)), de \(selectedLabel(for: line))")
        )
    }

    private func brandMenu(_ line: StockPlanLine) -> some View {
        let selected = choices[key(line)] ?? ""
        return Menu {
            ForEach(brands(for: line.ingredientId)) { presentation in
                Button {
                    choices[key(line)] = presentation.id
                } label: {
                    if selected == presentation.id {
                        Label(brandLabel(presentation), systemImage: "checkmark")
                    } else {
                        Text(brandLabel(presentation))
                    }
                }
            }
            Button {
                choices[key(line)] = ""
            } label: {
                if selected.isEmpty {
                    Label("A granel o sin marca", systemImage: "checkmark")
                } else {
                    Text("A granel o sin marca")
                }
            }
        } label: {
            HStack(spacing: Spacing.sm) {
                Text(selectedLabel(for: line))
                    .font(.body)
                    .foregroundStyle(.inkPrimary)
                    .multilineTextAlignment(.leading)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.inkMuted)
            }
            .contentShape(Rectangle())
        }
        .accessibilityLabel("Marca de \(line.ingredientName) para \(line.recipeName): \(selectedLabel(for: line))")
    }
}

#if DEBUG
private func makeDeductionPreviewStore() -> (LocalStore, [StockPlanLine]) {
    var data = KitchenData.previewSample
    let now = Date()
    data.presentations.append(
        Presentation(id: "pres-alpura-leche", ingredientId: "ing-leche", brand: "Alpura", supplierId: "sup-costco",
                     packageQuantity: "1000", createdAt: now, updatedAt: now)
    )
    data.recipes.append(
        Recipe(id: "rec-frappe", name: "Frappé de vainilla",
               items: [RecipeItem(kind: .ingredient, refId: "ing-leche", quantity: "300",
                                  pinnedPresentationId: "pres-alpura-leche")],
               yieldQuantity: "1", yieldUnit: .pz, servings: 1, createdAt: now, updatedAt: now)
    )
    data.orders.append(
        Order(id: "ord-preview-dos-recetas", customerId: "cus-ana", customerName: "Ana López",
              deliveryAt: now.addingTimeInterval(86_400),
              items: [
                OrderItem(recipeId: "rec-pastel", recipeName: "Pastel de vainilla", quantity: "1",
                          unitPriceCents: 16618, unitCostCentsSnapshot: 11870),
                OrderItem(recipeId: "rec-frappe", recipeName: "Frappé de vainilla", quantity: "2",
                          unitPriceCents: 6000, unitCostCentsSnapshot: 2000),
              ],
              createdAt: now, updatedAt: now)
    )
    _ = try? data.recordCount(ingredientId: "ing-leche", counted: "5000")
    _ = try? data.recordCount(ingredientId: "ing-harina", counted: "5000")
    _ = try? data.recordCount(ingredientId: "ing-huevo", counted: "30")
    let plan = data.orderStockPlan(orderId: "ord-preview-dos-recetas")
    return (LocalStore.preview(data), plan)
}

#Preview("Descontar del inventario") {
    let (store, plan) = makeDeductionPreviewStore()
    StockDeductionSheet(
        lines: plan,
        store: store,
        confirmTitle: "Descontar y pasar a En proceso",
        onSkip: {},
        onConfirm: { _ in },
        onCancel: {}
    )
}

#Preview("Descontar AX3") {
    let (store, plan) = makeDeductionPreviewStore()
    StockDeductionSheet(
        lines: plan,
        store: store,
        confirmTitle: "Descontar",
        onConfirm: { _ in },
        onCancel: {}
    )
    .dynamicTypeSize(.accessibility3)
}
#endif
