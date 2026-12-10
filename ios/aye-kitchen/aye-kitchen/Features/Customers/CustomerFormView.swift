import SwiftUI
import KitchenDomain

/// Borrador de formulario de cliente (I42).
struct CustomerFormDraft: Codable, Equatable {
    var name: String
    var phone: String
    var notes: String
}

// MARK: - ViewModel

@Observable final class CustomerFormModel {
    let customerId: String?
    let store: LocalStore
    let usesDraft: Bool

    var name: String
    var phone: String
    var notes: String
    var isSaving: Bool = false
    var errorMessage: String? = nil

    let originalName: String
    let originalPhone: String
    let originalNotes: String
    let originalUpdatedAt: Date?

    var restoredDraftSavedAt: Date? = nil
    var hasSuccessfullySaved: Bool = false
    var hasDiscardedChanges: Bool = false
    var hasSavedDraft: Bool = false

    var isEditing: Bool {
        customerId != nil
    }

    var canSave: Bool {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        return trimmed.count >= 1 && trimmed.count <= 120 && !isSaving
    }

    var draftKey: DraftStore.Key {
        if let customerId {
            return .edit(.customer, id: customerId)
        } else {
            return .new(.customer)
        }
    }

    var hasChanges: Bool {
        name != originalName || phone != originalPhone || notes != originalNotes
    }

    init(
        customerId: String? = nil,
        initialName: String = "",
        store: LocalStore = .shared,
        usesDraft: Bool = true
    ) {
        self.customerId = customerId
        self.store = store
        self.usesDraft = usesDraft

        if let customerId, let existing = try? store.data.customer(id: customerId) {
            let n = existing.name
            let p = existing.phone ?? ""
            let nt = existing.notes ?? ""
            self.name = n
            self.phone = p
            self.notes = nt
            self.originalName = n
            self.originalPhone = p
            self.originalNotes = nt
            self.originalUpdatedAt = existing.updatedAt
        } else {
            self.name = initialName
            self.phone = ""
            self.notes = ""
            self.originalName = initialName
            self.originalPhone = ""
            self.originalNotes = ""
            self.originalUpdatedAt = nil
        }

        if usesDraft {
            let key = customerId != nil ? DraftStore.Key.edit(.customer, id: customerId!) : DraftStore.Key.new(.customer)
            if let draft = DraftStore.shared.load(key, as: CustomerFormDraft.self, currentUpdatedAt: originalUpdatedAt) {
                self.name = draft.value.name
                self.phone = draft.value.phone
                self.notes = draft.value.notes
                self.restoredDraftSavedAt = draft.savedAt
            }
        }
    }

    func currentDraft() -> CustomerFormDraft {
        CustomerFormDraft(name: name, phone: phone, notes: notes)
    }

    func saveDraft() {
        guard usesDraft, hasChanges else { return }
        DraftStore.shared.save(currentDraft(), for: draftKey, baseUpdatedAt: originalUpdatedAt)
        hasSavedDraft = true
    }

    func discardDraft() {
        if usesDraft {
            DraftStore.shared.discard(draftKey)
        }
        restoredDraftSavedAt = nil
        name = originalName
        phone = originalPhone
        notes = originalNotes
    }

    func save(onSave: ((Customer) -> Void)? = nil) -> Bool {
        let trimmedName = name.trimmingCharacters(in: .whitespaces)
        guard trimmedName.count >= 1 && trimmedName.count <= 120 else { return false }

        let trimmedPhone = phone.trimmingCharacters(in: .whitespaces)
        let phoneToSend = trimmedPhone.isEmpty ? nil : trimmedPhone

        let trimmedNotes = notes.trimmingCharacters(in: .whitespaces)
        let notesToSend = trimmedNotes.isEmpty ? nil : trimmedNotes

        isSaving = true
        errorMessage = nil

        do {
            let result: Customer
            if let customerId {
                result = try store.mutate { data, ctx in
                    try data.updateCustomer(
                        id: customerId,
                        name: trimmedName,
                        phone: phoneToSend,
                        notes: notesToSend,
                        ctx: ctx
                    )
                }
            } else {
                result = try store.mutate { data, ctx in
                    try data.createCustomer(
                        name: trimmedName,
                        phone: phoneToSend,
                        notes: notesToSend,
                        ctx: ctx
                    )
                }
            }
            isSaving = false
            hasSuccessfullySaved = true
            if usesDraft {
                DraftStore.shared.discard(draftKey)
            }
            onSave?(result)
            return true
        } catch let domainError as DomainError {
            isSaving = false
            if domainError.code == "DUPLICATE_NAME" {
                errorMessage = String(localized: "Ya tienes un cliente con ese nombre.")
            } else {
                errorMessage = domainError.detail
            }
            return false
        } catch {
            isSaving = false
            errorMessage = error.localizedDescription
            return false
        }
    }
}

// MARK: - Vista

/// Hoja para crear o editar un cliente (Bloque I18 local-first, con soporte de borradores I42).
struct CustomerFormView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var model: CustomerFormModel
    private let onSave: ((Customer) -> Void)?
    @State private var showingCancelConfirmation = false

    init(
        customerId: String? = nil,
        initialName: String = "",
        store: LocalStore = .shared,
        usesDraft: Bool = true,
        onSave: ((Customer) -> Void)? = nil
    ) {
        self._model = State(initialValue: CustomerFormModel(
            customerId: customerId,
            initialName: initialName,
            store: store,
            usesDraft: usesDraft
        ))
        self.onSave = onSave
    }

    init(
        customer: Customer?,
        store: LocalStore = .shared,
        usesDraft: Bool = true,
        onSave: ((Customer) -> Void)? = nil
    ) {
        self.init(
            customerId: customer?.id,
            initialName: customer?.name ?? "",
            store: store,
            usesDraft: usesDraft,
            onSave: onSave
        )
    }

    #if DEBUG
    init(previewModel: CustomerFormModel) {
        self._model = State(initialValue: previewModel)
        self.onSave = nil
    }
    #endif

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.section) {
                    if let savedAt = model.restoredDraftSavedAt {
                        DraftRestoredBanner(savedAt: savedAt) {
                            withAnimation(Motion.animation(Motion.content, reduceMotion: reduceMotion)) {
                                model.discardDraft()
                            }
                        }
                    }

                    inputFields

                    if let errorMessage = model.errorMessage {
                        Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.warningText)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(Spacing.md)
                            .background(.warningSoft, in: .rect(cornerRadius: Radius.control))
                    }

                    Button {
                        if model.save(onSave: onSave) {
                            Haptics.success()
                            dismiss()
                        }
                    } label: {
                        if model.isSaving {
                            ProgressView()
                                .tint(.accentInk)
                        } else {
                            Text("Guardar cliente")
                        }
                    }
                    .buttonStyle(.kitchenPrimary)
                    .disabled(!model.canSave)
                }
                .padding(Spacing.xl)
            }
            .keyboardDismissable()
            .background(.canvasBackground)
            .navigationTitle(model.isEditing ? String(localized: "Editar cliente") : String(localized: "Nuevo cliente"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") {
                        if model.usesDraft && model.hasChanges {
                            showingCancelConfirmation = true
                        } else {
                            if model.usesDraft {
                                model.discardDraft()
                            }
                            dismiss()
                        }
                    }
                    .font(.body)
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
                    model.discardDraft()
                    dismiss()
                }
                Button("Seguir editando", role: .cancel) {}
            }
            .onDisappear {
                guard model.usesDraft else { return }
                // Se vuelve a guardar aunque ya hubiera borrador (por ejemplo, del paso a segundo plano): trae lo último.
                if model.hasSuccessfullySaved || model.hasDiscardedChanges {
                    return
                }
                if model.hasChanges {
                    model.saveDraft()
                } else {
                    model.discardDraft()
                }
            }
            .onChange(of: scenePhase) { _, newPhase in
                guard model.usesDraft else { return }
                if newPhase == .background {
                    if !model.hasSuccessfullySaved && !model.hasDiscardedChanges && model.hasChanges {
                        model.saveDraft()
                    }
                }
            }
        }
    }

    private var inputFields: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            KitchenTextField(
                label: String(localized: "Nombre"),
                text: $model.name,
                contentType: .name,
                capitalization: .words
            )

            KitchenTextField(
                label: String(localized: "Teléfono"),
                text: $model.phone,
                keyboard: .phonePad,
                contentType: .telephoneNumber
            )

            VStack(alignment: .leading, spacing: Spacing.xs) {
                KitchenTextField(
                    label: String(localized: "Notas"),
                    text: $model.notes
                )
                Text("Ej. Le gusta poco dulce, recoge en la tarde")
                    .font(.footnote)
                    .foregroundStyle(.inkMuted)
                    .padding(.horizontal, Spacing.xs)
            }
        }
    }
}

// MARK: - Previews

#if DEBUG
#Preview("Nuevo cliente") {
    CustomerFormView(store: .preview())
}

#Preview("Nuevo cliente - Con borrador") {
    let model = CustomerFormModel(store: .preview())
    model.name = "Ana Martínez"
    model.phone = "55 1234 5678"
    model.notes = "Sin nueces"
    model.restoredDraftSavedAt = .now.addingTimeInterval(-300)
    return CustomerFormView(previewModel: model)
}

#Preview("Nuevo cliente - Con borrador AX3") {
    let model = CustomerFormModel(store: .preview())
    model.name = "Ana Martínez"
    model.phone = "55 1234 5678"
    model.notes = "Sin nueces"
    model.restoredDraftSavedAt = .now.addingTimeInterval(-300)
    return CustomerFormView(previewModel: model)
        .dynamicTypeSize(.accessibility3)
}

#Preview("Editar cliente") {
    CustomerFormView(customerId: "cus-ana", store: .preview())
}
#endif
