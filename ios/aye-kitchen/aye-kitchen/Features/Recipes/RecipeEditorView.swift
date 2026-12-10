import SwiftUI
import StoreKit
import TipKit
import KitchenDomain

/// Editor de receta (crear y editar) según Bloque I3b / I17 local-first.
struct RecipeEditorView: View {
    typealias Mode = RecipeEditorMode

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.requestReview) private var requestReview

    @State private var model: RecipeEditorModel
    private let store: LocalStore
    @State private var showingCancelConfirmation = false
    @State private var showingItemPicker = false
    @State private var showingAddExtraCost = false
    @State private var showingFixedCostsHelp = false

    @State private var editingTarget: LineTarget?
    @State private var editingExistingLine: RecipeEditorLine?

    let onSave: (@MainActor @Sendable (Recipe) -> Void)?

    init(
        mode: RecipeEditorMode = .create,
        store: LocalStore = .shared,
        usesDraft: Bool = true,
        initialDraftSavedAt: Date? = nil,
        omittedItemsCount: Int = 0,
        onSave: (@MainActor @Sendable (Recipe) -> Void)? = nil
    ) {
        self.store = store
        self._model = State(initialValue: RecipeEditorModel(
            mode: mode,
            store: store,
            usesDraft: usesDraft,
            initialDraftSavedAt: initialDraftSavedAt,
            omittedItemsCount: omittedItemsCount
        ))
        self.onSave = onSave
    }

    init(
        _ mode: RecipeEditorMode = .create,
        store: LocalStore = .shared,
        usesDraft: Bool = true,
        initialDraftSavedAt: Date? = nil,
        omittedItemsCount: Int = 0,
        onSave: (@MainActor @Sendable (Recipe) -> Void)? = nil
    ) {
        self.init(
            mode: mode,
            store: store,
            usesDraft: usesDraft,
            initialDraftSavedAt: initialDraftSavedAt,
            omittedItemsCount: omittedItemsCount,
            onSave: onSave
        )
    }

    init(
        recipeId: String?,
        store: LocalStore = .shared,
        usesDraft: Bool = true,
        initialDraftSavedAt: Date? = nil,
        omittedItemsCount: Int = 0,
        onSave: (@MainActor @Sendable (Recipe) -> Void)? = nil
    ) {
        if let recipeId {
            self.init(
                mode: .edit(recipeId: recipeId),
                store: store,
                usesDraft: usesDraft,
                initialDraftSavedAt: initialDraftSavedAt,
                omittedItemsCount: omittedItemsCount,
                onSave: onSave
            )
        } else {
            self.init(
                mode: .create,
                store: store,
                usesDraft: usesDraft,
                initialDraftSavedAt: initialDraftSavedAt,
                omittedItemsCount: omittedItemsCount,
                onSave: onSave
            )
        }
    }

    var body: some View {
        NavigationStack {
            editorContent
                .background(.canvasBackground)
                .navigationTitle(model.isEditing ? String(localized: "Editar receta") : String(localized: "Nueva receta"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancelar") {
                            if model.usesDraft && model.hasUnsavedChanges {
                                showingCancelConfirmation = true
                            } else {
                                if model.usesDraft {
                                    model.discardDraft()
                                }
                                dismiss()
                            }
                        }
                        .fontWeight(.semibold)
                        .foregroundStyle(.tint)
                    }
                }
                .confirmationDialog(
                    "¿Qué hacemos con lo que escribiste?",
                    isPresented: $showingCancelConfirmation,
                    titleVisibility: .visible
                ) {
                    Button("Guardar borrador") {
                        model.saveDraft()
                        dismiss()
                    }
                    Button("Descartar cambios", role: .destructive) {
                        model.hasDiscardedChanges = true
                        if model.usesDraft {
                            model.discardDraft()
                        }
                        dismiss()
                    }
                    Button("Seguir editando", role: .cancel) {}
                }
                .onDisappear {
                    guard model.usesDraft else { return }
                    if model.hasSuccessfullySaved || model.hasDiscardedChanges {
                        return
                    }
                    if model.hasUnsavedChanges {
                        model.saveDraft()
                    } else {
                        model.discardDraft()
                    }
                }
                .onChange(of: scenePhase) { _, newPhase in
                    guard model.usesDraft else { return }
                    if newPhase == .background {
                        if !model.hasSuccessfullySaved && !model.hasDiscardedChanges && model.hasUnsavedChanges {
                            model.saveDraft()
                        }
                    }
                }
                .sheet(isPresented: $showingItemPicker) {
                    RecipeItemPicker(
                        editingRecipeId: {
                            if case .edit(let id) = model.mode { return id }
                            return nil
                        }(),
                        allUnits: model.allUnits,
                        store: store
                    ) { line in
                        model.addLine(line)
                    }
                }
                .sheet(isPresented: $showingAddExtraCost) {
                    AddExtraCostSheet { cost in
                        model.addExtraCost(cost)
                    }
                }
                .sheet(isPresented: $showingFixedCostsHelp) {
                    FixedCostsHelpSheet()
                }
                .sheet(item: $editingTarget) { target in
                    RecipeLineSheet(
                        target: target,
                        existingLine: editingExistingLine,
                        allUnits: model.allUnits,
                        store: store
                    ) { updatedLine in
                        model.updateLine(updatedLine)
                        editingTarget = nil
                        editingExistingLine = nil
                    }
                }
        }
    }

    private var editorContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.section) {
                draftBannerSection
                nameAndDescriptionSection
                yieldSection
                ingredientsSection
                extraCostsSection

                if let errorMessage = model.errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.warningText)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(Spacing.md)
                        .background(.warningSoft, in: .rect(cornerRadius: Radius.control))
                }

                saveButton
            }
            .padding(Spacing.xl)
        }
        .keyboardDismissable()
    }

    // MARK: - Secciones

    @ViewBuilder
    private var draftBannerSection: some View {
        if let savedAt = model.restoredDraftSavedAt {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                DraftRestoredBanner(savedAt: savedAt) {
                    withAnimation(Motion.animation(Motion.content, reduceMotion: reduceMotion)) {
                        model.discardDraftAndReset()
                    }
                }

                if model.omittedItemsCount > 0 {
                    let note = model.omittedItemsCount == 1
                        ? String(localized: "Quitamos un ingrediente que ya no existe.")
                        : String(localized: "Quitamos \(model.omittedItemsCount) ingredientes que ya no existen.")
                    Text(note)
                        .font(.footnote)
                        .foregroundStyle(.inkMuted)
                        .padding(.horizontal, Spacing.xs)
                }
            }
        }
    }

    private var nameAndDescriptionSection: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            KitchenTextField(
                label: String(localized: "Nombre"),
                text: $model.name
            )

            VStack(alignment: .leading, spacing: Spacing.sm) {
                Text("Descripción")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.inkPrimary)

                TextField("", text: $model.descriptionText, axis: .vertical)
                    .lineLimit(3...5)
                    .font(.body)
                    .foregroundStyle(.inkPrimary)
                    .padding(14)
                    .background(.surfaceInput, in: .rect(cornerRadius: Radius.card))
                    .overlay {
                        RoundedRectangle(cornerRadius: Radius.card)
                            .strokeBorder(Color.borderInput, lineWidth: 1.5)
                    }
            }
        }
    }

    private var yieldSection: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text("¿Cuánto sale?")
                .sectionTitleStyle()

            TipView(RecipeYieldTip())
                .tipBackground(.surfaceCard)

            yieldCard
        }
        .onChange(of: model.yieldUnit) { oldUnit, newUnit in
            withAnimation(Motion.animation(Motion.content, reduceMotion: reduceMotion)) {
                model.handleYieldUnitChange(from: oldUnit, to: newUnit)
            }
        }
        .onChange(of: model.yieldQuantity) { oldQty, newQty in
            withAnimation(Motion.animation(Motion.content, reduceMotion: reduceMotion)) {
                model.handleYieldQuantityChange(from: oldQty, to: newQty)
            }
        }
    }

    private var yieldCard: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            howYouCountSection

            yieldQuantityRow

            Divider()

            servingsSection
        }
        .padding(Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.surfaceCard, in: .rect(cornerRadius: Radius.card))
        .overlay {
            RoundedRectangle(cornerRadius: Radius.card)
                .strokeBorder(Color.borderInput, lineWidth: 1)
        }
    }

    private var howYouCountSection: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text("¿Cómo la cuentas?")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.inkPrimary)

            if dynamicTypeSize.isAccessibilitySize {
                Picker("Unidad de rendimiento", selection: $model.yieldUnit) {
                    Text("Piezas").tag(BaseUnit.pz)
                    Text("Peso (g)").tag(BaseUnit.g)
                    Text("Volumen (ml)").tag(BaseUnit.ml)
                }
                .pickerStyle(.menu)
                .font(.body.weight(.bold))
                .tint(Color.accentColor)
            } else {
                Picker("Unidad de rendimiento", selection: $model.yieldUnit) {
                    Text("Piezas").tag(BaseUnit.pz)
                    Text("Peso (g)").tag(BaseUnit.g)
                    Text("Volumen (ml)").tag(BaseUnit.ml)
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: .infinity)
            }
        }
    }

    private var yieldPrefixText: String {
        switch model.yieldUnit {
        case .pz: String(localized: "Salen")
        case .g: String(localized: "Pesa en total")
        case .ml: String(localized: "Da en total")
        }
    }

    private var yieldUnitWord: String {
        let parsed = Quantity.parse(model.yieldQuantity) ?? "2"
        let baseName: String = switch model.yieldUnit {
        case .pz: String(localized: "pieza")
        case .g: String(localized: "gramo")
        case .ml: String(localized: "mililitro")
        }
        return UnitName.forQuantity(parsed, name: baseName)
    }

    @ViewBuilder
    private var yieldQuantityRow: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(yieldPrefixText)
                    .font(.body)
                    .foregroundStyle(.inkPrimary)

                HStack(spacing: Spacing.sm) {
                    YieldNumberBox(text: $model.yieldQuantity)

                    Text(yieldUnitWord)
                        .font(.body)
                        .foregroundStyle(.inkPrimary)
                }
            }
        } else {
            HStack(spacing: Spacing.sm) {
                Text(yieldPrefixText)
                    .font(.body)
                    .foregroundStyle(.inkPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .contentTransition(.opacity)

                YieldNumberBox(text: $model.yieldQuantity)

                Text(yieldUnitWord)
                    .font(.body)
                    .foregroundStyle(.inkPrimary)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentTransition(.opacity)
            }
            .animation(Motion.animation(Motion.tap, reduceMotion: reduceMotion), value: model.yieldUnit)
        }
    }

    private var servingsToggleBinding: Binding<Bool> {
        Binding(
            get: { model.hasServings },
            set: { isOn in
                withAnimation(Motion.animation(Motion.content, reduceMotion: reduceMotion)) {
                    if isOn {
                        model.turnOnServings()
                    } else {
                        model.turnOffServings()
                    }
                }
            }
        )
    }

    private var servingsToggleSection: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Toggle("La parto en porciones", isOn: servingsToggleBinding)
                .font(.body)
                .foregroundStyle(.inkPrimary)
                .tint(Color.accentColor)

            Text("Opcional. Por ejemplo, un pastel que partes en 12 rebanadas. Te decimos cuánto cuesta cada porción.")
                .font(.footnote)
                .foregroundStyle(.inkMuted)
        }
    }

    private var portionsNumberText: String {
        let count = model.isPerPieceMode ? (model.servingsPerPiece ?? 1) : (model.servings ?? 1)
        return "\(count)"
    }

    private var portionsPrefixText: String {
        model.isPerPieceMode ? String(localized: "Cada pieza en") : String(localized: "En total")
    }

    private var portionsUnitWord: String {
        let count = model.isPerPieceMode ? (model.servingsPerPiece ?? 1) : (model.servings ?? 1)
        return count == 1 ? String(localized: "porción") : String(localized: "porciones")
    }

    private var servingsButtonsRow: some View {
        let currentServingsValue = model.isPerPieceMode ? (model.servingsPerPiece ?? 1) : (model.servings ?? 1)

        return HStack(spacing: Spacing.md) {
            Button {
                Haptics.selection()
                withAnimation(Motion.animation(Motion.tap, reduceMotion: reduceMotion)) {
                    model.decrementServings()
                }
            } label: {
                Image(systemName: "minus")
                    .font(.headline)
                    .foregroundStyle(.inkPrimary)
                    .frame(width: 44, height: 44)
                    .background(.neutralSoft, in: Circle())
            }
            .buttonStyle(.plain)
            .disabled(currentServingsValue <= 1)
            .opacity(currentServingsValue <= 1 ? 0.35 : 1.0)
            .accessibilityLabel("Menos porciones")

            Button {
                Haptics.selection()
                withAnimation(Motion.animation(Motion.tap, reduceMotion: reduceMotion)) {
                    model.incrementServings()
                }
            } label: {
                Image(systemName: "plus")
                    .font(.headline)
                    .foregroundStyle(.inkPrimary)
                    .frame(width: 44, height: 44)
                    .background(.neutralSoft, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Más porciones")
        }
    }

    @ViewBuilder
    private var servingsQuantityRow: some View {
        let currentServingsValue = model.isPerPieceMode ? (model.servingsPerPiece ?? 1) : (model.servings ?? 1)

        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(portionsPrefixText)
                        .font(.body)
                        .foregroundStyle(.inkPrimary)

                    HStack(spacing: Spacing.sm) {
                        YieldNumberBox(value: portionsNumberText)
                            .animation(Motion.animation(Motion.tap, reduceMotion: reduceMotion), value: portionsNumberText)

                        Text(portionsUnitWord)
                            .font(.body)
                            .foregroundStyle(.inkPrimary)
                    }

                    servingsButtonsRow
                        .padding(.top, Spacing.xs)
                }
            } else {
                VStack(spacing: Spacing.sm) {
                    HStack(spacing: Spacing.sm) {
                        Text(portionsPrefixText)
                            .font(.body)
                            .foregroundStyle(.inkPrimary)
                            .lineLimit(2)
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                            .contentTransition(.opacity)

                        YieldNumberBox(value: portionsNumberText)
                            .animation(Motion.animation(Motion.tap, reduceMotion: reduceMotion), value: portionsNumberText)

                        Text(portionsUnitWord)
                            .font(.body)
                            .foregroundStyle(.inkPrimary)
                            .lineLimit(2)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentTransition(.opacity)
                    }

                    servingsButtonsRow
                        .frame(maxWidth: .infinity, alignment: .center)
                }
                .animation(Motion.animation(Motion.tap, reduceMotion: reduceMotion), value: model.isPerPieceMode)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(model.isPerPieceMode ? String(localized: "Porciones por pieza") : String(localized: "Porciones en total"))
        .accessibilityValue("\(currentServingsValue)")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment:
                Haptics.selection()
                withAnimation(Motion.animation(Motion.tap, reduceMotion: reduceMotion)) {
                    model.incrementServings()
                }
            case .decrement:
                if currentServingsValue > 1 {
                    Haptics.selection()
                    withAnimation(Motion.animation(Motion.tap, reduceMotion: reduceMotion)) {
                        model.decrementServings()
                    }
                }
            @unknown default:
                break
            }
        }
    }

    @ViewBuilder
    private var servingsSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            servingsToggleSection

            if model.hasServings {
                servingsQuantityRow
                    .padding(.top, Spacing.lg)
            }

            if model.hasServings || yieldSummary != nil || showsSinglePieceWithoutServingsHint {
                totalHighlightSection
                    .padding(.top, Spacing.md)
            }
        }
    }

    @ViewBuilder
    private var totalHighlightSection: some View {
        VStack(spacing: Spacing.xs) {
            if model.hasServings {
                let total = model.totalServings ?? 1
                let totalText = total == 1
                    ? String(localized: "= \(total) porción")
                    : String(localized: "= \(total) porciones")
                Text(totalText)
                    .font(.title3.weight(.heavy))
                    .foregroundStyle(.tint)
                    .contentTransition(.numericText())
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .animation(Motion.animation(Motion.tap, reduceMotion: reduceMotion), value: total)

                if let summary = yieldSummary {
                    Text(summary)
                        .font(.footnote)
                        .foregroundStyle(.inkMuted)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, alignment: .center)
                }
            } else {
                if let summary = yieldSummary {
                    Text(summary)
                        .font(.subheadline)
                        .foregroundStyle(.inkMuted)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, alignment: .center)
                }
            }

            if showsSinglePieceWithoutServingsHint {
                Text("¿Te sale más de una pieza? Escribe cuántas para saber cuánto cuesta cada una.")
                    .font(.footnote)
                    .foregroundStyle(.inkMuted)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
        }
    }

    private var yieldSummary: String? {
        guard let parsedYield = Quantity.parse(model.yieldQuantity),
              let yieldDecimal = Decimal(string: parsedYield, locale: Locale(identifier: "en_US_POSIX")),
              yieldDecimal > 0 else {
            return nil
        }

        let baseName: String = switch model.yieldUnit {
        case .pz: String(localized: "pieza")
        case .g: String(localized: "gramo")
        case .ml: String(localized: "mililitro")
        }

        let isSingle = yieldDecimal == 1
        let totalQtyUnit = UnitName.withQuantity(parsedYield, name: baseName)
        let onlyTotalText = isSingle
            ? String(localized: "Te sale \(totalQtyUnit).")
            : String(localized: "Te salen \(totalQtyUnit).")

        guard model.hasServings else {
            return onlyTotalText
        }

        if model.isPerPieceMode, let pieces = model.integerYieldPieces, let spp = model.servingsPerPiece {
            if pieces == 1 {
                return spp == 1
                    ? String(localized: "Te sale \(totalQtyUnit) que partes en 1 porción.")
                    : String(localized: "Te sale \(totalQtyUnit) que partes en \(spp) porciones.")
            } else if spp == 1 {
                return String(localized: "Te salen \(totalQtyUnit), una porción cada una.")
            } else {
                let total = pieces * spp
                return String(localized: "Te salen \(totalQtyUnit); cada una la partes en \(spp) porciones: \(total) porciones en total.")
            }
        }

        guard let servings = model.totalServings else {
            return onlyTotalText
        }

        if model.yieldUnit == .pz && isSingle {
            return servings == 1
                ? String(localized: "Te sale \(totalQtyUnit) que partes en 1 porción.")
                : String(localized: "Te sale \(totalQtyUnit) que partes en \(servings) porciones.")
        }

        let perServing = yieldDecimal / Decimal(servings)
        var rounded = Decimal()
        var copy = perServing
        NSDecimalRound(&rounded, &copy, 2, .plain)
        let roundedStr = "\(rounded)"
        let formattedPerServingNumber = Quantity.format(roundedStr)
        let perServingUnit = UnitName.forQuantity(roundedStr, name: baseName)
        let perServingText = "\(formattedPerServingNumber) \(perServingUnit)"

        if model.yieldUnit == .pz {
            return servings == 1
                ? String(localized: "Te salen \(totalQtyUnit) en 1 porción (\(perServingText) por porción).")
                : String(localized: "Te salen \(totalQtyUnit) en \(servings) porciones (\(perServingText) por porción).")
        } else if isSingle {
            return servings == 1
                ? String(localized: "Te sale \(totalQtyUnit) en 1 porción (unos \(perServingText) por porción).")
                : String(localized: "Te sale \(totalQtyUnit) en \(servings) porciones (unos \(perServingText) por porción).")
        } else {
            return servings == 1
                ? String(localized: "Te salen \(totalQtyUnit) en 1 porción (unos \(perServingText) por porción).")
                : String(localized: "Te salen \(totalQtyUnit) en \(servings) porciones (unos \(perServingText) por porción).")
        }
    }

    private var showsSinglePieceWithoutServingsHint: Bool {
        guard model.yieldUnit == .pz else { return false }
        guard Quantity.parse(model.yieldQuantity) == "1" else { return false }
        guard !model.hasServings else { return false }
        guard !model.items.isEmpty else { return false }
        return true
    }

    private var ingredientsSection: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text("Ingredientes")
                .sectionTitleStyle()

            if !model.items.isEmpty {
                RowGroup {
                    ForEach(model.items) { item in
                        ingredientRow(item)
                    }
                }
            }

            Button {
                showingItemPicker = true
            } label: {
                HStack(spacing: Spacing.xs) {
                    Image(systemName: "plus")
                    Text("Agregar ingrediente")
                }
                .font(.body.weight(.bold))
                .foregroundStyle(.tint)
                .frame(minHeight: 44)
            }
        }
    }

    private func ingredientRow(_ item: RecipeEditorLine) -> some View {
        HStack(spacing: Spacing.sm) {
            Button {
                model.removeLine(item)
            } label: {
                Image(systemName: "minus.circle.fill")
                    .font(.title3)
                    .foregroundStyle(.warningText)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Quitar \(item.refName)")

            Button {
                openLineForEditing(item)
            } label: {
                HStack(spacing: Spacing.sm) {
                    if item.kind == .recipe {
                        Image(systemName: "fork.knife")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.accentTextDeep)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.refName)
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.inkPrimary)
                            .lineLimit(2)

                        HStack(spacing: Spacing.xs) {
                            Text(formatQuantityAndUnit(quantity: item.quantity, unitName: item.unitName))
                                .font(.subheadline)
                                .foregroundStyle(.inkMuted)

                            if let brand = item.pinnedBrandName, !brand.isEmpty {
                                Text("·")
                                    .font(.subheadline)
                                    .foregroundStyle(.inkMuted)
                                Text("Marca: \(brand)")
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(.tint)
                            }
                        }
                    }

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.inkMuted)
                }
                .padding(.vertical, Spacing.md)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, Spacing.sm)
    }

    private func openLineForEditing(_ item: RecipeEditorLine) {
        if let target = model.loadTarget(for: item) {
            editingExistingLine = item
            editingTarget = target
        }
    }

    private var extraCostsSection: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            extraCostsHeader

            TipView(RecipeFixedCostsTip())
                .tipBackground(.surfaceCard)

            if !model.extraCosts.isEmpty {
                RowGroup {
                    ForEach(model.extraCosts, id: \.self) { cost in
                        extraCostRow(cost)
                    }
                }
            }

            Button {
                showingAddExtraCost = true
            } label: {
                HStack(spacing: Spacing.xs) {
                    Image(systemName: "plus")
                    Text("Agregar costo fijo")
                }
                .font(.body.weight(.bold))
                .foregroundStyle(.tint)
                .frame(minHeight: 44)
            }
        }
    }

    @ViewBuilder
    private var extraCostsHeader: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text("Costos fijos")
                    .sectionTitleStyle()

                Button {
                    showingFixedCostsHelp = true
                } label: {
                    HStack(spacing: Spacing.xs) {
                        Image(systemName: "questionmark.circle")
                        Text("¿Qué es esto?")
                    }
                    .font(.subheadline)
                    .foregroundStyle(.tint)
                }
                .buttonStyle(.plain)
            }
        } else {
            HStack {
                Text("Costos fijos")
                    .sectionTitleStyle()

                Spacer()

                Button {
                    showingFixedCostsHelp = true
                } label: {
                    HStack(spacing: Spacing.xs) {
                        Image(systemName: "questionmark.circle")
                        Text("¿Qué es esto?")
                    }
                    .font(.subheadline)
                    .foregroundStyle(.tint)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func extraCostRow(_ cost: ExtraCost) -> some View {
        HStack(spacing: Spacing.sm) {
            Button {
                model.removeExtraCost(cost)
            } label: {
                Image(systemName: "minus.circle.fill")
                    .font(.title3)
                    .foregroundStyle(.warningText)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Quitar \(cost.name)")

            Text(cost.name)
                .font(.body.weight(.semibold))
                .foregroundStyle(.inkPrimary)

            Spacer()

            Text(Money.format(cents: cost.costCents))
                .font(.body.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(.inkPrimary)
        }
        .padding(.horizontal, Spacing.sm)
        .padding(.vertical, Spacing.md)
    }

    private var saveButton: some View {
        Button {
            do {
                let saved = try model.save()
                onSave?(saved)
                Haptics.success()
                let activeCount = store.data.recipes.filter { $0.deletedAt == nil }.count
                let shouldAskReview = ReviewPrompt.shouldRequest(mode: model.mode, activeRecipeCount: activeCount)
                if shouldAskReview { ReviewPrompt.markRequested() }
                let askReview = requestReview
                dismiss()
                if shouldAskReview {
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(1500))
                        askReview()
                    }
                }
            } catch {
                model.errorMessage = userFacingRecipeError(error)
            }
        } label: {
            if model.isSaving {
                ProgressView()
                    .tint(.accentInk)
            } else {
                Text("Guardar receta")
            }
        }
        .buttonStyle(.kitchenPrimary)
        .disabled(!model.canSave)
        .padding(.top, Spacing.sm)
    }
}

// MARK: - Componentes privados

private struct YieldNumberBox: View {
    @ScaledMetric(relativeTo: .title2) private var width: CGFloat = 96
    @ScaledMetric(relativeTo: .title2) private var height: CGFloat = 56

    enum Content {
        case editable(Binding<String>)
        case readOnly(String)
    }

    let content: Content

    init(text: Binding<String>) {
        self.content = .editable(text)
    }

    init(value: String) {
        self.content = .readOnly(value)
    }

    var body: some View {
        Group {
            switch content {
            case .editable(let text):
                TextField("", text: text)
                    .keyboardType(.decimalPad)
                    .accessibilityLabel("Cantidad de rendimiento")
            case .readOnly(let value):
                Text(value)
                    .contentTransition(.numericText())
            }
        }
        .font(.title2.weight(.heavy).monospacedDigit())
        .multilineTextAlignment(.center)
        .foregroundStyle(.inkPrimary)
        .frame(width: width, height: height)
        .background(.surfaceInput, in: .rect(cornerRadius: Radius.card))
        .overlay {
            RoundedRectangle(cornerRadius: Radius.card)
                .strokeBorder(Color.borderInput, lineWidth: 1.5)
        }
    }
}

// MARK: - Previews

#if DEBUG
#Preview("Nueva Receta") {
    let previewStore = LocalStore.preview()
    RecipeEditorView(mode: .create, store: previewStore) { _ in }
}

#Preview("Pastel — 1 pieza y 12 porciones") {
    var data = KitchenData.previewSample
    let pastel = Recipe(
        id: "rec-pastel-12",
        name: "Pastel de tres leches",
        items: [
            RecipeItem(kind: .ingredient, refId: "ing-harina", quantity: "300"),
            RecipeItem(kind: .ingredient, refId: "ing-leche", quantity: "1", unitId: "sys.tz"),
            RecipeItem(kind: .ingredient, refId: "ing-huevo", quantity: "4")
        ],
        yieldQuantity: "1",
        yieldUnit: .pz,
        servings: 12,
        createdAt: Date(),
        updatedAt: Date()
    )
    data.recipes.append(pastel)
    let store = LocalStore.preview(data)
    return RecipeEditorView(mode: .edit(recipeId: pastel.id), store: store) { _ in }
}

#Preview("Galletas — 2 piezas, 2 porciones por pieza") {
    var data = KitchenData.previewSample
    let galletas = Recipe(
        id: "rec-galletas-2-2",
        name: "Galletas de avena",
        items: [
            RecipeItem(kind: .ingredient, refId: "ing-harina", quantity: "100")
        ],
        yieldQuantity: "2",
        yieldUnit: .pz,
        servings: 4,
        createdAt: Date(),
        updatedAt: Date()
    )
    data.recipes.append(galletas)
    let store = LocalStore.preview(data)
    return RecipeEditorView(mode: .edit(recipeId: galletas.id), store: store) { _ in }
}

#Preview("Galletas — 24 piezas sin porciones") {
    var data = KitchenData.previewSample
    let galletas = Recipe(
        id: "rec-galletas-24",
        name: "Galletas de mantequilla",
        items: [
            RecipeItem(kind: .ingredient, refId: "ing-harina", quantity: "250"),
            RecipeItem(kind: .ingredient, refId: "ing-mantequilla", quantity: "150"),
            RecipeItem(kind: .ingredient, refId: "ing-azucar", quantity: "100")
        ],
        yieldQuantity: "24",
        yieldUnit: .pz,
        servings: nil,
        createdAt: Date(),
        updatedAt: Date()
    )
    data.recipes.append(galletas)
    let store = LocalStore.preview(data)
    return RecipeEditorView(mode: .edit(recipeId: galletas.id), store: store) { _ in }
}

#Preview("Masa para galletas — 500 g en 20 porciones") {
    var data = KitchenData.previewSample
    let galletas = Recipe(
        id: "rec-masa-500g",
        name: "Masa para galletas",
        items: [
            RecipeItem(kind: .ingredient, refId: "ing-harina", quantity: "300"),
            RecipeItem(kind: .ingredient, refId: "ing-mantequilla", quantity: "200")
        ],
        yieldQuantity: "500",
        yieldUnit: .g,
        servings: 20,
        createdAt: Date(),
        updatedAt: Date()
    )
    data.recipes.append(galletas)
    let store = LocalStore.preview(data)
    return RecipeEditorView(mode: .edit(recipeId: galletas.id), store: store) { _ in }
}

#Preview("Editar Receta — Pastel de vainilla") {
    let previewStore = LocalStore.preview()
    RecipeEditorView(mode: .edit(recipeId: "rec-pastel"), store: previewStore) { _ in }
}

#Preview("Editar Receta — Accesibilidad AX3") {
    let previewStore = LocalStore.preview()
    RecipeEditorView(mode: .edit(recipeId: "rec-pastel"), store: previewStore) { _ in }
        .dynamicTypeSize(.accessibility3)
}

#Preview("Borrador recuperado") {
    let previewStore = LocalStore.preview()
    RecipeEditorView(
        mode: .create,
        store: previewStore,
        initialDraftSavedAt: .now.addingTimeInterval(-300)
    ) { _ in }
}

#Preview("Borrador con ingrediente omitido") {
    let previewStore = LocalStore.preview()
    RecipeEditorView(
        mode: .create,
        store: previewStore,
        initialDraftSavedAt: .now.addingTimeInterval(-300),
        omittedItemsCount: 1
    ) { _ in }
}
#endif
