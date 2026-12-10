import SwiftUI
import KitchenDomain

/// Sección "¿Dónde sale más barato?" dentro del detalle de un ingrediente.
/// Solo se muestra cuando hay 2 o más marcas con precio registrado.
struct PriceComparisonSection: View {
    let ingredientId: String
    private let store: LocalStore

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(ingredientId: String, store: LocalStore = .shared) {
        self.ingredientId = ingredientId
        self.store = store
    }

    private var ingredient: Ingredient? {
        store.data.ingredients.first(where: { $0.id == ingredientId && $0.isActive })
    }

    private var prices: [StorePrice] {
        store.data.priceComparison(ingredientId: ingredientId)
    }

    var body: some View {
        // Una sola consulta por dibujo (cada una arma el índice de costeo).
        let prices = self.prices
        if let ingredient, prices.count >= 2 {
            Section {
                ForEach(Array(prices.enumerated()), id: \.element.id) { index, price in
                    PriceComparisonRow(
                        price: price,
                        baseUnit: ingredient.baseUnit,
                        isCheapest: index == 0
                    )
                }
            } header: {
                Text("¿Dónde sale más barato?")
            } footer: {
                Text("Comparamos solo los precios que registraste.")
            }
        }
    }
}

private struct PriceComparisonRow: View {
    let price: StorePrice
    let baseUnit: BaseUnit
    let isCheapest: Bool

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let titleText = brandAndStoreTitle
        let unitPriceText = Money.formatPerUnit(costPerBaseUnit: price.pricePerBaseUnit, baseUnit: baseUnit)
        let packageDetail = String(localized: "Paquete de \(Quantity.format(price.packageQuantity)) \(baseUnit.symbol) a \(Money.format(cents: price.priceCents))")
        let ageText = staleAgeText

        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(titleText)
                        .font(.headline)
                        .foregroundStyle(.inkPrimary)

                    if let unitPriceText {
                        Text(unitPriceText)
                            .font(.body.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(.inkPrimary)
                    }

                    Text(packageDetail)
                        .font(.subheadline)
                        .monospacedDigit()
                        .foregroundStyle(.inkMuted)

                    if let ageText {
                        Text(ageText)
                            .font(.subheadline)
                            .foregroundStyle(.inkMuted)
                    }

                    chipsView
                }
                .padding(.vertical, Spacing.xs)
            } else {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
                        Text(titleText)
                            .font(.headline)
                            .foregroundStyle(.inkPrimary)

                        Spacer()

                        if let unitPriceText {
                            Text(unitPriceText)
                                .font(.body.weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(.inkPrimary)
                        }
                    }

                    Text(packageDetail)
                        .font(.subheadline)
                        .monospacedDigit()
                        .foregroundStyle(.inkMuted)

                    if isCheapest || price.isStale {
                        HStack(spacing: Spacing.xs) {
                            chipsView
                            if let ageText {
                                Text(ageText)
                                    .font(.subheadline)
                                    .foregroundStyle(.inkMuted)
                            }
                        }
                        .padding(.top, 2)
                    }
                }
                .padding(.vertical, Spacing.xs)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityLabelText(title: titleText, unitPrice: unitPriceText, packageDetail: packageDetail, ageText: ageText))
    }

    private var brandAndStoreTitle: String {
        if let supplier = price.supplierName?.trimmingCharacters(in: .whitespacesAndNewlines), !supplier.isEmpty {
            return "\(price.brand) · \(supplier)"
        }
        return price.brand
    }

    private var staleAgeText: String? {
        guard price.isStale, let days = price.ageDays else { return nil }
        if days <= 0 {
            return String(localized: "hoy")
        } else if days == 1 {
            return String(localized: "hace 1 día")
        } else {
            return String(localized: "hace \(days) días")
        }
    }

    @ViewBuilder
    private var chipsView: some View {
        HStack(spacing: Spacing.xs) {
            if isCheapest {
                Chip(String(localized: "Más barato"), tone: .success)
            }
            if price.isStale {
                Chip(String(localized: "Precio viejo"), tone: .warning)
            }
        }
    }

    private func accessibilityLabelText(title: String, unitPrice: String?, packageDetail: String, ageText: String?) -> String {
        var parts = [title]
        if let unitPrice {
            parts.append(unitPrice)
        }
        parts.append(packageDetail)
        if isCheapest {
            parts.append(String(localized: "más barato"))
        }
        if price.isStale {
            parts.append(String(localized: "precio viejo"))
            if let ageText {
                parts.append(ageText)
            }
        }
        return parts.joined(separator: ", ")
    }
}

// MARK: - Previews

#if DEBUG
#Preview("Claro") {
    List {
        PriceComparisonSection(ingredientId: "ing-harina", store: .preview())
    }
    .listStyle(.insetGrouped)
}

#Preview("Letra AX3") {
    List {
        PriceComparisonSection(ingredientId: "ing-harina", store: .preview())
    }
    .listStyle(.insetGrouped)
    .dynamicTypeSize(.accessibility3)
}
#endif
