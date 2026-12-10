import SwiftUI
import KitchenDomain

private struct ShoppingSavedOutcome: Hashable {
    let result: ShoppingTripResult
    let costChanges: [RecipeCostChange]
}

/// Resumen previo a guardar la compra completa en inventario, precios y Finanzas.
struct ShoppingSummarySheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let model: ShoppingModel
    let onFinishFlow: () -> Void

    @State private var spentAt: Date = Date()
    @State private var errorMessage: String?
    @State private var savedOutcome: ShoppingSavedOutcome?

    private struct StoreSection: Identifiable {
        let id: String
        let title: String
        let lines: [PurchaseLine]
        let totalCents: Int
    }

    private struct PurchaseLine: Identifiable {
        let id: String
        let ingredientName: String
        let brandName: String
        let packages: Int
        let packagePriceCents: Int
        var totalCents: Int { packages * packagePriceCents }
    }

    private var storeSections: [StoreSection] {
        var buckets: [String: (title: String, lines: [PurchaseLine])] = [:]

        for purchase in model.purchases.values {
            let ingredientName = model.ingredientName(for: purchase.ingredientId)
            let brandName = model.brandName(for: purchase)

            let supplierId: String?
            if let nb = purchase.newBrand {
                supplierId = nb.supplierId
            } else if let pid = purchase.presentationId,
                      let pres = model.store.data.presentations.first(where: { $0.id == pid }) {
                supplierId = pres.supplierId
            } else {
                supplierId = nil
            }

            let supplierName: String? = supplierId.flatMap { sid in
                model.store.data.suppliers.first(where: { $0.id == sid && $0.isActive })?.name
            }

            let key = supplierId ?? "__none__"
            let title = supplierName ?? String(localized: "Sin tienda")
            let line = PurchaseLine(
                id: purchase.ingredientId,
                ingredientName: ingredientName,
                brandName: brandName,
                packages: purchase.packages,
                packagePriceCents: purchase.packagePriceCents
            )

            if buckets[key] == nil {
                buckets[key] = (title: title, lines: [line])
            } else {
                buckets[key]?.lines.append(line)
            }
        }

        return buckets.map { key, value in
            let sortedLines = value.lines.sorted {
                $0.ingredientName.localizedStandardCompare($1.ingredientName) == .orderedAscending
            }
            let total = sortedLines.reduce(0) { $0 + $1.totalCents }
            return StoreSection(id: key, title: value.title, lines: sortedLines, totalCents: total)
        }
        .sorted { a, b in
            if (a.id == "__none__") != (b.id == "__none__") {
                return a.id != "__none__"
            }
            return a.title.localizedStandardCompare(b.title) == .orderedAscending
        }
    }

    private var grandTotalCents: Int {
        storeSections.reduce(0) { $0 + $1.totalCents }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.section) {
                    ForEach(storeSections) { section in
                        storeSectionView(section)
                    }

                    totalAndDateSection

                    Text("Al guardar: se suma a tu inventario, se guardan los precios nuevos y se registra un gasto por tienda en Finanzas.")
                        .font(.subheadline)
                        .foregroundStyle(.inkMuted)
                        .fixedSize(horizontal: false, vertical: true)

                    if let errorMessage {
                        Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.warningText)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(Spacing.md)
                            .background(.warningSoft, in: .rect(cornerRadius: Radius.control))
                    }

                    Button("Guardar compra") {
                        saveTrip()
                    }
                    .buttonStyle(.kitchenPrimary)
                    .disabled(model.purchases.isEmpty || model.isTripCompleted)
                }
                .padding(.horizontal, Spacing.xl)
                .padding(.top, Spacing.md)
                .padding(.bottom, Spacing.xxl)
            }
            .background(.canvasBackground)
            .navigationTitle("Resumen de la compra")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .foregroundStyle(.tint)
                }
            }
            .navigationDestination(item: $savedOutcome) { outcome in
                ShoppingResultView(
                    result: outcome.result,
                    costChanges: outcome.costChanges
                ) {
                    dismiss()
                    onFinishFlow()
                }
            }
        }
    }

    // MARK: - Subvistas

    private func storeSectionView(_ section: StoreSection) -> some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(section.title)
                            .sectionTitleStyle()
                        Text(Money.format(cents: section.totalCents))
                            .font(.headline.weight(.heavy))
                            .monospacedDigit()
                            .foregroundStyle(.inkMuted)
                    }
                } else {
                    HStack(alignment: .firstTextBaseline) {
                        Text(section.title)
                            .sectionTitleStyle()
                        Spacer()
                        Text(Money.format(cents: section.totalCents))
                            .font(.headline.weight(.heavy))
                            .monospacedDigit()
                            .foregroundStyle(.inkMuted)
                    }
                }
            }

            RowGroup {
                ForEach(section.lines) { line in
                    lineRow(line)
                }
            }
        }
    }

    @ViewBuilder
    private func lineRow(_ line: PurchaseLine) -> some View {
        let subtitle = "\(line.packages) × \(line.brandName) · \(Money.format(cents: line.packagePriceCents))"
        let amount = Money.format(cents: line.totalCents)

        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(line.ingredientName)
                        .font(.headline)
                        .foregroundStyle(.inkPrimary)
                    Text(subtitle)
                        .font(.subheadline)
                        .monospacedDigit()
                        .foregroundStyle(.inkMuted)
                    Text(amount)
                        .font(.body.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(.inkPrimary)
                }
            } else {
                HStack(alignment: .center, spacing: Spacing.md) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(line.ingredientName)
                            .font(.headline)
                            .foregroundStyle(.inkPrimary)
                        Text(subtitle)
                            .font(.subheadline)
                            .monospacedDigit()
                            .foregroundStyle(.inkMuted)
                    }
                    Spacer()
                    Text(amount)
                        .font(.body.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(.inkPrimary)
                }
            }
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.vertical, Spacing.md)
    }

    private var totalAndDateSection: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        Text("Total general")
                            .font(.headline.weight(.bold))
                            .foregroundStyle(.inkPrimary)
                        Text(Money.format(cents: grandTotalCents))
                            .font(.title2.weight(.heavy))
                            .monospacedDigit()
                            .foregroundStyle(.inkPrimary)
                    }
                } else {
                    HStack(alignment: .firstTextBaseline) {
                        Text("Total general")
                            .font(.headline.weight(.bold))
                            .foregroundStyle(.inkPrimary)
                        Spacer()
                        Text(Money.format(cents: grandTotalCents))
                            .font(.title2.weight(.heavy))
                            .monospacedDigit()
                            .foregroundStyle(.inkPrimary)
                    }
                }
            }
            .softCard()

            RowGroup {
                DatePicker(
                    "¿Cuándo compraste?",
                    selection: $spentAt,
                    displayedComponents: [.date, .hourAndMinute]
                )
                .font(.body.weight(.semibold))
                .foregroundStyle(.inkPrimary)
                .padding(.horizontal, Spacing.lg)
                .padding(.vertical, Spacing.md)
            }
        }
    }

    // MARK: - Guardar

    private func saveTrip() {
        guard !model.isTripCompleted else { return }
        errorMessage = nil
        let previous = model.store.data

        do {
            let result = try model.store.mutate { data, ctx in
                try data.completeShoppingTrip(
                    purchases: Array(model.purchases.values),
                    spentAt: spentAt,
                    ctx: ctx
                )
            }
            let costChanges = model.store.data.recipeCostChanges(comparedTo: previous, now: Date())
            model.markTripCompleted()
            DraftStore.shared.discard(.new(.shopping))
            Haptics.success()
            savedOutcome = ShoppingSavedOutcome(result: result, costChanges: costChanges)
        } catch let domainError as DomainError {
            Haptics.error()
            errorMessage = domainError.detail
        } catch {
            Haptics.error()
            errorMessage = error.localizedDescription
        }
    }
}

// MARK: - Previews

#if DEBUG
private func makeShoppingSummaryPreviewModel(multipleStores: Bool) -> ShoppingModel {
    let store = LocalStore.preview()
    let model = ShoppingModel(store: store, restoreDraft: false)
    model.savePurchase(
        ShoppingPurchaseDraft(
            ingredientId: "ing-harina",
            presentationId: "pres-selecta",
            packages: 1,
            packagePriceCents: 2600
        )
    )
    if multipleStores {
        model.savePurchase(
            ShoppingPurchaseDraft(
                ingredientId: "ing-huevo",
                presentationId: "pres-sanjuan",
                packages: 1,
                packagePriceCents: 10500
            )
        )
    }
    return model
}

#Preview("Claro") {
    ShoppingSummarySheet(model: makeShoppingSummaryPreviewModel(multipleStores: true)) {}
}

#Preview("Letra AX3") {
    ShoppingSummarySheet(model: makeShoppingSummaryPreviewModel(multipleStores: false)) {}
        .dynamicTypeSize(.accessibility3)
}
#endif
