import SwiftUI
import TipKit
import KitchenDomain

/// Pantalla general de inventario agrupada por estado (bajo el mínimo, con inventario y sin inventario).
struct InventoryView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var model: InventoryModel

    init(store: LocalStore = .shared) {
        self._model = State(initialValue: InventoryModel(store: store))
    }

    var body: some View {
        NavigationStack {
            content
                .background(.canvasBackground)
                .navigationTitle("Inventario")
                .navigationBarTitleDisplayMode(.inline)
                .searchable(text: $model.query, prompt: "Buscar ingrediente")
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Listo") {
                            dismiss()
                        }
                        .font(.body.weight(.bold))
                        .foregroundStyle(Color.accentColor)
                    }
                }
                .animation(Motion.animation(Motion.content, reduceMotion: reduceMotion), value: model.filteredItems)
        }
    }

    @ViewBuilder
    private var content: some View {
        if !model.hasAnyIngredient {
            ContentUnavailableView {
                Label("Aún no tienes ingredientes", systemImage: "shippingbox")
            } description: {
                Text("Agrega tus ingredientes en el Catálogo para empezar a llevar inventario.")
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if model.filteredItems.isEmpty {
            ContentUnavailableView.search(text: model.query)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            List {
                Section {
                    TipView(InventoryIntroTip())
                        .tipBackground(.surfaceCard)
                }

                if !model.belowMinItems.isEmpty {
                    Section("Bajo el mínimo") {
                        rows(for: model.belowMinItems)
                    }
                }

                if !model.trackedItems.isEmpty {
                    Section("Con inventario") {
                        rows(for: model.trackedItems)
                    }
                }

                if !model.untrackedItems.isEmpty {
                    Section {
                        rows(for: model.untrackedItems)
                    } header: {
                        Text("Sin inventario")
                    } footer: {
                        Text("Cuenta lo que tienes para empezar a llevarlo.")
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
        }
    }

    @ViewBuilder
    private func rows(for items: [IngredientStock]) -> some View {
        ForEach(items) { item in
            NavigationLink {
                IngredientDetailView(ingredientId: item.id, store: model.store)
            } label: {
                InventoryStockRow(item: item)
            }
        }
    }
}

private struct InventoryStockRow: View {
    let item: IngredientStock
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let onHand = InventoryFormat.nonNegativeOnHand(item.onHand, baseUnit: item.baseUnit)

        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(item.ingredientName)
                        .font(.headline)
                        .foregroundStyle(.inkPrimary)

                    if item.isTracked {
                        Text("Tienes \(onHand.text)")
                            .font(.subheadline)
                            .monospacedDigit()
                            .foregroundStyle(.inkMuted)

                        if onHand.isNegative {
                            Text("Registraste más salidas que compras. Cuenta lo que tienes para cuadrarlo.")
                                .font(.footnote)
                                .foregroundStyle(.inkMuted)
                        }
                    } else {
                        Text("Sin contar")
                            .font(.subheadline)
                            .foregroundStyle(.inkMuted)
                    }

                    if item.isBelowMin {
                        Chip(String(localized: "Bajo el mínimo"), tone: .warning)
                    }
                }
                .padding(.vertical, Spacing.xs)
            } else {
                HStack(alignment: .center, spacing: Spacing.sm) {
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        Text(item.ingredientName)
                            .font(.headline)
                            .foregroundStyle(.inkPrimary)

                        if item.isTracked {
                            Text("Tienes \(onHand.text)")
                                .font(.subheadline)
                                .monospacedDigit()
                                .foregroundStyle(.inkMuted)

                            if onHand.isNegative {
                                Text("Registraste más salidas que compras. Cuenta lo que tienes para cuadrarlo.")
                                    .font(.footnote)
                                    .foregroundStyle(.inkMuted)
                            }
                        } else {
                            Text("Sin contar")
                                .font(.subheadline)
                                .foregroundStyle(.inkMuted)
                        }
                    }

                    Spacer()

                    if item.isBelowMin {
                        Chip(String(localized: "Bajo el mínimo"), tone: .warning)
                    }
                }
                .padding(.vertical, Spacing.xs)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityLabelText(onHand: onHand))
    }

    private func accessibilityLabelText(onHand: (text: String, isNegative: Bool)) -> String {
        if !item.isTracked {
            return String(localized: "\(item.ingredientName), sin inventario")
        }
        var parts = [item.ingredientName, String(localized: "tienes \(onHand.text)")]
        if item.isBelowMin {
            parts.append(String(localized: "bajo el mínimo"))
        }
        if onHand.isNegative {
            parts.append(String(localized: "registraste más salidas que compras"))
        }
        return parts.joined(separator: ", ")
    }
}

// MARK: - Previews

#if DEBUG
private func makeInventoryPreviewStore() -> LocalStore {
    var data = KitchenData.previewSample
    let ctx = MutationContext()
    _ = try? data.setInventorySettings(ingredientId: "ing-harina", wastePercent: 5, minStock: "2000", ctx: ctx)
    _ = try? data.recordPurchase(ingredientId: "ing-harina", presentationId: "pres-selecta", packages: 1, ctx: ctx)
    _ = try? data.setInventorySettings(ingredientId: "ing-azucar", wastePercent: nil, minStock: "500", ctx: ctx)
    _ = try? data.recordCount(ingredientId: "ing-azucar", counted: "1500", ctx: ctx)
    return LocalStore.preview(data)
}

#Preview("Claro") {
    InventoryView(store: makeInventoryPreviewStore())
}

#Preview("Letra AX3") {
    InventoryView(store: makeInventoryPreviewStore())
        .dynamicTypeSize(.accessibility3)
}
#endif
