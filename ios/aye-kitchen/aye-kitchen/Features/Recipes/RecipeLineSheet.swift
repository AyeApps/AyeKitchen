import SwiftUI
import KitchenDomain

/// Hoja de línea según el artboard "Agregar ingrediente — iPhone".
/// Permite capturar cantidad, unidad, pregunta de equivalencia si aplica, y marca/precio.
struct RecipeLineSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var model: RecipeLineModel
    let onSave: @MainActor @Sendable (RecipeEditorLine) -> Void

    @ScaledMetric(relativeTo: .title2) private var stepperHeight: CGFloat = 56

    init(
        target: LineTarget,
        existingLine: RecipeEditorLine? = nil,
        allUnits: [KitchenUnit],
        store: LocalStore = .shared,
        onSave: @escaping @MainActor @Sendable (RecipeEditorLine) -> Void
    ) {
        _model = State(initialValue: RecipeLineModel(
            target: target,
            existingLine: existingLine,
            allUnits: allUnits,
            store: store
        ))
        self.onSave = onSave
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.section) {
                    titleSection
                    stepperSection
                    unitSection

                    if !model.isUnitConvertible {
                        equivalenceCard
                    }

                    if case .ingredient = model.target {
                        priceSection
                    }

                    summaryAndActionSection
                }
                .padding(Spacing.xl)
            }
            .keyboardDismissable()
            .background(.canvasBackground)
            .navigationTitle(model.target.name)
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
        }
    }

    // MARK: - Secciones

    private var titleSection: some View {
        Text("¿Cuánta \(model.target.name.lowercased()) lleva?")
            .font(.title2.weight(.heavy))
            .foregroundStyle(.inkPrimary)
    }

    private var stepperSection: some View {
        HStack(spacing: Spacing.md) {
            Button {
                model.decrementQuantity()
            } label: {
                Image(systemName: "minus")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(.inkPrimary)
                    .frame(width: stepperHeight, height: stepperHeight)
                    .background(.surfaceCard, in: .rect(cornerRadius: Radius.primaryButton))
                    .overlay {
                        RoundedRectangle(cornerRadius: Radius.primaryButton)
                            .strokeBorder(.borderInput, lineWidth: 1.5)
                    }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Restar cantidad")

            TextField("", text: $model.quantityText)
                .keyboardType(.decimalPad)
                .font(.title2.weight(.heavy).monospacedDigit())
                .multilineTextAlignment(.center)
                .foregroundStyle(.inkPrimary)
                .frame(height: stepperHeight)
                .background(.surfaceInput, in: .rect(cornerRadius: Radius.primaryButton))
                .overlay {
                    RoundedRectangle(cornerRadius: Radius.primaryButton)
                        .strokeBorder(.borderInput, lineWidth: 1.5)
                }
                .accessibilityLabel("Cantidad")

            Button {
                model.incrementQuantity()
            } label: {
                Image(systemName: "plus")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(.inkPrimary)
                    .frame(width: stepperHeight, height: stepperHeight)
                    .background(.surfaceCard, in: .rect(cornerRadius: Radius.primaryButton))
                    .overlay {
                        RoundedRectangle(cornerRadius: Radius.primaryButton)
                            .strokeBorder(.borderInput, lineWidth: 1.5)
                    }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Sumar cantidad")
        }
    }

    @ViewBuilder
    private var unitSection: some View {
        if dynamicTypeSize.isAccessibilitySize {
            Picker("Unidad: \(model.selectedUnit.map(unitDisplayLabel) ?? "")", selection: $model.selectedUnitId) {
                ForEach(model.availableUnits) { unit in
                    Text(unitDisplayLabel(for: unit)).tag(unit.id)
                }
            }
            .pickerStyle(.menu)
            .font(.body.weight(.bold))
            .tint(Color.accentColor)
            .accessibilityLabel("Unidad: \(model.selectedUnit.map(unitDisplayLabel) ?? "")")
        } else {
            HStack(spacing: Spacing.sm) {
                Picker("Unidad", selection: $model.selectedUnitId) {
                    ForEach(model.primaryUnits) { unit in
                        Text(unitDisplayLabel(for: unit)).tag(unit.id)
                    }
                }
                .pickerStyle(.segmented)

                if !model.moreUnits.isEmpty {
                    Menu {
                        ForEach(model.moreUnits) { unit in
                            Button(unitDisplayLabel(for: unit)) {
                                model.selectedUnitId = unit.id
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text(model.isUnitInMore ? (model.selectedUnit.map(unitDisplayLabel) ?? String(localized: "Más")) : String(localized: "Más"))
                                .font(.subheadline.weight(.semibold))
                            Image(systemName: "chevron.down")
                                .font(.caption2.weight(.bold))
                        }
                        .foregroundStyle(model.isUnitInMore ? Color.accentInk : Color.accentColor)
                        .padding(.horizontal, 12)
                        .frame(height: 32)
                        .background(model.isUnitInMore ? .accentFill : .accentSoft, in: .capsule)
                    }
                }
            }
        }
    }

    private var equivalenceCard: some View {
        let basePlural: String = switch model.target.baseUnit {
        case .g: String(localized: "gramos")
        case .ml: String(localized: "mililitros")
        case .pz: String(localized: "piezas")
        }
        let unitName = model.selectedUnit.map(unitDisplayLabel) ?? String(localized: "unidad")
        let isPerPiece = ConversionDisplay.isPerPiece(model.target.baseUnit)

        let leftLabel = isPerPiece ? String(localized: "1 pieza =") : String(localized: "1 \(unitName) =")
        let rightLabel = isPerPiece ? unitName : basePlural
        let accessibilityLabelText = isPerPiece
            ? String(localized: "Equivalencia en \(unitName)")
            : String(localized: "Equivalencia en \(basePlural)")

        return HStack(alignment: .top, spacing: Spacing.md) {
            Image(systemName: "info.circle")
                .font(.title3)
                .foregroundStyle(Color.accentColor)
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: Spacing.md) {
                Text(equivalenceQuestionText(
                    ingredientName: model.target.name,
                    baseUnit: model.target.baseUnit,
                    unitName: unitName
                ))
                .font(.subheadline)
                .foregroundStyle(.inkPrimary)
                .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: Spacing.sm) {
                    Text(leftLabel)
                        .font(.body.weight(.bold))
                        .foregroundStyle(.inkPrimary)

                    TextField("", text: $model.equivalenceQuantity)
                        .keyboardType(.decimalPad)
                        .font(.body.weight(.bold).monospacedDigit())
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.inkPrimary)
                        .padding(.horizontal, Spacing.sm)
                        .frame(width: 90, height: 44)
                        .background(.surfaceInput, in: .rect(cornerRadius: Radius.control))
                        .overlay {
                            RoundedRectangle(cornerRadius: Radius.control)
                                .strokeBorder(Color.accentColor, lineWidth: 1.5)
                        }
                        .accessibilityLabel(accessibilityLabelText)

                    Text(rightLabel)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.inkPrimary)
                }
            }
        }
        .softCard()
    }

    private var priceSection: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text("Precio que usamos")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.inkPrimary)

            if model.presentations.isEmpty {
                Text("Todavía no tiene precio. Agrégalo en Catálogo.")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.warningText)
                    .padding(.vertical, Spacing.xs)
            } else if let presentation = model.currentOrPinnedPresentation {
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(model.presentationTitle(presentation))
                            .font(.body.weight(.bold))
                            .foregroundStyle(.inkPrimary)

                        Text(model.presentationSubtitle(presentation))
                            .font(.subheadline)
                            .foregroundStyle(.inkMuted)
                    }

                    Spacer()

                    Menu("Cambiar") {
                        Button("Usar siempre el más reciente") {
                            model.pinnedPresentationId = nil
                        }

                        ForEach(model.presentations) { p in
                            let priceText = p.latestPriceCents != nil ? Money.format(cents: p.latestPriceCents!) : String(localized: "sin precio")
                            Button("\(p.brand) (\(priceText))") {
                                model.pinnedPresentationId = p.id
                            }
                        }
                    }
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.tint)
                }
                .padding(Spacing.md)
                .background(.surfaceCard, in: .rect(cornerRadius: Radius.card))
                .overlay {
                    RoundedRectangle(cornerRadius: Radius.card)
                        .strokeBorder(.borderLine, lineWidth: 1)
                }
            }
        }
    }

    private var summaryAndActionSection: some View {
        VStack(spacing: Spacing.lg) {
            if let errorMessage = model.errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.warningText)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(Spacing.md)
                    .background(.warningSoft, in: .rect(cornerRadius: Radius.control))
            }

            HStack(alignment: .firstTextBaseline) {
                Text(model.conversionSummaryText)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.inkMuted)

                Spacer()

                if let cost = model.estimatedCostText {
                    Text(cost)
                        .font(.title3.weight(.heavy))
                        .monospacedDigit()
                        .foregroundStyle(.inkPrimary)
                }
            }

            Button {
                do {
                    let line = try model.saveLine()
                    onSave(line)
                    dismiss()
                } catch {
                    model.errorMessage = userFacingRecipeError(error)
                }
            } label: {
                if model.isSavingEquivalence {
                    ProgressView()
                        .tint(.accentInk)
                } else {
                    Text(model.existingLine != nil ? String(localized: "Guardar cambios") : String(localized: "Agregar a la receta"))
                }
            }
            .buttonStyle(.kitchenPrimary)
            .disabled(!model.canSave)
        }
        .padding(.top, Spacing.sm)
    }
}

// MARK: - Previews

#if DEBUG
#Preview("Harina con Pregunta de Equivalencia") {
    let previewStore = LocalStore.preview()
    let harina = previewStore.data.ingredients.first(where: { $0.id == "ing-harina" })!

    RecipeLineSheet(
        target: .ingredient(harina),
        allUnits: previewStore.data.availableKitchenUnits(),
        store: previewStore
    ) { _ in }
}

#Preview("Harina - Accesibilidad AX3") {
    let previewStore = LocalStore.preview()
    let harina = previewStore.data.ingredients.first(where: { $0.id == "ing-harina" })!

    RecipeLineSheet(
        target: .ingredient(harina),
        allUnits: previewStore.data.availableKitchenUnits(),
        store: previewStore
    ) { _ in }
    .dynamicTypeSize(.accessibility3)
}
#endif
