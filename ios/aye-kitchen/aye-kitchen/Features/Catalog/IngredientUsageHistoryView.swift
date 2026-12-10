import SwiftUI
import TipKit
import KitchenDomain

/// Textos compartidos de "Por marca y a granel" e "Historial de uso".
enum UsageText {
    static let bulkName = String(localized: "A granel o sin marca")
    static let deletedBrandName = String(localized: "Marca borrada")

    static func brandName(_ presentationId: String?, data: KitchenData) -> String {
        guard let presentationId else { return bulkName }
        guard let presentation = data.presentations.first(where: { $0.id == presentationId }),
              presentation.deletedAt == nil else { return deletedBrandName }
        return presentation.brand
    }

    /// Cantidad positiva con su unidad base ("500 ml"). Nunca negativa.
    static func amount(_ value: Decimal, baseUnit: BaseUnit) -> String {
        let nonNegative = value < 0 ? Decimal(0) : value
        return "\(Quantity.format(Qty.text(nonNegative))) \(baseUnit.symbol)"
    }

    static func spokenAmount(_ value: Decimal, baseUnit: BaseUnit) -> String {
        let nonNegative = value < 0 ? Decimal(0) : value
        let quantity = Quantity.format(Qty.text(nonNegative))
        return switch baseUnit {
        case .g: String(localized: "\(quantity) gramos")
        case .ml: String(localized: "\(quantity) mililitros")
        case .pz: String(localized: "\(quantity) piezas")
        }
    }

    static func orders(_ count: Int) -> String {
        count == 1 ? String(localized: "1 pedido") : String(localized: "\(count) pedidos")
    }

    static func dateTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = KitchenLocale.locale
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}

/// "Uso y niveles": gráfica de uso y niveles y, debajo, cómo se ha usado un ingrediente en pedidos (por receta y marca).
struct IngredientUsageHistoryView: View {
    let ingredientId: String
    private let store: LocalStore

    init(ingredientId: String, store: LocalStore = .shared) {
        self.ingredientId = ingredientId
        self.store = store
    }

    private var baseUnit: BaseUnit {
        store.data.ingredients.first(where: { $0.id == ingredientId })?.baseUnit ?? .g
    }

    /// Las recetas con detalle primero (ya vienen de mayor a menor); "Sin detalle" al final.
    private var usage: [RecipeUsage] {
        let all = store.data.usageHistory(ingredientId: ingredientId)
        return all.filter { $0.recipeId != nil } + all.filter { $0.recipeId == nil }
    }

    /// Misma condición que usa la gráfica para mostrar "Todavía no hay datos".
    private var hasChartData: Bool {
        UsageLevelsModel(ingredientId: ingredientId, store: store).hasData
    }

    var body: some View {
        List {
            Section {
                if hasChartData {
                    TipView(UsageChartTip())
                        .tipBackground(.surfaceCard)
                }
                UsageLevelsChart(ingredientId: ingredientId, store: store)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }

            if usage.isEmpty {
                Section {
                    ContentUnavailableView(
                        "Todavía no se ha usado en pedidos",
                        systemImage: "clock.arrow.circlepath",
                        description: Text("Cuando descuentes los ingredientes de un pedido, aquí verás con qué receta y de qué marca.")
                    )
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
                }
            } else {
                Section {
                    Text("Cómo se ha usado este ingrediente en tus pedidos: por receta y, dentro de cada una, por marca.")
                        .font(.subheadline)
                        .foregroundStyle(.inkMuted)
                }

                ForEach(usage) { recipe in
                    Section {
                        if recipe.recipeId == nil {
                            Text("Descuentos anteriores a esta versión: no sabemos de qué receta salieron.")
                                .font(.subheadline)
                                .foregroundStyle(.inkMuted)
                        }
                        ForEach(recipe.brands) { brand in
                            NavigationLink {
                                IngredientBrandUsageDetailView(
                                    recipeName: recipe.recipeName,
                                    brandName: UsageText.brandName(brand.presentationId, data: store.data),
                                    brand: brand,
                                    baseUnit: baseUnit,
                                    store: store
                                )
                            } label: {
                                UsageSummaryRow(
                                    title: UsageText.brandName(brand.presentationId, data: store.data),
                                    total: brand.total,
                                    orderCount: brand.orderCount,
                                    lastUsedAt: brand.lastUsedAt,
                                    baseUnit: baseUnit,
                                    font: .body
                                )
                            }
                        }
                    } header: {
                        UsageSummaryRow(
                            title: recipe.recipeName,
                            total: recipe.total,
                            orderCount: recipe.orderCount,
                            lastUsedAt: recipe.lastUsedAt,
                            baseUnit: baseUnit,
                            font: .headline
                        )
                        .textCase(nil)
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(.canvasBackground)
        .navigationTitle("Uso y niveles")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Nombre a la izquierda; total, pedidos y último uso a la derecha (debajo con letra grande).
private struct UsageSummaryRow: View {
    let title: String
    let total: Decimal
    let orderCount: Int
    let lastUsedAt: Date
    let baseUnit: BaseUnit
    let font: Font

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let amountText = UsageText.amount(total, baseUnit: baseUnit)
        let lastUse = InventoryFormat.relativeDateText(from: lastUsedAt)

        let titleView = Text(title)
            .font(font.weight(.semibold))
            .foregroundStyle(.inkPrimary)
            .fixedSize(horizontal: false, vertical: true)

        let details = VStack(alignment: dynamicTypeSize.isAccessibilitySize ? .leading : .trailing, spacing: Spacing.xs) {
            Text(amountText)
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(.inkPrimary)
            Text("\(UsageText.orders(orderCount)) · \(lastUse)")
                .font(.footnote)
                .foregroundStyle(.inkMuted)
        }

        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    titleView
                    details
                }
            } else {
                HStack(alignment: .firstTextBaseline, spacing: Spacing.md) {
                    titleView
                    Spacer(minLength: Spacing.sm)
                    details
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            "\(title), \(UsageText.spokenAmount(total, baseUnit: baseUnit)), \(UsageText.orders(orderCount)), último uso \(lastUse)"
        )
    }
}

/// Lista de usos de una marca dentro de una receta.
struct IngredientBrandUsageDetailView: View {
    let recipeName: String
    let brandName: String
    let brand: BrandUsage
    let baseUnit: BaseUnit
    private let store: LocalStore

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(recipeName: String, brandName: String, brand: BrandUsage, baseUnit: BaseUnit, store: LocalStore = .shared) {
        self.recipeName = recipeName
        self.brandName = brandName
        self.brand = brand
        self.baseUnit = baseUnit
        self.store = store
    }

    private func orderTitle(_ orderId: String?) -> String {
        guard let orderId, let order = store.data.orders.first(where: { $0.id == orderId && $0.deletedAt == nil }) else {
            return String(localized: "Pedido")
        }
        return String(localized: "Pedido de \(order.customerName)")
    }

    var body: some View {
        List {
            Section {
                ForEach(brand.uses) { use in
                    let title = orderTitle(use.orderId)
                    let date = UsageText.dateTime(use.date)
                    let amount = UsageText.amount(use.quantity, baseUnit: baseUnit)

                    Group {
                        if dynamicTypeSize.isAccessibilitySize {
                            VStack(alignment: .leading, spacing: Spacing.xs) {
                                Text(title).font(.body).foregroundStyle(.inkPrimary)
                                Text(date).font(.footnote).foregroundStyle(.inkMuted)
                                Text(amount).font(.body.weight(.semibold)).monospacedDigit().foregroundStyle(.inkPrimary)
                            }
                        } else {
                            HStack(alignment: .firstTextBaseline, spacing: Spacing.md) {
                                VStack(alignment: .leading, spacing: Spacing.xs) {
                                    Text(title).font(.body).foregroundStyle(.inkPrimary)
                                    Text(date).font(.footnote).foregroundStyle(.inkMuted)
                                }
                                Spacer(minLength: Spacing.sm)
                                Text(amount).font(.body.weight(.semibold)).monospacedDigit().foregroundStyle(.inkPrimary)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("\(title), \(date), \(UsageText.spokenAmount(use.quantity, baseUnit: baseUnit))")
                }
            } header: {
                Text("\(recipeName) · \(brandName)")
                    .textCase(nil)
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(.canvasBackground)
        .navigationTitle(brandName)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Previews

#if DEBUG
private func makeUsagePreviewStore() -> LocalStore {
    var data = KitchenData.previewSample
    let ctx = MutationContext()
    _ = try? data.recordCount(ingredientId: "ing-harina", counted: "5000", ctx: ctx)
    _ = try? data.recordPurchase(ingredientId: "ing-harina", presentationId: "pres-selecta", packages: 2, ctx: ctx)
    _ = try? data.recordPurchase(ingredientId: "ing-harina", presentationId: "pres-tres", packages: 2, ctx: ctx)
    _ = try? data.consumeOrderStock(
        orderId: "ord-1",
        allocations: [StockAllocation(ingredientId: "ing-harina", recipeId: "rec-pastel", presentationId: "pres-selecta")],
        ctx: ctx
    )
    _ = try? data.consumeOrderStock(
        orderId: "ord-2",
        allocations: [StockAllocation(ingredientId: "ing-harina", recipeId: "rec-galletas", presentationId: "pres-tres")],
        ctx: ctx
    )
    return LocalStore.preview(data)
}

#Preview("Historial de uso - Claro") {
    NavigationStack {
        IngredientUsageHistoryView(ingredientId: "ing-harina", store: makeUsagePreviewStore())
    }
}

#Preview("Historial de uso vacío") {
    NavigationStack {
        IngredientUsageHistoryView(ingredientId: "ing-azucar", store: .preview())
    }
}

#Preview("Historial de uso - AX3") {
    NavigationStack {
        IngredientUsageHistoryView(ingredientId: "ing-harina", store: makeUsagePreviewStore())
    }
    .dynamicTypeSize(.accessibility3)
}

#Preview("Por marca y a granel - Claro") {
    NavigationStack {
        List {
            IngredientInventorySection(ingredientId: "ing-harina", store: makeUsagePreviewStore())
        }
        .listStyle(.insetGrouped)
    }
}
#endif
