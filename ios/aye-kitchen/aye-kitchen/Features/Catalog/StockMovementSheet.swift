import SwiftUI
import KitchenDomain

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
                            Text(isInMore ? (selectedUnit.map(unitDisplayLabel) ?? "Más unidades") : "Más unidades")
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

    init(ingredientId: String, mode: StockMovementModel.Mode, store: LocalStore = .shared) {
        self._model = State(initialValue: StockMovementModel(
            ingredientId: ingredientId,
            mode: mode,
            store: store
        ))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.xl) {
                    switch model.mode {
                    case .purchase:
                        purchaseFields
                    case .out:
                        outFields
                    case .count:
                        countFields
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
                        if model.save() {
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
            }
            .keyboardDismissable()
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
        }
    }

    // MARK: - Compra

    @ViewBuilder
    private var purchaseFields: some View {
        if !model.presentations.isEmpty {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                Text("Marca")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.inkPrimary)

                Picker("Marca", selection: $model.selectedPresentationId) {
                    ForEach(model.presentations) { presentation in
                        Text(model.presentationOptionLabel(presentation))
                            .tag(Optional(presentation.id))
                    }
                    Text("Sin marca").tag(Optional<String>.none)
                }
                .pickerStyle(.menu)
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

        if model.selectedPresentationId != nil {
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
                    label: "Cantidad",
                    text: $model.quantityText,
                    keyboard: .decimalPad
                )

                InventoryUnitPicker(
                    options: model.unitOptions,
                    selectedUnitId: $model.selectedUnitId
                )
            }
        }

        KitchenTextField(
            label: "¿Cuánto pagaste en total?",
            text: $model.totalPriceText,
            keyboard: .decimalPad
        )

        KitchenTextField(
            label: "Nota",
            text: $model.noteText
        )

        Text("Para guardar el precio y el gasto usa la lista de compras en Pedidos.")
            .font(.footnote)
            .foregroundStyle(.inkMuted)
            .padding(.horizontal, Spacing.xs)
    }

    // MARK: - Salida

    @ViewBuilder
    private var outFields: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text("Motivo")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.inkPrimary)

            if dynamicTypeSize.isAccessibilitySize {
                Picker("Motivo", selection: $model.outKind) {
                    Text("Lo usé para otra cosa").tag(StockMovementKind.externalUse)
                    Text("Se echó a perder").tag(StockMovementKind.waste)
                }
                .pickerStyle(.menu)
                .tint(Color.accentColor)
            } else {
                Picker("Motivo", selection: $model.outKind) {
                    Text("Lo usé para otra cosa").tag(StockMovementKind.externalUse)
                    Text("Se echó a perder").tag(StockMovementKind.waste)
                }
                .pickerStyle(.segmented)
            }
        }

        VStack(alignment: .leading, spacing: Spacing.md) {
            KitchenTextField(
                label: "Cantidad",
                text: $model.quantityText,
                keyboard: .decimalPad
            )

            InventoryUnitPicker(
                options: model.unitOptions,
                selectedUnitId: $model.selectedUnitId
            )
        }

        KitchenTextField(
            label: "¿Para qué?",
            text: $model.noteText
        )
    }

    // MARK: - Conteo

    @ViewBuilder
    private var countFields: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            KitchenTextField(
                label: "¿Cuánto tienes ahora?",
                text: $model.quantityText,
                keyboard: .decimalPad
            )

            InventoryUnitPicker(
                options: model.unitOptions,
                selectedUnitId: $model.selectedUnitId
            )

            Text("La app cree que tienes \(model.expectedOnHandText). Guardamos la diferencia.")
                .font(.subheadline)
                .monospacedDigit()
                .foregroundStyle(.inkMuted)
                .padding(.horizontal, Spacing.xs)
        }

        KitchenTextField(
            label: "Nota",
            text: $model.noteText
        )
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
            .environment(\.locale, Locale(identifier: "es_MX"))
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

// MARK: - Previews

#if DEBUG
#Preview("Compra - Claro") {
    StockMovementSheet(ingredientId: "ing-harina", mode: .purchase, store: .preview())
}

#Preview("Salida - Claro") {
    StockMovementSheet(ingredientId: "ing-harina", mode: .out, store: .preview())
}

#Preview("Contar - AX3") {
    StockMovementSheet(ingredientId: "ing-harina", mode: .count, store: .preview())
        .dynamicTypeSize(.accessibility3)
}
#endif
