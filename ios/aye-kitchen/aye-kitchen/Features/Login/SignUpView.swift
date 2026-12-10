import SwiftUI

/// Hoja para crear una cuenta Aye desde la app.
struct SignUpView: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var name = ""
    @State private var email: String
    @State private var password = ""
    @State private var isWorking = false
    @State private var errorMessage: String?

    init(initialEmail: String? = nil) {
        _email = State(initialValue: initialEmail ?? "")
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespaces)
    }

    private var trimmedEmail: String {
        email.trimmingCharacters(in: .whitespaces)
    }

    private var isEmailValid: Bool {
        guard let atIndex = trimmedEmail.firstIndex(of: "@") else { return false }
        let afterAt = trimmedEmail[trimmedEmail.index(after: atIndex)...]
        return afterAt.contains(".")
    }

    private var canSubmit: Bool {
        (1...100).contains(trimmedName.count)
            && isEmailValid
            && password.count >= 8
            && !isWorking
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.xl) {
                    Text("Es la misma cuenta Aye de las demás apps.")
                        .font(.subheadline)
                        .foregroundStyle(.inkMuted)

                    formFields

                    if let errorMessage {
                        Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.warningText)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(Spacing.md)
                            .background(.warningSoft, in: .rect(cornerRadius: Radius.control))
                            .transition(reduceMotion ? .opacity : .opacity.combined(with: .offset(y: -8)))
                    }

                    Button {
                        Task { await submit() }
                    } label: {
                        ZStack {
                            Text("Crear cuenta")
                                .opacity(isWorking ? 0 : 1)
                            if isWorking {
                                ProgressView().tint(.accentInk)
                                    .transition(.opacity)
                            }
                        }
                        .animation(Motion.animation(Motion.tap, reduceMotion: reduceMotion), value: isWorking)
                    }
                    .buttonStyle(.kitchenPrimary)
                    .disabled(!canSubmit)
                }
                .padding(.horizontal, Spacing.xxl)
                .padding(.top, Spacing.lg)
                .padding(.bottom, Spacing.xxl)
            }
            .keyboardDismissable()
            .background(.canvasBackground)
            .navigationTitle("Crear cuenta")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") {
                        dismiss()
                    }
                }
            }
            .onSubmit {
                if canSubmit { Task { await submit() } }
            }
        }
    }

    private var formFields: some View {
        VStack(spacing: Spacing.lg) {
            KitchenTextField(
                label: String(localized: "Nombre"),
                text: $name,
                contentType: .name,
                capitalization: .words
            )

            KitchenTextField(
                label: String(localized: "Correo"),
                text: $email,
                keyboard: .emailAddress,
                contentType: .username,
                capitalization: .never,
                autocorrection: false
            )

            VStack(alignment: .leading, spacing: Spacing.xs) {
                KitchenTextField(
                    label: String(localized: "Contraseña"),
                    text: $password,
                    isSecure: true,
                    contentType: .newPassword,
                    capitalization: .never,
                    autocorrection: false
                )

                Text("Mínimo 8 caracteres")
                    .font(.footnote)
                    .foregroundStyle(.inkMuted)
            }
        }
    }

    private func submit() async {
        isWorking = true
        withAnimation(Motion.animation(Motion.content, reduceMotion: reduceMotion)) {
            errorMessage = nil
        }
        defer { isWorking = false }
        do {
            try await session.signUp(
                name: trimmedName,
                email: trimmedEmail,
                password: password
            )
        } catch let error as APIError {
            let message = switch error.status {
            // aye-auth rechazó la prueba de App Attest: misma salida que si el iPhone no pudiera darla.
            case 400 where error.code?.hasPrefix("ATTEST_") == true:
                String(localized: "Este iPhone no pudo verificar la app. Crea tu cuenta con Apple.")
            case 400:
                error.localizedDescription
            case 422:
                String(localized: "Revisa tu nombre, correo y contraseña.")
            default:
                error.localizedDescription
            }
            withAnimation(Motion.animation(Motion.content, reduceMotion: reduceMotion)) {
                errorMessage = message
            }
            Haptics.error()
        } catch is AppAttestError {
            withAnimation(Motion.animation(Motion.content, reduceMotion: reduceMotion)) {
                errorMessage = String(localized: "Este iPhone no pudo verificar la app. Crea tu cuenta con Apple.")
            }
            Haptics.error()
        } catch {
            withAnimation(Motion.animation(Motion.content, reduceMotion: reduceMotion)) {
                errorMessage = error.localizedDescription
            }
            Haptics.error()
        }
    }
}

#Preview {
    SignUpView()
        .environment(SessionStore())
        .fontDesign(.rounded)
}

#Preview("Letra grande") {
    SignUpView()
        .environment(SessionStore())
        .fontDesign(.rounded)
        .dynamicTypeSize(.accessibility3)
}
