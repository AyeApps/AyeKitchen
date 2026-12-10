import SwiftUI
import KitchenDomain

/// Pantalla final del modo compras: resume lo guardado y muestra qué recetas cambiaron de costo.
struct ShoppingResultView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let result: ShoppingTripResult
    let costChanges: [RecipeCostChange]
    let onDone: () -> Void

    @ScaledMetric(relativeTo: .largeTitle) private var sealSize: CGFloat = 48

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.section) {
                summaryCard
                costChangesSection
            }
            .padding(.horizontal, Spacing.xl)
            .padding(.top, Spacing.md)
            .padding(.bottom, Spacing.xxl)
        }
        .background(.canvasBackground)
        .navigationTitle("Compra guardada")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .interactiveDismissDisabled(true)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 0) {
                Divider()
                Button("Listo") {
                    onDone()
                }
                .buttonStyle(.kitchenPrimary)
                .padding(.horizontal, Spacing.xl)
                .padding(.vertical, Spacing.md)
            }
            .background(.canvasBackground)
        }
    }

    // MARK: - Secciones

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Image(systemName: "checkmark.seal")
                .resizable()
                .scaledToFit()
                .frame(width: sealSize, height: sealSize)
                .foregroundStyle(.successText)
                .accessibilityHidden(true)

            Text(savedSummaryText)
                .font(.headline.weight(.bold))
                .foregroundStyle(.inkPrimary)
                .fixedSize(horizontal: false, vertical: true)

            if !result.createdPresentations.isEmpty {
                let brandNames = result.createdPresentations.map(\.brand).joined(separator: ", ")
                Text("Marcas nuevas: \(brandNames)")
                    .font(.subheadline)
                    .foregroundStyle(.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .softCard()
    }

    @ViewBuilder
    private var costChangesSection: some View {
        if costChanges.isEmpty {
            Text("Tus costos siguen igual.")
                .font(.subheadline)
                .foregroundStyle(.inkMuted)
        } else {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                Text("Tus recetas cambiaron de costo")
                    .sectionTitleStyle()

                RowGroup {
                    ForEach(costChanges) { change in
                        costChangeRow(change)
                    }
                }
            }
        }
    }

    private func costChangeRow(_ change: RecipeCostChange) -> some View {
        let diff = change.newBatchCostCents - change.oldBatchCostCents
        let isIncrease = diff > 0
        let sign = isIncrease ? "+" : "-"
        let arrowName = isIncrease ? "arrow.up.right" : "arrow.down.right"
        let toneColor: Color = isIncrease ? .warningText : .successText
        let badgeBackground: Color = isIncrease ? .warningSoft : .successSoft

        let oldText = Money.format(cents: change.oldBatchCostCents)
        let newText = Money.format(cents: change.newBatchCostCents)
        let diffText = "(\(sign)\(Money.format(cents: abs(diff))))"

        return Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Label(change.recipeName, systemImage: arrowName)
                        .font(.headline)
                        .foregroundStyle(.inkPrimary)
                        .labelStyle(.titleAndIcon)

                    Text("\(oldText) → \(newText) \(diffText)")
                        .font(.subheadline.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(toneColor)
                }
            } else {
                HStack(alignment: .center, spacing: Spacing.md) {
                    Image(systemName: arrowName)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(toneColor)
                        .padding(Spacing.sm)
                        .background(badgeBackground, in: .circle)
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(change.recipeName)
                            .font(.headline)
                            .foregroundStyle(.inkPrimary)

                        Text("\(oldText) → \(newText) \(diffText)")
                            .font(.subheadline.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(toneColor)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.vertical, Spacing.md)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(change.recipeName): de \(oldText) a \(newText), diferencia \(sign)\(Money.format(cents: abs(diff)))")
    }

    private var savedSummaryText: String {
        let m = result.movements.count
        let e = result.expenses.count
        let p = result.priceRecords.count

        let compras = m == 1 ? String(localized: "1 compra") : String(localized: "\(m) compras")
        let gastos = e == 1 ? String(localized: "1 gasto en Finanzas") : String(localized: "\(e) gastos en Finanzas")
        let precios = p == 1 ? String(localized: "1 precio nuevo") : String(localized: "\(p) precios nuevos")

        return String(localized: "Guardamos \(compras), \(gastos) y \(precios).")
    }
}

// MARK: - Previews

#if DEBUG
#Preview("Con cambios de costo - Claro") {
    let now = Date()
    let sampleResult = ShoppingTripResult(
        movements: [
            StockMovement(id: "m1", ingredientId: "ing-harina", kind: .purchase, quantity: "1000", occurredAt: now, createdAt: now, updatedAt: now),
            StockMovement(id: "m2", ingredientId: "ing-huevo", kind: .purchase, quantity: "30", occurredAt: now, createdAt: now, updatedAt: now),
        ],
        priceRecords: [
            PriceRecord(id: "p1", presentationId: "pres-selecta", priceCents: 2800, recordedAt: now, createdAt: now, updatedAt: now),
            PriceRecord(id: "p2", presentationId: "pres-sanjuan", priceCents: 9000, recordedAt: now, createdAt: now, updatedAt: now),
        ],
        expenses: [
            Expense(id: "e1", description: "Compra de ingredientes · Walmart", amountCents: 2800, spentAt: now, createdAt: now, updatedAt: now),
            Expense(id: "e2", description: "Compra de ingredientes · Costco", amountCents: 9000, spentAt: now, createdAt: now, updatedAt: now),
        ],
        createdPresentations: [
            Presentation(id: "pres-nueva", ingredientId: "ing-chispas", brand: "Turín", packageQuantity: "1000", createdAt: now, updatedAt: now),
        ]
    )
    let sampleChanges = [
        RecipeCostChange(id: "rec-1", recipeName: "Pastel de chocolate", oldBatchCostCents: 21000, newBatchCostCents: 22500),
        RecipeCostChange(id: "rec-2", recipeName: "Galletas con chispas", oldBatchCostCents: 9500, newBatchCostCents: 8900),
    ]

    NavigationStack {
        ShoppingResultView(result: sampleResult, costChanges: sampleChanges) {}
    }
}

#Preview("Letra AX3") {
    let now = Date()
    let sampleResult = ShoppingTripResult(
        movements: [
            StockMovement(id: "m1", ingredientId: "ing-harina", kind: .purchase, quantity: "1000", occurredAt: now, createdAt: now, updatedAt: now),
        ],
        priceRecords: [
            PriceRecord(id: "p1", presentationId: "pres-selecta", priceCents: 2800, recordedAt: now, createdAt: now, updatedAt: now),
        ],
        expenses: [
            Expense(id: "e1", description: "Compra de ingredientes · Walmart", amountCents: 2800, spentAt: now, createdAt: now, updatedAt: now),
        ],
        createdPresentations: []
    )
    let sampleChanges = [
        RecipeCostChange(id: "rec-1", recipeName: "Pastel de chocolate", oldBatchCostCents: 21000, newBatchCostCents: 22500),
    ]

    NavigationStack {
        ShoppingResultView(result: sampleResult, costChanges: sampleChanges) {}
    }
    .dynamicTypeSize(.accessibility3)
}
#endif
