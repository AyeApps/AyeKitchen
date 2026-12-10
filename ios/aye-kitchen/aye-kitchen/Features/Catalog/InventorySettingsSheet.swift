import SwiftUI
import KitchenDomain
import Observation

@Observable final class InventorySettingsModel {
    let ingredientId: String
    private let store: LocalStore

    var minStockText: String = ""
    var selectedUnitId: String = ""
    var wastePercentText: String = ""
    var errorMessage: String?

    init(ingredientId: String, store: LocalStore = .shared) {
        self.ingredientId = ingredientId
        self.store = store

        if let ing = store.data.ingredients.first(where: { $0.id == ingredientId && $0.isActive }) {
            let options = InventoryUnitOptions(ingredient: ing, availableUnits: store.data.availableUnits())
            self.selectedUnitId = options.defaultUnitId
            self.minStockText = ing.minStock ?? ""
            if let waste = ing.wastePercent {
                self.wastePercentText = "\(waste)"
            }
        }
    }

    var ingredient: Ingredient? {
        store.data.ingredients.first(where: { $0.id == ingredientId && $0.isActive })
    }

    var unitOptions: InventoryUnitOptions {
        guard let ingredient else {
            return InventoryUnitOptions(
                ingredient: Ingredient(
                    id: ingredientId,
                    name: "",
                    baseUnit: .g,
                    createdAt: Date(),
                    updatedAt: Date()
                ),
                availableUnits: []
            )
        }
        return InventoryUnitOptions(ingredient: ingredient, availableUnits: store.data.availableUnits())
    }

    var parsedWastePercent: Int? {
        let trimmed = wastePercentText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return Int(trimmed)
    }

    /// Ejemplo en vivo con 100 / (100 - w) en Decimal; no se guarda.
    var wasteExampleText: String? {
        guard let ingredient,
              let w = parsedWastePercent,
              w >= 1 && w <= 90 else {
            return nil
        }
        let sampleAmount: Decimal = ingredient.baseUnit == .pz ? 100 : 1000
        var raw = (sampleAmount * Decimal(100)) / Decimal(100 - w)
        var rounded = Decimal()
        NSDecimalRound(&rounded, &raw, 0, .plain)

        let sampleFormatted = Quantity.format(Qty.text(sampleAmount))
        let grossFormatted = Quantity.format(Qty.text(rounded))
        let unit = ingredient.baseUnit.symbol
        return String(localized: "Para usar \(sampleFormatted) \(unit) compras \(grossFormatted) \(unit).")
    }

    var canSave: Bool {
        guard ingredient != nil else { return false }

        let minTrimmed = minStockText.trimmingCharacters(in: .whitespacesAndNewlines)
        let minValid = minTrimmed.isEmpty || InventoryFormat.parseAllowingZero(minTrimmed) != nil

        let wasteTrimmed = wastePercentText.trimmingCharacters(in: .whitespacesAndNewlines)
        let wasteValid = wasteTrimmed.isEmpty || Int(wasteTrimmed) != nil

        return minValid && wasteValid
    }

    func save() -> Bool {
        guard canSave else { return false }
        errorMessage = nil

        let minTrimmed = minStockText.trimmingCharacters(in: .whitespacesAndNewlines)
        let minStockValue: String? = minTrimmed.isEmpty ? nil : InventoryFormat.parseAllowingZero(minTrimmed)
        let unitId = selectedUnitId.isEmpty ? nil : selectedUnitId

        let wasteTrimmed = wastePercentText.trimmingCharacters(in: .whitespacesAndNewlines)
        let wasteValue: Int? = wasteTrimmed.isEmpty ? nil : Int(wasteTrimmed)

        do {
            try store.mutate { data, ctx in
                try data.setInventorySettings(
                    ingredientId: ingredientId,
                    wastePercent: wasteValue,
                    minStock: minStockValue,
                    minStockUnitId: unitId,
                    ctx: ctx
                )
            }
            return true
        } catch let domainError as DomainError {
            errorMessage = domainError.detail
            return false
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }
}

/// Hoja para ajustar mínimo de inventario y merma al preparar.
struct InventorySettingsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var model: InventorySettingsModel

    init(ingredientId: String, store: LocalStore = .shared) {
        self._model = State(initialValue: InventorySettingsModel(
            ingredientId: ingredientId,
            store: store
        ))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.xl) {
                    VStack(alignment: .leading, spacing: Spacing.md) {
                        KitchenTextField(
                            label: String(localized: "Avísame si tengo menos de"),
                            text: $model.minStockText,
                            keyboard: .decimalPad
                        )

                        InventoryUnitPicker(
                            options: model.unitOptions,
                            selectedUnitId: $model.selectedUnitId
                        )

                        Text("Déjalo vacío si no necesitas aviso de mínimo.")
                            .font(.footnote)
                            .foregroundStyle(.inkMuted)
                            .padding(.horizontal, Spacing.xs)
                    }

                    VStack(alignment: .leading, spacing: Spacing.sm) {
                        KitchenTextField(
                            label: String(localized: "Merma al preparar (%)"),
                            text: $model.wastePercentText,
                            keyboard: .numberPad
                        )

                        Text("Lo que se pierde al limpiarlo o prepararlo (cáscara, hueso, lo que se queda en el molde). Sube el costo de tus recetas y lo que te pide comprar.")
                            .font(.footnote)
                            .foregroundStyle(.inkMuted)
                            .padding(.horizontal, Spacing.xs)

                        if let example = model.wasteExampleText {
                            Text(example)
                                .font(.subheadline.weight(.semibold))
                                .monospacedDigit()
                                .foregroundStyle(.inkPrimary)
                                .padding(.horizontal, Spacing.xs)
                        }
                    }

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
                .animation(Motion.animation(Motion.content, reduceMotion: reduceMotion), value: model.wasteExampleText)
            }
            .keyboardDismissable()
            .background(.canvasBackground)
            .navigationTitle("Mínimo y merma")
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
}

// MARK: - Previews

#if DEBUG
private func makeSettingsPreviewStore() -> LocalStore {
    var data = KitchenData.previewSample
    let ctx = MutationContext()
    _ = try? data.setInventorySettings(ingredientId: "ing-harina", wastePercent: 15, minStock: "2000", ctx: ctx)
    return LocalStore.preview(data)
}

#Preview("Claro") {
    InventorySettingsSheet(ingredientId: "ing-harina", store: makeSettingsPreviewStore())
}

#Preview("Letra AX3") {
    InventorySettingsSheet(ingredientId: "ing-harina", store: makeSettingsPreviewStore())
        .dynamicTypeSize(.accessibility3)
}
#endif
