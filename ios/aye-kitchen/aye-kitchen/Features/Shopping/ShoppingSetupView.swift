import SwiftUI
import KitchenDomain

/// Pantalla inicial del modo compras: elegir el rango de fechas y los pedidos a surtir.
struct ShoppingSetupView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var model: ShoppingModel
    @State private var showingShoppingList = false

    init(store: LocalStore = .shared, restoreDraft: Bool = true) {
        self._model = State(initialValue: ShoppingModel(store: store, restoreDraft: restoreDraft))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.section) {
                    if let savedAt = model.restoredDraftSavedAt {
                        DraftRestoredBanner(savedAt: savedAt) {
                            withAnimation(Motion.animation(Motion.content, reduceMotion: reduceMotion)) {
                                model.discardRestoredDraft()
                            }
                        }
                    }

                    rangePicker

                    if model.candidateOrders.isEmpty {
                        ContentUnavailableView {
                            Label("No hay pedidos por surtir", systemImage: "cart")
                        } description: {
                            Text("Aquí salen los pedidos pendientes o en proceso que aún no descuentan inventario.")
                        }
                        .padding(.top, Spacing.xxl)
                    } else {
                        ordersSection
                    }
                }
                .padding(.horizontal, Spacing.xl)
                .padding(.top, Spacing.sm)
                .padding(.bottom, Spacing.xxl)
            }
            .background(.canvasBackground)
            .navigationTitle("Lista de compras")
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
            .safeAreaInset(edge: .bottom) {
                bottomActionBar
            }
            .navigationDestination(isPresented: $showingShoppingList) {
                ShoppingListView(model: model) {
                    dismiss()
                }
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
    }

    // MARK: - Subvistas

    private var rangePicker: some View {
        Picker("Rango de pedidos", selection: Binding(
            get: { model.rangeChoice },
            set: { newValue in
                withAnimation(Motion.animation(Motion.content, reduceMotion: reduceMotion)) {
                    model.selectRange(newValue)
                }
            }
        )) {
            ForEach(ShoppingRangeChoice.allCases) { choice in
                Text(choice.label).tag(choice)
            }
        }
        .pickerStyle(.segmented)
    }

    private var ordersSection: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text("Pedidos por surtir")
                .sectionTitleStyle()

            RowGroup {
                ForEach(model.candidateOrders) { order in
                    orderToggleRow(order)
                }
            }
        }
    }

    private func orderToggleRow(_ order: Order) -> some View {
        let isSelected = Binding(
            get: { model.isOrderSelected(order.id) },
            set: { newValue in
                Haptics.selection()
                withAnimation(Motion.animation(Motion.tap, reduceMotion: reduceMotion)) {
                    model.setOrderSelected(order.id, isSelected: newValue)
                }
            }
        )

        return Toggle(isOn: isSelected) {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(order.customerName)
                    .font(.headline)
                    .foregroundStyle(.inkPrimary)
                    .multilineTextAlignment(.leading)

                Text(OrderDateFormatter.fullDateTime(for: order.deliveryAt))
                    .font(.subheadline)
                    .foregroundStyle(.inkMuted)
                    .multilineTextAlignment(.leading)

                let summary = productsSummary(for: order)
                if !summary.isEmpty {
                    Text(summary)
                        .font(.subheadline)
                        .foregroundStyle(.inkSecondary)
                        .multilineTextAlignment(.leading)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .tint(.accentFill)
        .padding(.horizontal, Spacing.lg)
        .padding(.vertical, Spacing.md)
    }

    private var bottomActionBar: some View {
        let count = model.selectedOrderIds.count
        let title = count == 1 ? String(localized: "Ver lo que falta (1 pedido)") : String(localized: "Ver lo que falta (\(count) pedidos)")

        return VStack(spacing: 0) {
            Divider()
            Button {
                showingShoppingList = true
            } label: {
                Text(title)
            }
            .buttonStyle(.kitchenPrimary)
            .disabled(count == 0)
            .padding(.horizontal, Spacing.xl)
            .padding(.vertical, Spacing.md)
        }
        .background(.canvasBackground)
    }

    private func productsSummary(for order: Order) -> String {
        order.items.map { item in
            let qty = Quantity.format(item.quantity)
            if item.soldBy == .unit, let unit = item.unitLabel {
                return "\(qty) \(unit.symbol) × \(item.recipeName)"
            }
            return "\(qty) × \(item.recipeName)"
        }
        .joined(separator: ", ")
    }
}

// MARK: - Previews

#if DEBUG
#Preview("Claro") {
    ShoppingSetupView(store: .preview(), restoreDraft: false)
}

#Preview("Letra AX3") {
    ShoppingSetupView(store: .preview(), restoreDraft: false)
        .dynamicTypeSize(.accessibility3)
}
#endif
