import SwiftUI
import TipKit
import KitchenDomain

/// Lista de ingredientes faltantes agrupada por tienda sugerida, con palomeo de compras reales.
struct ShoppingListView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let model: ShoppingModel
    let onFinishFlow: () -> Void

    @State private var activeItemForEntry: ShoppingItem?
    @State private var showingSummary = false
    @State private var showingResetConfirmation = false
    @State private var isCoveredExpanded = false
    /// Un solo consejo a la vez: primero la lista, luego el precio real.
    @State private var tips = TipGroup(.ordered) {
        ShoppingListTip()
        ShoppingPriceTip()
    }

    private var listHasItems: Bool {
        model.list.groups.contains { !$0.items.isEmpty }
    }

    private var orphanPurchases: [ShoppingPurchaseDraft] {
        let listedIds = Set(model.list.groups.flatMap(\.items).map(\.id))
        return model.purchases.values
            .filter { !listedIds.contains($0.ingredientId) }
            .sorted {
                model.ingredientName(for: $0.ingredientId)
                    .localizedStandardCompare(model.ingredientName(for: $1.ingredientId)) == .orderedAscending
            }
    }

    var body: some View {
        List {
            estimatedHeaderSection

            if !model.list.unresolved.isEmpty {
                unresolvedSection
            }

            if model.list.groups.isEmpty && orphanPurchases.isEmpty {
                Section {
                    if model.list.covered.isEmpty {
                        ContentUnavailableView {
                            Label("No hace falta comprar nada", systemImage: "checkmark.circle")
                        } description: {
                            Text("Los pedidos elegidos no tienen ingredientes pendientes.")
                        }
                        .listRowBackground(Color.clear)
                    } else {
                        Text("Ya tienes todo lo necesario para estos pedidos.")
                            .font(.subheadline)
                            .foregroundStyle(.inkMuted)
                            .listRowBackground(Color.surfaceCard)
                    }
                }
            } else {
                ForEach(model.list.groups) { group in
                    storeGroupSection(group)
                }
            }

            if !orphanPurchases.isEmpty {
                orphanCartSection
            }

            if !model.list.covered.isEmpty {
                coveredSection
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(.canvasBackground)
        .navigationTitle("Lo que falta")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            bottomBar
        }
        .sheet(item: $activeItemForEntry) { item in
            PurchaseEntrySheet(item: item, model: model)
        }
        .sheet(isPresented: $showingSummary) {
            ShoppingSummarySheet(model: model, onFinishFlow: onFinishFlow)
        }
        .confirmationDialog(
            "¿Empezar la compra de nuevo?",
            isPresented: $showingResetConfirmation,
            titleVisibility: .visible
        ) {
            Button("Empezar de nuevo", role: .destructive) {
                Haptics.selection()
                withAnimation(Motion.animation(Motion.content, reduceMotion: reduceMotion)) {
                    model.resetTrip()
                }
            }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text("Se quitarán las \(model.purchases.count) compras del carrito.")
        }
        .onAppear {
            ShoppingPriceTip.shoppingHasItems = listHasItems
        }
        .onChange(of: listHasItems) { _, newValue in
            ShoppingPriceTip.shoppingHasItems = newValue
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .background {
                model.saveDraftOnBackground()
            }
        }
        .onChange(of: model.store.revision) { _, _ in
            model.handleStoreRevisionChange()
        }
    }

    // MARK: - Secciones

    private var estimatedHeaderSection: some View {
        Section {
            TipView(tips.currentTip as? ShoppingListTip)
                .tipBackground(.surfaceCard)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)

            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text("Gasto estimado: \(Money.format(cents: model.list.estimatedTotalCents))")
                    .font(.title3.weight(.heavy))
                    .monospacedDigit()
                    .foregroundStyle(.inkPrimary)

                Text("Según tus últimos precios. Al palomear te pedimos el precio real.")
                    .font(.subheadline)
                    .foregroundStyle(.inkMuted)
            }
            .padding(.vertical, Spacing.xs)
            .listRowBackground(Color.accentSoft)

            TipView(tips.currentTip as? ShoppingPriceTip)
                .tipBackground(.surfaceCard)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
        }
    }

    private var unresolvedSection: some View {
        Section {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                Label("No pudimos calcular algunas cosas", systemImage: "exclamationmark.triangle.fill")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.warningText)

                ForEach(model.list.unresolved) { issue in
                    Text("\(issue.recipeName) · \(issue.itemName): \(issue.reason)")
                        .font(.subheadline)
                        .foregroundStyle(.inkPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.vertical, Spacing.xs)
            .listRowBackground(Color.warningSoft)
        }
    }

    private func storeGroupSection(_ group: ShoppingStoreGroup) -> some View {
        Section {
            ForEach(group.items) { item in
                shoppingItemRow(item, isNoPriceGroup: group.id == "no-price")
            }
        } header: {
            groupHeader(group)
        }
    }

    @ViewBuilder
    private func groupHeader(_ group: ShoppingStoreGroup) -> some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 2) {
                Text(group.title)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.inkPrimary)
                if group.id != "no-price" {
                    Text(Money.format(cents: group.estimatedTotalCents))
                        .font(.subheadline.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(.inkMuted)
                }
            }
            .textCase(nil)
        } else {
            HStack {
                Text(group.title)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.inkPrimary)
                Spacer()
                if group.id != "no-price" {
                    Text(Money.format(cents: group.estimatedTotalCents))
                        .font(.subheadline.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(.inkMuted)
                }
            }
            .textCase(nil)
        }
    }

    private func shoppingItemRow(_ item: ShoppingItem, isNoPriceGroup: Bool) -> some View {
        let purchase = model.purchases[item.id]
        let isChecked = purchase != nil

        return Button {
            Haptics.selection()
            activeItemForEntry = item
        } label: {
            HStack(alignment: .top, spacing: Spacing.md) {
                Image(systemName: isChecked ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isChecked ? Color.successText : Color.inkMuted)
                    .padding(.top, 2)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(item.ingredientName)
                        .font(.headline)
                        .foregroundStyle(isChecked ? .inkMuted : .inkPrimary)
                        .multilineTextAlignment(.leading)

                    if let purchase {
                        Text(capturedSummary(for: purchase))
                            .font(.subheadline)
                            .monospacedDigit()
                            .foregroundStyle(.inkMuted)
                            .multilineTextAlignment(.leading)
                    } else {
                        Text(missingDescription(for: item))
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.inkPrimary)
                            .multilineTextAlignment(.leading)

                        if !item.recipeNames.isEmpty {
                            Text("Para: \(item.recipeNames.joined(separator: ", "))")
                                .font(.footnote)
                                .foregroundStyle(.inkMuted)
                                .multilineTextAlignment(.leading)
                        }

                        if let suggested = item.suggested {
                            suggestionBlock(for: item, suggested: suggested)
                        } else if isNoPriceGroup {
                            Text("Aún no tienes precio. Al comprarlo lo guardamos.")
                                .font(.footnote)
                                .foregroundStyle(.inkMuted)
                                .multilineTextAlignment(.leading)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, Spacing.xs)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .listRowBackground(Color.surfaceCard)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(rowAccessibilityLabel(for: item, purchase: purchase))
        .accessibilityAction(named: isChecked ? String(localized: "Editar compra") : String(localized: "Palomear compra")) {
            Haptics.selection()
            activeItemForEntry = item
        }
        .accessibilityAction(named: "Quitar del carrito") {
            guard isChecked else { return }
            Haptics.selection()
            withAnimation(Motion.animation(Motion.content, reduceMotion: reduceMotion)) {
                model.removePurchase(ingredientId: item.id)
            }
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            if isChecked {
                Button(role: .destructive) {
                    Haptics.selection()
                    withAnimation(Motion.animation(Motion.content, reduceMotion: reduceMotion)) {
                        model.removePurchase(ingredientId: item.id)
                    }
                } label: {
                    Label("Quitar del carrito", systemImage: "trash")
                }
            }
        }
    }

    @ViewBuilder
    private func suggestionBlock(for item: ShoppingItem, suggested: PurchaseOption) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            let suggestionLine = "\(suggested.packages) × \(suggested.price.brand) \(Quantity.format(suggested.coveredQuantity)) \(item.baseUnit.symbol) · \(Money.format(cents: suggested.totalCents))"

            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(suggestionLine)
                        .font(.subheadline)
                        .monospacedDigit()
                        .foregroundStyle(.inkSecondary)
                    if suggested.price.isStale {
                        Chip(String(localized: "Precio viejo"), tone: .warning)
                    }
                }
            } else {
                HStack(alignment: .center, spacing: Spacing.sm) {
                    Text(suggestionLine)
                        .font(.subheadline)
                        .monospacedDigit()
                        .foregroundStyle(.inkSecondary)
                    if suggested.price.isStale {
                        Chip(String(localized: "Precio viejo"), tone: .warning)
                    }
                }
            }

            if let cheapestId = item.cheapestPerUnitId,
               cheapestId != suggested.id,
               let cheapestOption = item.options.first(where: { $0.id == cheapestId }),
               let perUnitText = Money.formatPerUnit(
                   costPerBaseUnit: cheapestOption.price.pricePerBaseUnit,
                   baseUnit: item.baseUnit
               ) {
                Label {
                    Text(cheapestCallout(option: cheapestOption, perUnitText: perUnitText, baseUnit: item.baseUnit))
                        .font(.footnote)
                        .foregroundStyle(.accentTextDeep)
                        .multilineTextAlignment(.leading)
                } icon: {
                    Image(systemName: "tag")
                        .font(.footnote)
                        .foregroundStyle(.tint)
                }
            }
        }
    }

    private var orphanCartSection: some View {
        Section {
            ForEach(orphanPurchases, id: \.ingredientId) { purchase in
                Button {
                    if let fallback = model.fallbackShoppingItem(for: purchase) {
                        Haptics.selection()
                        activeItemForEntry = fallback
                    }
                } label: {
                    HStack(alignment: .top, spacing: Spacing.md) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.title3)
                            .foregroundStyle(.successText)
                            .padding(.top, 2)
                            .accessibilityHidden(true)

                        VStack(alignment: .leading, spacing: Spacing.xs) {
                            Text(model.ingredientName(for: purchase.ingredientId))
                                .font(.headline)
                                .foregroundStyle(.inkMuted)
                            Text(capturedSummary(for: purchase))
                                .font(.subheadline)
                                .monospacedDigit()
                                .foregroundStyle(.inkMuted)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.vertical, Spacing.xs)
                }
                .buttonStyle(.plain)
                .listRowBackground(Color.surfaceCard)
                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                    Button(role: .destructive) {
                        Haptics.selection()
                        withAnimation(Motion.animation(Motion.content, reduceMotion: reduceMotion)) {
                            model.removePurchase(ingredientId: purchase.ingredientId)
                        }
                    } label: {
                        Label("Quitar del carrito", systemImage: "trash")
                    }
                }
            }
        } header: {
            Text("En el carrito")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.inkPrimary)
                .textCase(nil)
        }
    }

    private var coveredSection: some View {
        Section {
            DisclosureGroup(isExpanded: $isCoveredExpanded) {
                ForEach(model.list.covered) { need in
                    let onHand = model.store.data.stockOnHand(ingredientId: need.id)
                    let neededStr = "\(Quantity.format(need.gross)) \(need.baseUnit.symbol)"
                    let haveStr = "\(Quantity.format(Qty.text(onHand))) \(need.baseUnit.symbol)"
                    Text("\(need.ingredientName): necesitas \(neededStr), tienes \(haveStr)")
                        .font(.subheadline)
                        .foregroundStyle(.inkSecondary)
                        .listRowBackground(Color.surfaceCard)
                }
            } label: {
                Text("Ya lo tienes (\(model.list.covered.count))")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.inkPrimary)
            }
            .listRowBackground(Color.surfaceCard)
        }
    }

    private var bottomBar: some View {
        let count = model.purchases.count
        let finishLabel = String(localized: "Terminar compra (\(count))")

        return VStack(spacing: 0) {
            Divider()
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(spacing: Spacing.sm) {
                        Button(finishLabel) {
                            showingSummary = true
                        }
                        .buttonStyle(.kitchenPrimary)
                        .disabled(count == 0)

                        Button("Empezar de nuevo") {
                            showingResetConfirmation = true
                        }
                        .buttonStyle(.kitchenSecondary)
                    }
                } else {
                    HStack(spacing: Spacing.md) {
                        Button("Empezar de nuevo") {
                            showingResetConfirmation = true
                        }
                        .buttonStyle(.kitchenSecondary)

                        Button(finishLabel) {
                            showingSummary = true
                        }
                        .buttonStyle(.kitchenPrimary)
                        .disabled(count == 0)
                    }
                }
            }
            .padding(.horizontal, Spacing.xl)
            .padding(.vertical, Spacing.md)
        }
        .background(.canvasBackground)
    }

    // MARK: - Textos y accesibilidad

    private func missingDescription(for item: ShoppingItem) -> String {
        let amount = "\(Quantity.format(item.missing)) \(item.baseUnit.symbol)"
        if let waste = item.wastePercent {
            return String(localized: "Te faltan \(amount) (incluye \(waste)% de merma)")
        }
        return String(localized: "Te faltan \(amount)")
    }

    private func capturedSummary(for purchase: ShoppingPurchaseDraft) -> String {
        let brand = model.brandName(for: purchase)
        let total = purchase.packages * purchase.packagePriceCents
        return String(localized: "Compraste \(purchase.packages) × \(brand) a \(Money.format(cents: purchase.packagePriceCents)) = \(Money.format(cents: total))")
    }

    private func cheapestCallout(option: PurchaseOption, perUnitText: String, baseUnit: BaseUnit) -> String {
        let brandPart: String
        if let sup = option.price.supplierName, !sup.isEmpty {
            brandPart = String(localized: "\(option.price.brand) en \(sup)")
        } else {
            brandPart = option.price.brand
        }
        let leftoverText = "\(Quantity.format(option.leftover)) \(baseUnit.symbol)"
        return switch baseUnit {
        case .g: String(localized: "Más barato por kilo: \(brandPart) (\(perUnitText)), pero compras \(leftoverText) de más")
        case .ml: String(localized: "Más barato por litro: \(brandPart) (\(perUnitText)), pero compras \(leftoverText) de más")
        case .pz: String(localized: "Más barato por pieza: \(brandPart) (\(perUnitText)), pero compras \(leftoverText) de más")
        }
    }

    private func rowAccessibilityLabel(for item: ShoppingItem, purchase: ShoppingPurchaseDraft?) -> String {
        if let purchase {
            return String(localized: "\(item.ingredientName), \(capturedSummary(for: purchase)), palomeado")
        }
        let missing = missingDescription(for: item)
        if let suggested = item.suggested {
            let total = Money.format(cents: suggested.totalCents)
            return suggested.packages == 1
                ? String(localized: "\(item.ingredientName), \(missing), sugerido \(suggested.packages) paquete \(suggested.price.brand) por \(total), sin palomear")
                : String(localized: "\(item.ingredientName), \(missing), sugerido \(suggested.packages) paquetes \(suggested.price.brand) por \(total), sin palomear")
        }
        return String(localized: "\(item.ingredientName), \(missing), sin precio registrado, sin palomear")
    }
}

// MARK: - Previews

#if DEBUG
private func makeShoppingListPreviewModel(withCartItem: Bool) -> ShoppingModel {
    var data = KitchenData.previewSample
    _ = try? data.recordPurchase(ingredientId: "ing-harina", quantity: "500", unitId: "sys.g")
    _ = try? data.recordPurchase(ingredientId: "ing-huevo", quantity: "30", unitId: "sys.pz")
    let store = LocalStore.preview(data)
    let model = ShoppingModel(store: store, restoreDraft: false)
    if withCartItem {
        model.savePurchase(
            ShoppingPurchaseDraft(
                ingredientId: "ing-leche",
                presentationId: "pres-lala-leche",
                packages: 1,
                packagePriceCents: 2900
            )
        )
    }
    return model
}

#Preview("Claro") {
    NavigationStack {
        ShoppingListView(model: makeShoppingListPreviewModel(withCartItem: true)) {}
    }
}

#Preview("Letra AX3") {
    NavigationStack {
        ShoppingListView(model: makeShoppingListPreviewModel(withCartItem: false)) {}
    }
    .dynamicTypeSize(.accessibility3)
}
#endif
