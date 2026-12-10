import SwiftUI
import KitchenDomain

/// Hoja para confirmar marca, paquetes y precio real al palomear un ingrediente.
struct PurchaseEntrySheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let item: ShoppingItem
    let model: ShoppingModel

    private enum BrandChoice: Hashable {
        case presentation(String)
        case newBrand
    }

    private struct BrandOptionRow: Identifiable, Hashable {
        let id: String
        let choice: BrandChoice
        let title: String
        let latestPriceCents: Int?
        let suggestedPackages: Int
    }

    @State private var selectedChoice: BrandChoice = .newBrand
    @State private var packages: Int = 1
    @State private var priceText: String = ""

    // Campos de "Otra marca…"
    @State private var newBrandName: String = ""
    @State private var selectedSupplierId: String? = nil
    @State private var packageQtyText: String = ""
    @State private var selectedPackageUnitId: String = ""

    @State private var didInitialize = false

    init(item: ShoppingItem, model: ShoppingModel) {
        self.item = item
        self.model = model
    }

    private var brandOptions: [BrandOptionRow] {
        let allPresentations = (try? model.store.data.presentations(forIngredient: item.id)) ?? []
        let presentationsById = Dictionary(uniqueKeysWithValues: allPresentations.map { ($0.id, $0) })
        var rows: [BrandOptionRow] = []
        var seenIds = Set<String>()

        // 1. Opciones con precio (la sugerida viene primero)
        for option in item.options {
            let pid = option.price.presentationId
            seenIds.insert(pid)
            let pkgDesc: String
            if let pres = presentationsById[pid] {
                pkgDesc = packageText(for: pres)
            } else {
                pkgDesc = "\(Quantity.format(option.price.packageQuantity)) \(item.baseUnit.symbol)"
            }
            let title: String
            if let sup = option.price.supplierName, !sup.isEmpty {
                title = "\(option.price.brand) · \(sup) (\(pkgDesc))"
            } else {
                title = "\(option.price.brand) (\(pkgDesc))"
            }
            rows.append(BrandOptionRow(
                id: pid,
                choice: .presentation(pid),
                title: title,
                latestPriceCents: option.price.priceCents,
                suggestedPackages: min(99, max(1, option.packages))
            ))
        }

        // 2. Marcas activas restantes del ingrediente sin precio
        for pres in allPresentations where !seenIds.contains(pres.id) {
            seenIds.insert(pres.id)
            let pkgDesc = packageText(for: pres)
            let title: String
            if let sup = pres.supplierName, !sup.isEmpty {
                title = "\(pres.brand) · \(sup) (\(pkgDesc))"
            } else {
                title = "\(pres.brand) (\(pkgDesc))"
            }
            rows.append(BrandOptionRow(
                id: pres.id,
                choice: .presentation(pres.id),
                title: title,
                latestPriceCents: pres.latestPriceCents,
                suggestedPackages: 1
            ))
        }

        return rows
    }

    private var compatibleUnits: [KitchenUnit] {
        let allUnits = model.store.data.availableKitchenUnits()
        let ingredient = model.store.data.ingredients.first(where: { $0.id == item.id && $0.isActive })
        let convIds = Set(ingredient?.conversions.map(\.unitId) ?? [])
        let compatible = allUnits.filter { $0.baseUnit == item.baseUnit || convIds.contains($0.id) }

        let primaryAbbrs: [String] = switch item.baseUnit {
        case .g: ["g", "kg", "tz", "cda", "cdta"]
        case .ml: ["ml", "l", "tz", "cda", "cdta"]
        case .pz: ["pz", "doc"]
        }

        var ordered: [KitchenUnit] = []
        var seen = Set<String>()
        for abbr in primaryAbbrs {
            if let match = compatible.first(where: { $0.abbreviation == abbr && !seen.contains($0.id) }) {
                seen.insert(match.id)
                ordered.append(match)
            }
        }
        for unit in compatible where !seen.contains(unit.id) {
            seen.insert(unit.id)
            ordered.append(unit)
        }
        return ordered
    }

    private var defaultUnitId: String {
        let targetAbbr = item.baseUnit.rawValue
        return compatibleUnits.first(where: { $0.abbreviation == targetAbbr })?.id
            ?? compatibleUnits.first?.id
            ?? SystemUnits.id(forAbbreviation: targetAbbr)
    }

    private var parsedPriceCents: Int? {
        RecordPriceModel.parsePriceCents(priceText)
    }

    private var previousPriceCents: Int? {
        guard case .presentation(let pid) = selectedChoice else { return nil }
        return brandOptions.first(where: { $0.id == pid })?.latestPriceCents
    }

    private var canSave: Bool {
        // Precio mayor que cero: un "0" por error dejaría en $0 el costo de las recetas con esa marca.
        guard let price = parsedPriceCents, price > 0, packages >= 1 && packages <= 99 else { return false }
        if case .newBrand = selectedChoice {
            let trimmedBrand = newBrandName.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmedBrand.isEmpty,
                  Quantity.parse(packageQtyText) != nil,
                  !selectedPackageUnitId.isEmpty else {
                return false
            }
        }
        return true
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.section) {
                    brandSection

                    if case .newBrand = selectedChoice {
                        newBrandSection
                    }

                    packagesSection
                    priceSection
                    totalSection

                    Button("Al carrito") {
                        addToCart()
                    }
                    .buttonStyle(.kitchenPrimary)
                    .disabled(!canSave)
                }
                .padding(.horizontal, Spacing.xl)
                .padding(.top, Spacing.md)
                .padding(.bottom, Spacing.xxl)
            }
            .keyboardDismissable()
            .background(.canvasBackground)
            .navigationTitle(item.ingredientName)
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
            .onAppear {
                if !didInitialize {
                    loadInitialState()
                    didInitialize = true
                }
            }
        }
    }

    // MARK: - Secciones

    private var brandSection: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text("Marca")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.inkPrimary)

            Picker("Marca", selection: Binding(
                get: { selectedChoice },
                set: { newValue in
                    selectBrandChoice(newValue)
                }
            )) {
                ForEach(brandOptions) { option in
                    Text(option.title).tag(option.choice)
                }
                Text("Otra marca…").tag(BrandChoice.newBrand)
            }
            .pickerStyle(.menu)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.sm)
            .background(.surfaceCard, in: .rect(cornerRadius: Radius.card))
            .overlay {
                RoundedRectangle(cornerRadius: Radius.card)
                    .strokeBorder(.borderLine, lineWidth: 1)
            }
        }
    }

    private var newBrandSection: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            KitchenTextField(
                label: String(localized: "Marca"),
                text: $newBrandName,
                capitalization: .words
            )

            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text("Tienda")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.inkPrimary)

                Picker("Tienda", selection: $selectedSupplierId) {
                    Text("Sin tienda").tag(String?.none)
                    ForEach(model.store.data.activeSuppliers()) { supplier in
                        Text(supplier.name).tag(String?.some(supplier.id))
                    }
                }
                .pickerStyle(.menu)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Spacing.md)
                .padding(.vertical, Spacing.sm)
                .background(.surfaceCard, in: .rect(cornerRadius: Radius.card))
                .overlay {
                    RoundedRectangle(cornerRadius: Radius.card)
                        .strokeBorder(.borderLine, lineWidth: 1)
                }

                Text("¿Tienda nueva? Agrégala en Catálogo → Tiendas.")
                    .font(.footnote)
                    .foregroundStyle(.inkMuted)
                    .padding(.horizontal, Spacing.xs)
            }

            VStack(alignment: .leading, spacing: Spacing.sm) {
                Text("Tamaño del paquete")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.inkPrimary)

                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: Spacing.sm) {
                        packageQuantityField
                        packageUnitPicker
                    }
                } else {
                    HStack(spacing: Spacing.sm) {
                        packageQuantityField
                        packageUnitPicker
                    }
                }
            }
        }
    }

    private var packageQuantityField: some View {
        TextField("Cantidad", text: $packageQtyText)
            .keyboardType(.decimalPad)
            .font(.body.weight(.semibold).monospacedDigit())
            .foregroundStyle(.inkPrimary)
            .padding(.horizontal, 18)
            .frame(minHeight: 52)
            .background(.surfaceInput, in: .rect(cornerRadius: Radius.card))
            .overlay {
                RoundedRectangle(cornerRadius: Radius.card)
                    .strokeBorder(.borderInput, lineWidth: 1.5)
            }
            .accessibilityLabel("Cantidad del paquete")
    }

    private var packageUnitPicker: some View {
        Picker("Unidad del paquete", selection: $selectedPackageUnitId) {
            ForEach(compatibleUnits) { unit in
                Text(unit.displayAbbreviation).tag(unit.id)
            }
        }
        .pickerStyle(.menu)
        .padding(.horizontal, Spacing.md)
        .frame(minHeight: 52)
        .background(.surfaceCard, in: .rect(cornerRadius: Radius.card))
        .overlay {
            RoundedRectangle(cornerRadius: Radius.card)
                .strokeBorder(.borderLine, lineWidth: 1)
        }
    }

    private var packagesSection: some View {
        Stepper(value: $packages, in: 1...99) {
            HStack {
                Text("Paquetes")
                    .font(.body.weight(.bold))
                    .foregroundStyle(.inkPrimary)
                Spacer()
                Text("\(packages)")
                    .font(.title3.weight(.heavy))
                    .monospacedDigit()
                    .foregroundStyle(.inkPrimary)
            }
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.vertical, Spacing.md)
        .background(.surfaceCard, in: .rect(cornerRadius: Radius.card))
        .overlay {
            RoundedRectangle(cornerRadius: Radius.card)
                .strokeBorder(.borderLine, lineWidth: 1)
        }
    }

    private var priceSection: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            KitchenTextField(
                label: String(localized: "Precio de un paquete"),
                text: $priceText,
                keyboard: .decimalPad
            )

            if let prev = previousPriceCents,
               let current = parsedPriceCents,
               current != prev {
                let diff = current - prev
                let sign = diff > 0 ? "+" : "-"
                Text("Antes: \(Money.format(cents: prev)) (\(sign)\(Money.format(cents: abs(diff))))")
                    .font(.footnote.weight(.medium))
                    .monospacedDigit()
                    .foregroundStyle(diff > 0 ? .warningText : .successText)
                    .padding(.horizontal, Spacing.xs)
            }
        }
    }

    @ViewBuilder
    private var totalSection: some View {
        let totalCents = (parsedPriceCents ?? 0) * packages
        let formatted = parsedPriceCents != nil ? Money.format(cents: totalCents) : "—"

        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text("Total:")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.inkMuted)
                    Text(formatted)
                        .font(.title.weight(.heavy))
                        .monospacedDigit()
                        .foregroundStyle(.inkPrimary)
                }
            } else {
                HStack(alignment: .firstTextBaseline) {
                    Text("Total:")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.inkMuted)
                    Spacer()
                    Text(formatted)
                        .font(.title.weight(.heavy))
                        .monospacedDigit()
                        .foregroundStyle(.inkPrimary)
                }
            }
        }
        .padding(.vertical, Spacing.xs)
    }

    // MARK: - Lógica

    private func loadInitialState() {
        selectedPackageUnitId = defaultUnitId

        if let existing = model.purchases[item.id] {
            packages = min(99, max(1, existing.packages))
            priceText = formatCentsForInput(existing.packagePriceCents)

            if let pid = existing.presentationId,
               brandOptions.contains(where: { $0.id == pid }) {
                selectedChoice = .presentation(pid)
            } else if let nb = existing.newBrand {
                selectedChoice = .newBrand
                newBrandName = nb.brand
                selectedSupplierId = nb.supplierId
                packageQtyText = nb.packageQuantity
                if let unitId = nb.packageUnitId,
                   compatibleUnits.contains(where: { $0.id == unitId }) {
                    selectedPackageUnitId = unitId
                }
            } else if let first = brandOptions.first {
                selectedChoice = first.choice
            } else {
                selectedChoice = .newBrand
            }
            return
        }

        if let first = brandOptions.first {
            selectedChoice = first.choice
            packages = first.suggestedPackages
            if let cents = first.latestPriceCents {
                priceText = formatCentsForInput(cents)
            } else {
                priceText = ""
            }
        } else {
            selectedChoice = .newBrand
            packages = 1
            priceText = ""
        }
    }

    private func selectBrandChoice(_ choice: BrandChoice) {
        selectedChoice = choice
        switch choice {
        case .presentation(let pid):
            if let option = brandOptions.first(where: { $0.id == pid }) {
                packages = option.suggestedPackages
                if let cents = option.latestPriceCents {
                    priceText = formatCentsForInput(cents)
                } else {
                    priceText = ""
                }
            }
        case .newBrand:
            packages = 1
            priceText = ""
            if selectedPackageUnitId.isEmpty {
                selectedPackageUnitId = defaultUnitId
            }
        }
    }

    private func addToCart() {
        guard let priceCents = parsedPriceCents else { return }

        let draft: ShoppingPurchaseDraft
        switch selectedChoice {
        case .presentation(let pid):
            draft = ShoppingPurchaseDraft(
                ingredientId: item.id,
                presentationId: pid,
                newBrand: nil,
                packages: packages,
                packagePriceCents: priceCents
            )
        case .newBrand:
            let trimmedBrand = newBrandName.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmedBrand.isEmpty,
                  let parsedPkgQty = Quantity.parse(packageQtyText) else {
                return
            }
            let nb = NewBrandDraft(
                brand: trimmedBrand,
                supplierId: selectedSupplierId,
                packageQuantity: parsedPkgQty,
                packageUnitId: selectedPackageUnitId.isEmpty ? nil : selectedPackageUnitId
            )
            draft = ShoppingPurchaseDraft(
                ingredientId: item.id,
                presentationId: nil,
                newBrand: nb,
                packages: packages,
                packagePriceCents: priceCents
            )
        }

        Haptics.success()
        withAnimation(Motion.animation(Motion.content, reduceMotion: reduceMotion)) {
            model.savePurchase(draft)
        }
        dismiss()
    }

    private func formatCentsForInput(_ cents: Int) -> String {
        let dec = Decimal(cents) / 100
        return NSDecimalNumber(decimal: dec).stringValue
    }
}

// MARK: - Previews

#if DEBUG
#Preview("Con marca sugerida - Claro") {
    let store = LocalStore.preview()
    let model = ShoppingModel(store: store, restoreDraft: false)
    let item = model.list.groups.flatMap(\.items).first { $0.suggested != nil }!

    PurchaseEntrySheet(item: item, model: model)
}

#Preview("Letra AX3") {
    let store = LocalStore.preview()
    let model = ShoppingModel(store: store, restoreDraft: false)
    let item = model.list.groups.flatMap(\.items).first!

    PurchaseEntrySheet(item: item, model: model)
        .dynamicTypeSize(.accessibility3)
}
#endif
