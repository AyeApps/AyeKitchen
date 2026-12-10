import SwiftUI
import KitchenDomain
import TipKit

// MARK: - Selector de unidad compartido para hojas de inventario

struct InventoryUnitPicker: View {
    let options: InventoryUnitOptions
    @Binding var selectedUnitId: String

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let selectedUnit = options.unit(for: selectedUnitId)
        let isInMore = options.isUnitInMore(selectedUnitId)

        if dynamicTypeSize.isAccessibilitySize {
            Picker("Unidad: \(selectedUnit.map(unitDisplayLabel) ?? "")", selection: $selectedUnitId) {
                ForEach(options.eligibleUnits) { unit in
                    Text(unitDisplayLabel(for: unit)).tag(unit.id)
                }
            }
            .pickerStyle(.menu)
            .font(.body.weight(.bold))
            .tint(Color.accentColor)
        } else {
            HStack(spacing: Spacing.sm) {
                Picker("Unidad", selection: $selectedUnitId) {
                    ForEach(options.primaryUnits) { unit in
                        Text(unitDisplayLabel(for: unit)).tag(unit.id)
                    }
                }
                .pickerStyle(.segmented)

                if !options.moreUnits.isEmpty {
                    Menu {
                        ForEach(options.moreUnits) { unit in
                            Button(unitDisplayLabel(for: unit)) {
                                selectedUnitId = unit.id
                            }
                        }
                    } label: {
                        HStack(spacing: Spacing.xs) {
                            Text(isInMore ? (selectedUnit.map(unitDisplayLabel) ?? String(localized: "Más unidades")) : String(localized: "Más unidades"))
                                .font(.subheadline.weight(.semibold))
                            Image(systemName: "chevron.down")
                                .font(.caption2.weight(.bold))
                        }
                        .foregroundStyle(isInMore ? Color.accentInk : Color.accentColor)
                        .padding(.horizontal, Spacing.md)
                        .frame(minHeight: 32)
                        .background(isInMore ? .accentFill : .accentSoft, in: .capsule)
                    }
                    .accessibilityLabel("Más unidades")
                }
            }
        }
    }
}

// MARK: - Hoja de movimiento de inventario

struct StockMovementSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var model: StockMovementModel
    @State private var showingNewBrandSheet = false
    /// Consejos de Compré: uno visible a la vez (primero el modo, luego la tienda).
    @State private var purchaseTips = TipGroup(.ordered) {
        PurchaseModeTip()
        PurchaseStoreTip()
    }
    /// Consejos de Contar: guiado, luego paquetes, luego diferencia (uno a la vez).
    @State private var countTips: TipGroup
    private let store: LocalStore

    init(ingredientId: String, mode: StockMovementModel.Mode, store: LocalStore = .shared) {
        self.store = store
        let initialModel = StockMovementModel(
            ingredientId: ingredientId,
            mode: mode,
            store: store
        )
        self._model = State(initialValue: initialModel)
        self._countTips = State(initialValue: Self.makeCountTips(for: initialModel))
    }

    #if DEBUG
    /// Solo vistas previas: hoja con un modelo ya preparado.
    init(model: StockMovementModel, store: LocalStore) {
        self.store = store
        self._model = State(initialValue: model)
        self._countTips = State(initialValue: Self.makeCountTips(for: model))
    }
    #endif

    /// El consejo de paquetes solo entra al grupo cuando el conteo tiene una fila de marca.
    private static func makeCountTips(for model: StockMovementModel) -> TipGroup {
        let hasBrandRow = model.countRows.contains { $0.presentationId != nil }
        return TipGroup(.ordered) {
            CountGuidedTip()
            if hasBrandRow {
                CountPackagesTip()
            }
            CountDifferenceTip()
        }
    }

    private var firstBrandRowId: UUID? {
        model.countRows.first(where: { $0.presentationId != nil })?.id
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.xl) {
                    Text(model.mode.helpText)
                        .font(.subheadline)
                        .foregroundStyle(.inkMuted)
                        .fixedSize(horizontal: false, vertical: true)

                    switch model.mode {
                    case .purchase:
                        purchaseFields
                    case .count:
                        countFields
                    case .adjust:
                        adjustFields
                    }

                    dateField

                    if let errorMessage = model.errorMessage {
                        Text(errorMessage)
                            .font(.subheadline)
                            .foregroundStyle(.warningText)
                            .padding(.horizontal, Spacing.xs)
                    }

                    Spacer(minLength: Spacing.lg)

                    Button("Guardar") {
                        let mode = model.mode
                        if model.save() {
                            switch mode {
                            case .purchase: KitchenTips.markPurchaseSaved()
                            case .count: KitchenTips.markCountSaved()
                            case .adjust: KitchenTips.markAdjustSaved()
                            }
                            Haptics.success()
                            dismiss()
                        } else {
                            Haptics.error()
                        }
                    }
                    .buttonStyle(.kitchenPrimary)
                    .disabled(!model.canSave)
                }
                .padding(.horizontal, Spacing.xl)
                .padding(.top, Spacing.lg)
                .padding(.bottom, Spacing.xxl)
                .animation(Motion.animation(Motion.content, reduceMotion: reduceMotion), value: model.selectedPresentationId)
                .animation(Motion.animation(Motion.content, reduceMotion: reduceMotion), value: model.purchaseByPackages)
                .onChange(of: model.selectedPresentationId) { model.applyBrandSupplier() }
                .onChange(of: model.bulkPresentationId) { model.applyBrandSupplier() }
                .onChange(of: model.purchaseByPackages) { model.applyBrandSupplier() }
            }
            .keyboardDismissable()
            .onAppear {
                PurchaseStoreTip.purchaseHasStores = store.data.suppliers.contains { $0.isActive }
            }
            .background(.canvasBackground)
            .navigationTitle(model.mode.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") {
                        dismiss()
                    }
                }
            }
            .sheet(isPresented: $showingNewBrandSheet) {
                BrandFormView(
                    mode: .create(ingredientId: model.ingredientId),
                    store: store,
                    onSave: { saved in
                        model.selectNewBrand(id: saved.id)
                    }
                )
            }
        }
    }

    // MARK: - Compra

    private func brandMenu(selection: Binding<String?>, includeNone: Bool) -> some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text(includeNone ? String(localized: "Marca (opcional)") : String(localized: "Marca"))
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.inkPrimary)

            let selectedName = model.brandName(forId: selection.wrappedValue)
            Menu {
                ForEach(model.presentations) { presentation in
                    Button {
                        selection.wrappedValue = presentation.id
                    } label: {
                        if selection.wrappedValue == presentation.id {
                            Label(model.presentationOptionLabel(presentation), systemImage: "checkmark")
                        } else {
                            Text(model.presentationOptionLabel(presentation))
                        }
                    }
                }
                if includeNone {
                    Button {
                        selection.wrappedValue = nil
                    } label: {
                        if selection.wrappedValue == nil {
                            Label("Sin marca", systemImage: "checkmark")
                        } else {
                            Text("Sin marca")
                        }
                    }
                }
                Divider()
                Button {
                    showingNewBrandSheet = true
                } label: {
                    Label("Nueva marca…", systemImage: "plus")
                }
            } label: {
                HStack(spacing: Spacing.sm) {
                    Text(selectedName ?? String(localized: "Sin marca"))
                        .font(.body)
                        .foregroundStyle(.inkPrimary)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: Spacing.sm)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.inkMuted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .accessibilityLabel(selectedName.map { String(localized: "Marca: \($0)") } ?? String(localized: "Marca: sin marca"))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 18)
            .frame(minHeight: 56)
            .background(.surfaceInput, in: .rect(cornerRadius: Radius.card))
            .overlay {
                RoundedRectangle(cornerRadius: Radius.card)
                    .strokeBorder(.borderInput, lineWidth: 1.5)
            }
        }
    }

    @ViewBuilder
    private var purchaseFields: some View {
        if let tip = purchaseTips.currentTip as? PurchaseModeTip {
            TipView(tip)
                .tipBackground(.surfaceCard)
        }

        if !model.presentations.isEmpty {
            Picker("Cómo compraste", selection: $model.purchaseByPackages) {
                Text("Por paquetes").tag(true)
                Text("A granel").tag(false)
            }
            .pickerStyle(.segmented)
        }

        if model.purchaseByPackages && !model.presentations.isEmpty {
            brandMenu(selection: $model.selectedPresentationId, includeNone: false)

            VStack(alignment: .leading, spacing: Spacing.xs) {
                Stepper("Paquetes: \(model.packages)", value: $model.packages, in: 1...99)
                    .font(.body.weight(.semibold))
                    .monospacedDigit()
                    .padding(.horizontal, 18)
                    .frame(minHeight: 56)
                    .background(.surfaceInput, in: .rect(cornerRadius: Radius.card))
                    .overlay {
                        RoundedRectangle(cornerRadius: Radius.card)
                            .strokeBorder(.borderInput, lineWidth: 1.5)
                    }

                if let eq = model.packagesEquivalentText {
                    Text(eq)
                        .font(.subheadline)
                        .monospacedDigit()
                        .foregroundStyle(.inkMuted)
                        .padding(.horizontal, Spacing.xs)
                }
            }
        } else {
            VStack(alignment: .leading, spacing: Spacing.md) {
                KitchenTextField(
                    label: String(localized: "Cantidad"),
                    text: $model.quantityText,
                    keyboard: .decimalPad
                )

                InventoryUnitPicker(
                    options: model.unitOptions,
                    selectedUnitId: $model.selectedUnitId
                )
            }

            brandMenu(selection: $model.bulkPresentationId, includeNone: true)
        }

        if let tip = purchaseTips.currentTip as? PurchaseStoreTip {
            TipView(tip)
                .tipBackground(.surfaceCard)
        }

        StorePickerField(
            selection: Binding(
                get: { model.supplier },
                set: { model.chooseSupplier($0) }
            ),
            store: store
        )

        KitchenTextField(
            label: String(localized: "¿Cuánto pagaste en total?"),
            text: $model.totalPriceText,
            keyboard: .decimalPad
        )

        KitchenTextField(
            label: String(localized: "Nota"),
            text: $model.noteText
        )

        Text("Para guardar el precio y el gasto usa la lista de compras en Pedidos.")
            .font(.footnote)
            .foregroundStyle(.inkMuted)
            .padding(.horizontal, Spacing.xs)
    }

    // MARK: - Ajustes

    @ViewBuilder
    private var adjustFields: some View {
        TipView(AdjustTip())
            .tipBackground(.surfaceCard)

        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text("Motivo")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.inkPrimary)

            if dynamicTypeSize.isAccessibilitySize {
                Picker("Motivo", selection: $model.adjustKind) {
                    Text("Merma").tag(StockMovementKind.waste)
                    Text("Lo usé fuera de la app").tag(StockMovementKind.externalUse)
                    Text("Ajuste").tag(StockMovementKind.adjustment)
                }
                .pickerStyle(.menu)
                .tint(Color.accentColor)
            } else {
                Picker("Motivo", selection: $model.adjustKind) {
                    Text("Merma").tag(StockMovementKind.waste)
                    Text("Lo usé fuera de la app").tag(StockMovementKind.externalUse)
                    Text("Ajuste").tag(StockMovementKind.adjustment)
                }
                .pickerStyle(.segmented)
            }
        }

        if model.adjustKind == .adjustment {
            Picker("Qué pasó", selection: $model.adjustDirection) {
                Text("Faltó").tag(KitchenData.AdjustmentDirection.subtract)
                Text("Sobró").tag(KitchenData.AdjustmentDirection.add)
            }
            .pickerStyle(.segmented)
        }

        if !model.presentations.isEmpty {
            adjustSourceMenu
        }

        VStack(alignment: .leading, spacing: Spacing.md) {
            KitchenTextField(
                label: String(localized: "Cantidad"),
                text: $model.quantityText,
                keyboard: .decimalPad
            )

            InventoryUnitPicker(
                options: model.unitOptions,
                selectedUnitId: $model.selectedUnitId
            )
        }

        if let result = model.adjustResultText {
            Text("Después tendrías \(result)")
                .font(.subheadline)
                .monospacedDigit()
                .foregroundStyle(.inkMuted)
                .padding(.horizontal, Spacing.xs)
        }

        KitchenTextField(
            label: String(localized: "Comentario"),
            text: $model.noteText
        )

        Text(model.commentPlaceholder)
            .font(.footnote)
            .foregroundStyle(.inkMuted)
            .padding(.horizontal, Spacing.xs)
    }

    private var adjustSourceMenu: some View {
        let selection = $model.adjustPresentationId
        let options: [String?] = [nil] + model.presentations.map { Optional($0.id) }
        let selectedLabel = model.adjustSourceLabel(selection.wrappedValue)

        return VStack(alignment: .leading, spacing: Spacing.sm) {
            Text("¿De qué fuente?")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.inkPrimary)

            Menu {
                ForEach(options, id: \.self) { option in
                    Button {
                        selection.wrappedValue = option
                    } label: {
                        if selection.wrappedValue == option {
                            Label(model.adjustSourceLabel(option), systemImage: "checkmark")
                        } else {
                            Text(model.adjustSourceLabel(option))
                        }
                    }
                }
            } label: {
                HStack(spacing: Spacing.sm) {
                    Text(selectedLabel)
                        .font(.body)
                        .foregroundStyle(.inkPrimary)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: Spacing.sm)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.inkMuted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .accessibilityLabel("Fuente del ajuste: \(selectedLabel)")
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 18)
            .frame(minHeight: 56)
            .background(.surfaceInput, in: .rect(cornerRadius: Radius.card))
            .overlay {
                RoundedRectangle(cornerRadius: Radius.card)
                    .strokeBorder(.borderInput, lineWidth: 1.5)
            }
        }
    }

    // MARK: - Conteo

    @ViewBuilder
    private var countFields: some View {
        if let tip = countTips.currentTip as? CountGuidedTip {
            TipView(tip)
                .tipBackground(.surfaceCard)
        }

        VStack(alignment: .leading, spacing: Spacing.md) {
            Text("¿Cuánto hay de cada uno?")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.inkPrimary)

            inProcessNotice

            ForEach($model.countRows) { $row in
                if row.id == firstBrandRowId, let tip = countTips.currentTip as? CountPackagesTip {
                    TipView(tip)
                        .tipBackground(.surfaceCard)
                }
                countRowView($row)
            }

            if model.countHasApproximateRow {
                Text("Lo que escribas se guarda como la cuenta real de esa marca.")
                    .font(.footnote)
                    .foregroundStyle(.inkMuted)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, Spacing.xs)
            }

            Text(model.countTotalText)
                .font(.headline.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(.accentTextDeep)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 18)
                .padding(.vertical, Spacing.md)
                .background(.accentSoft, in: .rect(cornerRadius: Radius.card))
                .accessibilityLabel(model.countTotalText)

            Text("La app cree que tienes \(model.expectedOnHandText)")
                .font(.subheadline)
                .monospacedDigit()
                .foregroundStyle(.inkMuted)
                .padding(.horizontal, Spacing.xs)

            if let summary = model.differenceSummaryText {
                sourcesSection(summary: summary)
            }
        }
        .animation(Motion.animation(Motion.content, reduceMotion: reduceMotion), value: model.sourceLines.count)
        .animation(Motion.animation(Motion.content, reduceMotion: reduceMotion), value: model.differenceSign)
        .onChange(of: model.differenceSign) { model.syncSourcesToDifference() }

        KitchenTextField(
            label: String(localized: "Nota"),
            text: $model.noteText
        )
    }

    @ViewBuilder
    private var inProcessNotice: some View {
        let notices = model.inProcessOrderNotices
        if !notices.isEmpty {
            let shown = Array(notices.prefix(3))
            let lines = shown.map { model.inProcessLineText($0) }
            let title = String(localized: "Pedidos en proceso usan este ingrediente")
            VStack(alignment: .leading, spacing: Spacing.sm) {
                HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
                    Image(systemName: "info.circle")
                        .foregroundStyle(.accentTextDeep)
                        .accessibilityHidden(true)
                    Text(title)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.accentTextDeep)
                        .fixedSize(horizontal: false, vertical: true)
                }
                ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                    Text(line)
                        .font(.footnote)
                        .foregroundStyle(.inkPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if notices.count > 3 {
                    Text("y \(notices.count - 3) más")
                        .font(.footnote)
                        .foregroundStyle(.inkPrimary)
                }
                if let sentence = model.inProcessConsumedSentence {
                    Text(sentence)
                        .font(.footnote)
                        .foregroundStyle(.inkPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let sentence = model.inProcessPendingSentence {
                    Text(sentence)
                        .font(.footnote)
                        .foregroundStyle(.inkPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Spacing.md)
            .background(.accentSoft, in: .rect(cornerRadius: Radius.card))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(inProcessSpokenText(title: title, lines: lines, total: notices.count))
        }
    }

    /// Texto que lee VoiceOver del aviso (armado por partes para que el compilador lo tipe rápido).
    private func inProcessSpokenText(title: String, lines: [String], total: Int) -> String {
        var parts: [String] = [title]
        parts.append(contentsOf: lines)
        if total > 3 {
            parts.append(String(localized: "y \(total - 3) más"))
        }
        if let sentence = model.inProcessConsumedSentence {
            parts.append(sentence)
        }
        if let sentence = model.inProcessPendingSentence {
            parts.append(sentence)
        }
        return parts.joined(separator: ". ")
    }

    @ViewBuilder
    private func sourcesSection(summary: String) -> some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text("¿De dónde sale la diferencia?")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.inkPrimary)
                .accessibilityAddTraits(.isHeader)

            Text(summary)
                .font(.headline.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(.inkPrimary)

            if let tip = countTips.currentTip as? CountDifferenceTip {
                TipView(tip)
                    .tipBackground(.surfaceCard)
            }

            Text("Opcional. Explica de dónde sale; lo que no expliques queda como diferencia sin explicar.")
                .font(.footnote)
                .foregroundStyle(.inkMuted)
                .fixedSize(horizontal: false, vertical: true)

            if model.differenceSign > 0, model.inProcessConsumedTotal > 0 {
                Text("Si el extra es producto separado para un pedido en proceso, quítalo del conteo en vez de explicarlo aquí.")
                    .font(.footnote)
                    .foregroundStyle(.inkMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }

            ForEach($model.sourceLines) { $line in
                sourceLineRow($line)
            }

            Button {
                model.addSourceLine()
            } label: {
                Label("Agregar origen", systemImage: "plus")
                    .font(.subheadline.weight(.semibold))
                    .frame(minHeight: 44, alignment: .leading)
                    .contentShape(.rect)
            }
            .tint(Color.accentColor)

            Text(model.unexplainedText)
                .font(.headline.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(.accentTextDeep)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 18)
                .padding(.vertical, Spacing.md)
                .background(.accentSoft, in: .rect(cornerRadius: Radius.card))
                .accessibilityLabel(model.unexplainedText)

            if let warning = model.sourcesWarningText {
                Text(warning)
                    .font(.subheadline)
                    .foregroundStyle(.warningText)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, Spacing.xs)
            }
        }
    }

    @ViewBuilder
    private func sourceLineRow(_ line: Binding<SourceLine>) -> some View {
        let current = line.wrappedValue
        let brandLabel = model.brandName(forId: current.presentationId) ?? String(localized: "A granel o sin marca")

        VStack(alignment: .leading, spacing: Spacing.sm) {
            Picker("Motivo", selection: line.reason) {
                ForEach(model.availableSourceReasons, id: \.self) { reason in
                    Text(reason.displayName).tag(reason)
                }
            }
            .pickerStyle(.menu)
            .accessibilityLabel("Motivo: \(current.reason.displayName)")
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 18)
            .frame(minHeight: 56)
            .background(.surfaceInput, in: .rect(cornerRadius: Radius.card))
            .overlay {
                RoundedRectangle(cornerRadius: Radius.card)
                    .strokeBorder(.borderInput, lineWidth: 1.5)
            }

            Picker("Origen", selection: line.presentationId) {
                Text("A granel o sin marca").tag(String?.none)
                ForEach(model.presentations) { presentation in
                    Text(presentation.brand).tag(Optional(presentation.id))
                }
            }
            .pickerStyle(.menu)
            .accessibilityLabel("Origen: \(brandLabel)")
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 18)
            .frame(minHeight: 56)
            .background(.surfaceInput, in: .rect(cornerRadius: Radius.card))
            .overlay {
                RoundedRectangle(cornerRadius: Radius.card)
                    .strokeBorder(.borderInput, lineWidth: 1.5)
            }

            let amountControls = VStack(alignment: .leading, spacing: Spacing.sm) {
                KitchenTextField(
                    label: String(localized: "Cantidad"),
                    text: line.quantityText,
                    keyboard: .decimalPad
                )
                InventoryUnitPicker(
                    options: model.unitOptions,
                    selectedUnitId: line.unitId
                )
            }
            amountControls

            Button(role: .destructive) {
                model.removeSourceLine(id: current.id)
            } label: {
                Text("Quitar")
                    .font(.footnote.weight(.semibold))
            }
            .accessibilityLabel("Quitar este origen")
        }
        .padding(Spacing.md)
        .overlay {
            RoundedRectangle(cornerRadius: Radius.card)
                .strokeBorder(.borderInput, lineWidth: 1)
        }
    }

    @ViewBuilder
    private func countRowView(_ row: Binding<CountRow>) -> some View {
        let current = row.wrappedValue
        let isBrand = current.presentationId != nil
        let difference = model.rowDifferenceText(current)

        VStack(alignment: .leading, spacing: Spacing.sm) {
            let sourceTitle = VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(model.rowName(current))
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(model.rowExpectedText(current))
                    .font(.subheadline)
                    .monospacedDigit()
                    .foregroundStyle(.inkMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(model.rowAccessibilityLabel(current))

            let hasInput = model.rowHasInput(current)
            let shortcut = Button {
                if hasInput {
                    model.clearRow(rowId: current.id)
                } else {
                    model.setRowEqualToExpected(rowId: current.id)
                }
            } label: {
                Text(hasInput ? String(localized: "Borrar") : String(localized: "Igual"))
                    .font(.subheadline.weight(.semibold))
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(.rect)
            }
            .tint(Color.accentColor)
            .accessibilityLabel(hasInput
                ? String(localized: "Borrar lo escrito de \(model.rowBrandName(current))")
                : String(localized: "Dejar \(model.rowBrandName(current)) igual a lo esperado"))

            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    sourceTitle
                    shortcut
                }
            } else {
                HStack(alignment: .top, spacing: Spacing.sm) {
                    sourceTitle
                    Spacer(minLength: Spacing.sm)
                    shortcut
                }
            }

            if isBrand {
                countPackagesControls(row)
            }

            let looseControls = VStack(alignment: .leading, spacing: Spacing.sm) {
                CountAmountField(
                    label: isBrand ? String(localized: "Más suelto") : String(localized: "Hay"),
                    prompt: model.loosePlaceholder(current),
                    text: row.quantityText
                )
                InventoryUnitPicker(
                    options: model.unitOptions,
                    selectedUnitId: row.unitId
                )
            }
            looseControls

            if isBrand, let summary = model.rowSummaryText(current) {
                Text(summary)
                    .font(.subheadline)
                    .monospacedDigit()
                    .foregroundStyle(.inkMuted)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityHidden(true)
            }

            if let difference {
                Text(difference)
                    .font(.subheadline.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(.accentTextDeep)
                    .accessibilityHidden(true)
            }

            if model.rowWroteZero(current) {
                let zeroWarning = Text("Escribiste 0: se guardará que ya no tienes \(model.rowBrandName(current)).")
                    .font(.subheadline)
                    .foregroundStyle(.warningText)
                    .fixedSize(horizontal: false, vertical: true)
                let undo = Button {
                    model.clearRow(rowId: current.id)
                } label: {
                    Text("Deshacer")
                        .font(.subheadline.weight(.semibold))
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(.rect)
                }
                .tint(Color.accentColor)
                .accessibilityLabel("Deshacer el cero de \(model.rowBrandName(current))")
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        zeroWarning
                        undo
                    }
                } else {
                    HStack(alignment: .center, spacing: Spacing.sm) {
                        zeroWarning
                        Spacer(minLength: Spacing.sm)
                        undo
                    }
                }
            }
        }
        .padding(Spacing.md)
        .overlay {
            RoundedRectangle(cornerRadius: Radius.card)
                .strokeBorder(.borderInput, lineWidth: 1)
        }
    }

    @ViewBuilder
    private func countPackagesControls(_ row: Binding<CountRow>) -> some View {
        let current = row.wrappedValue
        let brandName = model.rowBrandName(current)

        let controls = HStack(spacing: Spacing.md) {
            Button {
                model.stepPackages(rowId: current.id, by: -0.5)
            } label: {
                Image(systemName: "minus.circle.fill")
                    .font(.title2)
            }
            .accessibilityLabel("Medio paquete menos")

            TextField("", text: row.packagesText, prompt: Text(model.packagesPlaceholder(current)))
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.center)
                .font(.body.weight(.semibold))
                .monospacedDigit()
                .frame(minWidth: 64, minHeight: 44)
                .background(.surfaceInput, in: .rect(cornerRadius: Radius.card))
                .accessibilityLabel("Paquetes de \(brandName), \(current.packagesText)")

            Button {
                model.stepPackages(rowId: current.id, by: 0.5)
            } label: {
                Image(systemName: "plus.circle.fill")
                    .font(.title2)
            }
            .accessibilityLabel("Medio paquete más")

            Text(current.packagesText == "1" ? String(localized: "paquete") : String(localized: "paquetes"))
                .font(.subheadline)
                .foregroundStyle(.inkMuted)
        }
        .tint(Color.accentColor)

        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text("Paquetes")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.inkPrimary)
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: Spacing.sm) { controls }
            } else {
                controls
            }
        }
    }

    // MARK: - Fecha

    private var dateField: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text("Cuándo")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.inkPrimary)

            DatePicker(
                "Cuándo",
                selection: $model.occurredAt,
                displayedComponents: [.date, .hourAndMinute]
            )
            .datePickerStyle(.compact)
            .labelsHidden()
            .environment(\.locale, KitchenLocale.locale)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 18)
            .frame(minHeight: 56)
            .background(.surfaceInput, in: .rect(cornerRadius: Radius.card))
            .overlay {
                RoundedRectangle(cornerRadius: Radius.card)
                    .strokeBorder(.borderInput, lineWidth: 1.5)
            }
        }
    }
}

// MARK: - Campo de cantidad del conteo (con sugerencia)

/// Igual que `KitchenTextField`, pero con una sugerencia en color tenue cuando está vacío.
private struct CountAmountField: View {
    let label: String
    let prompt: String
    @Binding var text: String

    @FocusState private var isFocused: Bool
    @ScaledMetric(relativeTo: .body) private var minHeight: CGFloat = 56

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text(label)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.inkPrimary)
                .accessibilityHidden(true)

            TextField("", text: $text, prompt: Text(prompt).foregroundStyle(.inkMuted))
                .font(.body)
                .foregroundStyle(.inkPrimary)
                .keyboardType(.decimalPad)
                .focused($isFocused)
                .padding(.horizontal, 18)
                .frame(minHeight: minHeight)
                .background(.surfaceInput, in: .rect(cornerRadius: Radius.card))
                .overlay {
                    RoundedRectangle(cornerRadius: Radius.card)
                        .strokeBorder(isFocused ? Color.accentColor : Color.borderInput, lineWidth: isFocused ? 2 : 1.5)
                }
                .accessibilityLabel(label)
        }
    }
}

// MARK: - Previews

#if DEBUG
#Preview("Compra - Claro") {
    StockMovementSheet(ingredientId: "ing-harina", mode: .purchase, store: .preview())
}

#Preview("Ajustes - Claro") {
    StockMovementSheet(ingredientId: "ing-harina", mode: .adjust, store: .preview())
}

private func makeCountSourcesPreview() -> (StockMovementModel, LocalStore) {
    var data = KitchenData.previewSample
    _ = try? data.recordCount(ingredientId: "ing-harina", counted: "500")
    let store = LocalStore.preview(data)
    let model = StockMovementModel(ingredientId: "ing-harina", mode: .count, store: store)
    if let idx = model.countRows.firstIndex(where: { $0.presentationId == nil }) {
        model.countRows[idx].quantityText = "520"
    }
    model.sourceLines = [
        SourceLine(reason: .givenExtra, presentationId: nil, quantityText: "10", unitId: model.unitOptions.defaultUnitId),
        SourceLine(reason: .leftover, presentationId: "pres-selecta", quantityText: "10", unitId: model.unitOptions.defaultUnitId)
    ]
    return (model, store)
}

#Preview("Contar con orígenes - Claro") {
    let (model, store) = makeCountSourcesPreview()
    StockMovementSheet(model: model, store: store)
}

private func makeGuidedCountPreview() -> (StockMovementModel, LocalStore) {
    var data = KitchenData.previewSample
    _ = try? data.recordPurchase(ingredientId: "ing-harina", presentationId: "pres-selecta", packages: 1, totalCents: 2300)
    _ = try? data.recordPurchase(ingredientId: "ing-harina", presentationId: nil, quantity: "100", unitId: nil, totalCents: nil)
    let store = LocalStore.preview(data)
    let model = StockMovementModel(ingredientId: "ing-harina", mode: .count, store: store)
    if let idx = model.countRows.firstIndex(where: { $0.presentationId == "pres-selecta" }) {
        model.countRows[idx].quantityText = "520"
    }
    return (model, store)
}

#Preview("Conteo guiado con marcas y a granel - Claro") {
    let (model, store) = makeGuidedCountPreview()
    StockMovementSheet(model: model, store: store)
}

private func makePackagesPlusLoosePreview() -> (StockMovementModel, LocalStore) {
    let (model, store) = makeGuidedCountPreview()
    if let idx = model.countRows.firstIndex(where: { $0.presentationId == "pres-selecta" }) {
        model.countRows[idx].quantityText = "200"
        model.countRows[idx].packagesText = "2"
    }
    return (model, store)
}

#Preview("Conteo con paquetes y suelto - Claro") {
    let (model, store) = makePackagesPlusLoosePreview()
    StockMovementSheet(model: model, store: store)
}

private func makeWroteZeroPreview() -> (StockMovementModel, LocalStore) {
    let (model, store) = makeGuidedCountPreview()
    if let idx = model.countRows.firstIndex(where: { $0.presentationId == "pres-selecta" }) {
        model.countRows[idx].quantityText = ""
        model.countRows[idx].packagesText = "0"
    }
    return (model, store)
}

#Preview("Conteo con Escribiste 0 - Claro") {
    let (model, store) = makeWroteZeroPreview()
    StockMovementSheet(model: model, store: store)
}

private func makeInProcessOrdersPreview() -> (StockMovementModel, LocalStore) {
    var data = KitchenData.previewSample
    _ = try? data.recordPurchase(ingredientId: "ing-harina", presentationId: nil, quantity: "2000", unitId: nil, totalCents: nil)
    _ = try? data.updateOrder(id: "ord-1", status: .enProceso)
    _ = try? data.consumeOrderStock(orderId: "ord-1")
    let store = LocalStore.preview(data)
    let model = StockMovementModel(ingredientId: "ing-harina", mode: .count, store: store)
    return (model, store)
}

#Preview("Contar con pedidos en proceso - Claro") {
    let (model, store) = makeInProcessOrdersPreview()
    StockMovementSheet(model: model, store: store)
}

#Preview("Contar - AX3") {
    StockMovementSheet(ingredientId: "ing-harina", mode: .count, store: .preview())
        .dynamicTypeSize(.accessibility3)
}
#endif
