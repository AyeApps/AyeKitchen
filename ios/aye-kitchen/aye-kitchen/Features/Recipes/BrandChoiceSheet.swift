import SwiftUI
import KitchenDomain

/// Hoja para elegir la marca de un ingrediente en el costo o en una versión (Bloque I10 / I17 local-first).
struct BrandChoiceSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let line: RecipeCostLine
    let isBaseVersion: Bool
    private let store: LocalStore
    let onSelectBrand: @MainActor @Sendable (String?) async throws -> Void
    let onOpenIngredient: @MainActor @Sendable () -> Void

    @State private var model: BrandChoiceModel
    @State private var isSaving: Bool = false
    @State private var savingPresentationId: String? = nil
    @State private var savingDefault: Bool = false
    @State private var actionErrorMessage: String? = nil
    @State private var showingAddBrandSheet: Bool = false
    @State private var highlightedPresentationId: String? = nil
    @State private var highlightFadeTask: Task<Void, Never>? = nil

    init(
        line: RecipeCostLine,
        isBaseVersion: Bool,
        store: LocalStore = .shared,
        onSelectBrand: @escaping @MainActor @Sendable (String?) async throws -> Void,
        onOpenIngredient: @escaping @MainActor @Sendable () -> Void
    ) {
        self.line = line
        self.isBaseVersion = isBaseVersion
        self.store = store
        self.onSelectBrand = onSelectBrand
        self.onOpenIngredient = onOpenIngredient
        _model = State(
            initialValue: BrandChoiceModel(
                ingredientId: line.refId,
                store: store
            )
        )
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.section) {
                    if isBaseVersion {
                        baseVersionWarning
                    }

                    if let error = actionErrorMessage {
                        HStack(alignment: .top, spacing: Spacing.sm) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.warningText)
                                .accessibilityHidden(true)
                            Text(error)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.warningText)
                        }
                        .padding(Spacing.md)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(.warningSoft, in: .rect(cornerRadius: Radius.control))
                    }

                    if model.presentations.isEmpty {
                        emptyStateView
                    } else {
                        VStack(alignment: .leading, spacing: Spacing.md) {
                            brandsList
                            addBrandButton(title: String(localized: "Agregar otra marca"))
                        }
                    }

                    footerLink
                }
                .padding(Spacing.xl)
            }
            .background(.canvasBackground)
            .navigationTitle(line.refName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .foregroundStyle(.tint)
                    .disabled(isSaving)
                }
            }
            .sheet(isPresented: $showingAddBrandSheet) {
                BrandFormView(
                    mode: .create(ingredientId: line.refId),
                    store: store,
                    onSave: { newPresentation in
                        highlightNewBrand(id: newPresentation.id)
                    }
                )
            }
            .onDisappear {
                highlightFadeTask?.cancel()
            }
        }
    }

    // MARK: - Subvistas

    private var baseVersionWarning: some View {
        HStack(alignment: .top, spacing: Spacing.sm) {
            Image(systemName: "info.circle.fill")
                .foregroundStyle(.tint)
                .accessibilityHidden(true)
            Text("Esto cambia la marca de la receta.")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.inkPrimary)
        }
        .padding(Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.accentSoft, in: .rect(cornerRadius: Radius.control))
    }

    private var emptyStateView: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text("Todavía no tiene marcas.")
                .font(.body)
                .foregroundStyle(.inkMuted)

            addBrandButton(title: String(localized: "Agregar marca"))
        }
        .padding(.vertical, Spacing.md)
    }

    private func addBrandButton(title: String) -> some View {
        Button {
            showingAddBrandSheet = true
        } label: {
            HStack(spacing: Spacing.xs) {
                Image(systemName: "plus.circle.fill")
                Text(title)
            }
            .font(.body.weight(.semibold))
            .foregroundStyle(Color.accentColor)
        }
        .disabled(isSaving)
    }

    private var brandsList: some View {
        RowGroup {
            firstChoiceRow

            ForEach(model.presentations) { presentation in
                presentationRow(presentation)
            }
        }
    }

    private var isFirstRowSelected: Bool {
        if isBaseVersion {
            return line.brandSource != .recipe
        } else {
            return line.brandSource != .version
        }
    }

    private var firstRowTitle: String {
        isBaseVersion ? String(localized: "La que usamos por defecto") : String(localized: "Como en la base")
    }

    private var firstRowSubtitle: String {
        isBaseVersion ? String(localized: "Usa la marca vigente del ingrediente") : String(localized: "Usa la marca que tiene la receta")
    }

    private var firstChoiceRow: some View {
        Button {
            select(presentationId: nil)
        } label: {
            HStack(spacing: Spacing.md) {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(firstRowTitle)
                        .font(.body.weight(.bold))
                        .foregroundStyle(.inkPrimary)

                    Text(firstRowSubtitle)
                        .font(.subheadline)
                        .foregroundStyle(.inkMuted)
                }

                Spacer()

                if savingDefault {
                    ProgressView()
                        .tint(Color.accentColor)
                } else if isFirstRowSelected {
                    Image(systemName: "checkmark")
                        .font(.headline.weight(.heavy))
                        .foregroundStyle(.tint)
                        .accessibilityLabel("Marca seleccionada")
                }
            }
            .padding(Spacing.lg)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isSaving)
    }

    private func isPresentationSelected(_ p: CatalogPresentation) -> Bool {
        if isBaseVersion {
            return line.brandSource == .recipe && line.presentationId == p.id
        } else {
            return line.brandSource == .version && line.presentationId == p.id
        }
    }

    private func presentationRow(_ p: CatalogPresentation) -> some View {
        let isSelected = isPresentationSelected(p)
        let isHighlighted = highlightedPresentationId == p.id

        return Button {
            select(presentationId: p.id)
        } label: {
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        rowTitle(p)
                        rowSubtitle(p)
                        if isSaving && savingPresentationId == p.id {
                            ProgressView()
                                .tint(Color.accentColor)
                        } else if isSelected {
                            HStack(spacing: Spacing.xs) {
                                Image(systemName: "checkmark")
                                    .font(.headline.weight(.heavy))
                                    .foregroundStyle(.tint)
                                Text("Seleccionada")
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(.tint)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    HStack(spacing: Spacing.md) {
                        VStack(alignment: .leading, spacing: Spacing.xs) {
                            rowTitle(p)
                            rowSubtitle(p)
                        }

                        Spacer()

                        if isSaving && savingPresentationId == p.id {
                            ProgressView()
                                .tint(Color.accentColor)
                        } else if isSelected {
                            Image(systemName: "checkmark")
                                .font(.headline.weight(.heavy))
                                .foregroundStyle(.tint)
                                .accessibilityLabel("Marca seleccionada")
                        }
                    }
                }
            }
            .padding(Spacing.lg)
            .background(Color.accentSoft.opacity(isHighlighted ? 1 : 0))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isSaving)
    }

    private func rowTitle(_ p: CatalogPresentation) -> some View {
        let brandStoreText: String = {
            if let supplier = p.supplierName, !supplier.isEmpty {
                return "\(p.brand) · \(supplier)"
            }
            return p.brand
        }()

        return Text(brandStoreText)
            .font(.body.weight(.bold))
            .foregroundStyle(.inkPrimary)
    }

    private func rowSubtitle(_ p: CatalogPresentation) -> some View {
        let pkgStr = packageText(for: p)
        let packageSummary: String = {
            if let cents = p.latestPriceCents {
                return String(localized: "\(Money.format(cents: cents)) por \(pkgStr)")
            } else {
                return String(localized: "Sin precio registrado por \(pkgStr)")
            }
        }()

        let perUnitText: String? = {
            guard let costPerBase = p.costPerBaseUnit else { return nil }
            return Money.formatPerUnit(costPerBaseUnit: costPerBase, baseUnit: p.baseUnit)
        }()

        let fullSubtitle: String = {
            if let perUnitText {
                return "\(packageSummary) · \(perUnitText)"
            }
            return packageSummary
        }()

        return Text(fullSubtitle)
            .font(.subheadline)
            .foregroundStyle(.inkMuted)
    }

    private var footerLink: some View {
        Button {
            dismiss()
            onOpenIngredient()
        } label: {
            Text("Ver marcas del ingrediente")
                .font(.body.weight(.bold))
                .foregroundStyle(.tint)
        }
        .padding(.top, Spacing.xs)
    }

    // MARK: - Acciones

    private func highlightNewBrand(id: String) {
        highlightFadeTask?.cancel()
        highlightedPresentationId = id
        highlightFadeTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(1200))
            guard !Task.isCancelled else { return }
            withAnimation(Motion.animation(Motion.content, reduceMotion: reduceMotion)) {
                highlightedPresentationId = nil
            }
        }
    }

    private func select(presentationId: String?) {
        guard !isSaving else { return }
        highlightFadeTask?.cancel()
        isSaving = true
        actionErrorMessage = nil
        if let presentationId {
            savingPresentationId = presentationId
            savingDefault = false
        } else {
            savingPresentationId = nil
            savingDefault = true
        }

        Task {
            do {
                try await onSelectBrand(presentationId)
                dismiss()
            } catch {
                actionErrorMessage = error.localizedDescription
                isSaving = false
                savingPresentationId = nil
                savingDefault = false
            }
        }
    }
}

#if DEBUG
#Preview("Elegir marca — En Versión (Como en la base)") {
    let previewStore = LocalStore.preview()
    let mockLine = RecipeCostLine(
        kind: .ingredient,
        refId: "ing-harina",
        refName: "Harina de trigo",
        quantity: "300",
        unitName: "g",
        quantityInBase: "300",
        baseUnit: .g,
        presentationId: "pres-selecta",
        presentationLabel: "Selecta · Walmart · 1000 g",
        pinned: true,
        brandSource: .recipe,
        costCents: 705,
        missingPrice: false,
        priceIsStale: false
    )

    BrandChoiceSheet(
        line: mockLine,
        isBaseVersion: false,
        store: previewStore,
        onSelectBrand: { _ in },
        onOpenIngredient: {}
    )
}

#Preview("Elegir marca — Sin marcas (Agregar marca)") {
    let previewStore = LocalStore.preview()
    let mockLine = RecipeCostLine(
        kind: .ingredient,
        refId: "ing-chispas",
        refName: "Chispas de chocolate",
        quantity: "150",
        unitName: "g",
        quantityInBase: "150",
        baseUnit: .g,
        presentationId: nil,
        presentationLabel: nil,
        pinned: false,
        brandSource: nil,
        costCents: 0,
        missingPrice: true,
        priceIsStale: false
    )

    BrandChoiceSheet(
        line: mockLine,
        isBaseVersion: false,
        store: previewStore,
        onSelectBrand: { _ in },
        onOpenIngredient: {}
    )
}

#Preview("Elegir marca — En Base y Letra AX3") {
    let previewStore = LocalStore.preview()
    let mockLine = RecipeCostLine(
        kind: .ingredient,
        refId: "ing-harina",
        refName: "Harina de trigo",
        quantity: "300",
        unitName: "g",
        quantityInBase: "300",
        baseUnit: .g,
        presentationId: "pres-selecta",
        presentationLabel: "Selecta · Walmart · 1000 g",
        pinned: false,
        brandSource: .current,
        costCents: 705,
        missingPrice: false,
        priceIsStale: false
    )

    BrandChoiceSheet(
        line: mockLine,
        isBaseVersion: true,
        store: previewStore,
        onSelectBrand: { _ in },
        onOpenIngredient: {}
    )
    .dynamicTypeSize(.accessibility3)
}
#endif
