import SwiftUI
import MapKit
import TipKit
import KitchenDomain

// MARK: - Modelo del formulario

@Observable final class SupplierFormModel {
    let store: LocalStore
    let supplierId: String?

    var name: String
    /// Nulo en una tienda ya guardada sin tipo: no se le asigna uno a menos que la persona lo elija.
    var kind: SupplierKind?
    var area: String
    var notes: String
    var latitude: Double?
    var longitude: Double?
    var errorMessage: String?

    init(supplier: Supplier? = nil, store: LocalStore = .shared) {
        self.store = store
        self.supplierId = supplier?.id
        self.name = supplier?.name ?? ""
        self.kind = supplier == nil ? .store : supplier?.type
        self.area = supplier?.area ?? ""
        self.notes = supplier?.notes ?? ""
        self.latitude = supplier?.latitude
        self.longitude = supplier?.longitude
    }

    var isEditing: Bool { supplierId != nil }

    var isValid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var hasLocation: Bool { latitude != nil && longitude != nil }

    func setLocation(latitude: Double, longitude: Double) {
        self.latitude = latitude
        self.longitude = longitude
    }

    func clearLocation() {
        latitude = nil
        longitude = nil
    }

    /// Guarda con las reglas del dominio. Regresa `true` si salió bien.
    func save() -> Bool {
        guard isValid else { return false }
        errorMessage = nil
        let cleanNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanArea = area.trimmingCharacters(in: .whitespacesAndNewlines)
        let lat = latitude
        let lon = longitude
        let kind = kind
        let name = name
        do {
            if let id = supplierId {
                try store.mutate { data, ctx in
                    try data.updateSupplier(
                        id: id,
                        name: name,
                        notes: .some(cleanNotes.isEmpty ? nil : cleanNotes),
                        type: .some(kind),
                        area: .some(cleanArea.isEmpty ? nil : cleanArea),
                        latitude: .some(lat),
                        longitude: .some(lon),
                        ctx: ctx
                    )
                }
            } else {
                try store.mutate { data, ctx in
                    try data.createSupplier(
                        name: name,
                        notes: cleanNotes.isEmpty ? nil : cleanNotes,
                        type: kind,
                        area: cleanArea.isEmpty ? nil : cleanArea,
                        latitude: lat,
                        longitude: lon,
                        ctx: ctx
                    )
                }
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

// MARK: - Hoja de alta y edición

/// Alta y edición de una tienda o puesto, con tipo, zona, notas y pin del mapa.
struct SupplierFormView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var model: SupplierFormModel
    @State private var location = LocationService()

    private let notesLimit = 500

    init(supplier: Supplier? = nil, store: LocalStore = .shared) {
        self._model = State(initialValue: SupplierFormModel(supplier: supplier, store: store))
    }

    #if DEBUG
    init(supplier: Supplier?, store: LocalStore, previewLocationState: LocationService.State) {
        self._model = State(initialValue: SupplierFormModel(supplier: supplier, store: store))
        let service = LocationService()
        service.setPreviewState(previewLocationState)
        self._location = State(initialValue: service)
    }
    #endif

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.xl) {
                    KitchenTextField(label: String(localized: "Nombre"), text: $model.name)

                    VStack(alignment: .leading, spacing: Spacing.sm) {
                        Text("Tipo")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.inkPrimary)
                        Picker("Tipo", selection: $model.kind) {
                            Text("Tienda").tag(Optional(SupplierKind.store))
                            Text("Puesto").tag(Optional(SupplierKind.stall))
                        }
                        .pickerStyle(.segmented)
                    }

                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        KitchenTextField(label: String(localized: "Zona o mercado"), text: $model.area)
                        Text("Ej. Mercado de la Cruz")
                            .font(.footnote)
                            .foregroundStyle(.inkMuted)
                            .padding(.horizontal, Spacing.xs)
                    }

                    notesField

                    TipView(SupplierLocationTip())
                        .tipBackground(.surfaceCard)

                    locationSection

                    if let errorMessage = model.errorMessage {
                        Text(errorMessage)
                            .font(.subheadline)
                            .foregroundStyle(.warningText)
                            .padding(.horizontal, Spacing.xs)
                    }

                    Button("Guardar") {
                        if model.save() {
                            KitchenTips.markSupplierSaved()
                            Haptics.success()
                            dismiss()
                        }
                    }
                    .buttonStyle(.kitchenPrimary)
                    .disabled(!model.isValid)
                }
                .padding(.horizontal, Spacing.xl)
                .padding(.top, Spacing.lg)
                .padding(.bottom, Spacing.xxl)
            }
            .keyboardDismissable()
            .background(.canvasBackground)
            .navigationTitle(model.isEditing ? String(localized: "Editar tienda o puesto") : String(localized: "Nueva tienda o puesto"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
            }
            .onChange(of: location.state) { _, newState in
                if case .obtained(let lat, let lon) = newState {
                    model.setLocation(latitude: lat, longitude: lon)
                }
            }
        }
    }

    // MARK: Notas

    private var notesField: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text("Notas")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.inkPrimary)
            TextField("Notas", text: $model.notes, axis: .vertical)
                .lineLimit(3...6)
                .font(.body)
                .foregroundStyle(.inkPrimary)
                .padding(.horizontal, 18)
                .padding(.vertical, Spacing.md)
                .frame(minHeight: 56, alignment: .topLeading)
                .background(.surfaceInput, in: .rect(cornerRadius: Radius.card))
                .overlay {
                    RoundedRectangle(cornerRadius: Radius.card)
                        .strokeBorder(Color.borderInput, lineWidth: 1.5)
                }
                .onChange(of: model.notes) { _, newValue in
                    if newValue.count > notesLimit {
                        model.notes = String(newValue.prefix(notesLimit))
                    }
                }
            Text("Ej. el puesto de la esquina con la calle principal")
                .font(.footnote)
                .foregroundStyle(.inkMuted)
                .padding(.horizontal, Spacing.xs)
        }
    }

    // MARK: Ubicación

    private var locationSection: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text("Ubicación")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.inkPrimary)

            if let lat = model.latitude, let lon = model.longitude {
                savedLocation(latitude: lat, longitude: lon)
            } else {
                emptyLocation
            }
        }
    }

    @ViewBuilder
    private var emptyLocation: some View {
        if RemoteFlags.isDisabled("location") {
            Text("La ubicación está desactivada temporalmente.")
                .font(.footnote)
                .foregroundStyle(.inkMuted)
                .padding(.horizontal, Spacing.xs)
        } else {
            Button {
                location.requestLocationOnce()
            } label: {
                Label(
                    location.state == .requesting ? String(localized: "Buscando tu ubicación…") : String(localized: "Usar mi ubicación"),
                    systemImage: "location"
                )
            }
            .buttonStyle(.kitchenSecondary)
            .disabled(location.state == .requesting)

            Text("Estando ahí, toca el botón para guardar el punto en el mapa. Solo se usa en ese momento.")
                .font(.footnote)
                .foregroundStyle(.inkMuted)
                .padding(.horizontal, Spacing.xs)

            if location.state == .denied {
                VStack(alignment: .leading, spacing: Spacing.sm) {
                    Text("Para guardar el punto, permite que AyeKitchen use tu ubicación mientras la usas. Puedes guardar la tienda sin ubicación.")
                        .font(.footnote)
                        .foregroundStyle(.warningText)
                    Button("Abrir Ajustes") {
                        location.openSettings()
                    }
                    .buttonStyle(.kitchenSecondary)
                }
                .padding(.horizontal, Spacing.xs)
            } else if location.state == .failed {
                Text("No pudimos obtener tu ubicación. Intenta de nuevo.")
                    .font(.footnote)
                    .foregroundStyle(.warningText)
                    .padding(.horizontal, Spacing.xs)
            }
        }
    }

    @ViewBuilder
    private func savedLocation(latitude: Double, longitude: Double) -> some View {
        let coordinate = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
        let displayName = model.name.trimmingCharacters(in: .whitespacesAndNewlines)

        Map(
            initialPosition: .region(MKCoordinateRegion(
                center: coordinate,
                span: MKCoordinateSpan(latitudeDelta: 0.005, longitudeDelta: 0.005)
            )),
            interactionModes: []
        ) {
            Marker(displayName.isEmpty ? String(localized: "Tienda o puesto") : displayName, coordinate: coordinate)
        }
        .frame(height: 160)
        .clipShape(.rect(cornerRadius: Radius.card))
        .accessibilityLabel("Mapa con la ubicación guardada")

        Button {
            openInMaps(coordinate: coordinate, name: displayName)
        } label: {
            Label("Abrir en Mapas", systemImage: "map")
        }
        .buttonStyle(.kitchenSecondary)
        .accessibilityLabel("Ubicación guardada, abrir en Mapas")

        Button("Quitar ubicación", role: .destructive) {
            model.clearLocation()
            location.reset()
        }
        .font(.body.weight(.semibold))
        .padding(.horizontal, Spacing.xs)
    }

    private func openInMaps(coordinate: CLLocationCoordinate2D, name: String) {
        let item: MKMapItem
        if #available(iOS 26.0, *) {
            item = MKMapItem(
                location: CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude),
                address: nil
            )
        } else {
            item = MKMapItem(placemark: MKPlacemark(coordinate: coordinate))
        }
        item.name = name.isEmpty ? String(localized: "Tienda o puesto") : name
        item.openInMaps()
    }
}

// MARK: - Previews

#if DEBUG
#Preview("Alta") {
    SupplierFormView(supplier: nil, store: .preview(), previewLocationState: .idle)
}

#Preview("Permiso negado") {
    SupplierFormView(supplier: nil, store: .preview(), previewLocationState: .denied)
}

#Preview("Edición con ubicación, letra AX3") {
    let supplier = Supplier(
        id: "preview-supplier", name: "Puesto de doña Lupe", notes: "Esquina con la calle principal",
        type: .stall, area: "Mercado de la Cruz", latitude: 20.6736, longitude: -103.344,
        createdAt: Date(), updatedAt: Date()
    )
    SupplierFormView(supplier: supplier, store: .preview(), previewLocationState: .idle)
        .dynamicTypeSize(.accessibility3)
}
#endif
