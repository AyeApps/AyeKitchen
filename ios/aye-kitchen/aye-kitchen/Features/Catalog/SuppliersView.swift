import SwiftUI
import KitchenDomain

// MARK: - Modelo de Tiendas

@Observable final class SuppliersModel {
    private let store: LocalStore
    var errorMessage: String?

    init(store: LocalStore = .shared) {
        self.store = store
    }

    var suppliers: [Supplier] {
        store.data.activeSuppliers()
    }

    func deleteSupplier(id: String) {
        errorMessage = nil
        do {
            try store.mutate { data, ctx in
                try data.deleteSupplier(id: id, ctx: ctx)
            }
        } catch let domainError as DomainError {
            errorMessage = domainError.detail
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

// MARK: - Vista de Tiendas

/// Lista de tiendas (proveedores) con búsqueda local, creación, edición y borrado.
struct SuppliersView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var model: SuppliersModel
    @State private var searchText = ""
    @State private var showingAddForm = false
    @State private var supplierToEdit: Supplier?
    @State private var store: LocalStore
    @State private var supplierToDelete: Supplier?
    @State private var showingDeleteConfirmation = false

    init(model: SuppliersModel = SuppliersModel()) {
        self._model = State(initialValue: model)
        self._store = State(initialValue: .shared)
    }

    init(store: LocalStore) {
        self._model = State(initialValue: SuppliersModel(store: store))
        self._store = State(initialValue: store)
    }

    var filteredSuppliers: [Supplier] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if query.isEmpty {
            return model.suppliers
        }
        return model.suppliers.filter {
            $0.name.localizedCaseInsensitiveContains(query)
                || ($0.area?.localizedCaseInsensitiveContains(query) ?? false)
        }
    }

    var body: some View {
        NavigationStack {
            content
                .background(.canvasBackground)
                .navigationTitle("Tiendas y puestos")
                .navigationBarTitleDisplayMode(.inline)
                .searchable(text: $searchText, prompt: "Buscar tienda o puesto")
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Listo") {
                            dismiss()
                        }
                        .font(.body.weight(.bold))
                        .foregroundStyle(Color.accentColor)
                    }

                    ToolbarItem(placement: .topBarTrailing) {
                        AddToolbarButton(label: String(localized: "Agregar tienda o puesto")) {
                            showingAddForm = true
                        }
                    }
                }
                .sheet(isPresented: $showingAddForm) {
                    SupplierFormView(store: store)
                }
                .sheet(item: $supplierToEdit) { supplier in
                    SupplierFormView(supplier: supplier, store: store)
                }
                .confirmationDialog(
                    "¿Borrar \(supplierToDelete?.name ?? String(localized: "esta tienda"))?",
                    isPresented: $showingDeleteConfirmation,
                    titleVisibility: .visible
                ) {
                    Button("Borrar", role: .destructive) {
                        if let supplier = supplierToDelete {
                            model.deleteSupplier(id: supplier.id)
                        }
                    }
                    Button("Cancelar", role: .cancel) {
                        supplierToDelete = nil
                    }
                } message: {
                    Text("Las marcas de esta tienda se quedan sin tienda.")
                }
                .alert("Error", isPresented: Binding(
                    get: { model.errorMessage != nil },
                    set: { if !$0 { model.errorMessage = nil } }
                )) {
                    Button("Aceptar", role: .cancel) {
                        model.errorMessage = nil
                    }
                } message: {
                    if let errorMessage = model.errorMessage {
                        Text(errorMessage)
                    }
                }
        }
    }

    @ViewBuilder
    private var content: some View {
        if model.suppliers.isEmpty {
            ContentUnavailableView {
                Label("Todavía no tienes tiendas ni puestos", systemImage: "storefront")
            } description: {
                Text("Agrega dónde compras: Walmart, Costco, el mercado, el puesto de confianza…")
            } actions: {
                Button {
                    showingAddForm = true
                } label: {
                    Text("Agregar tienda o puesto")
                }
                .buttonStyle(.kitchenPrimary)
                .padding(.horizontal, Spacing.xxl)
            }
        } else if filteredSuppliers.isEmpty {
            ContentUnavailableView.search(text: searchText)
        } else {
            List {
                ForEach(filteredSuppliers) { supplier in
                    Button {
                        supplierToEdit = supplier
                    } label: {
                        supplierRow(supplier)
                    }
                    .buttonStyle(.plain)
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button(role: .destructive) {
                            supplierToDelete = supplier
                            showingDeleteConfirmation = true
                        } label: {
                            Label("Borrar", systemImage: "trash")
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
        }
    }
}

extension SuppliersView {
    fileprivate func supplierRow(_ supplier: Supplier) -> some View {
        HStack(spacing: Spacing.md) {
            Image(systemName: Self.icon(for: supplier.type))
                .font(.body)
                .foregroundStyle(.inkMuted)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(supplier.name)
                    .font(.body.weight(.medium))
                    .foregroundStyle(.inkPrimary)
                if let area = supplier.area {
                    Text(area)
                        .font(.subheadline)
                        .foregroundStyle(.inkMuted)
                }
            }
            Spacer(minLength: Spacing.sm)
            if supplier.latitude != nil && supplier.longitude != nil {
                Image(systemName: "mappin")
                    .font(.footnote)
                    .foregroundStyle(.inkMuted)
                    .accessibilityLabel("Con ubicación")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, Spacing.xs)
        .contentShape(.rect)
    }

    fileprivate static func icon(for kind: SupplierKind?) -> String {
        switch kind {
        case .some(.store): "storefront"
        case .some(.stall): "tent"
        default: "bag"
        }
    }
}

// MARK: - Previews

#if DEBUG
#Preview("Claro") {
    SuppliersView(store: .preview())
}

#Preview("Letra AX3") {
    SuppliersView(store: .preview())
        .dynamicTypeSize(.accessibility3)
}
#endif
