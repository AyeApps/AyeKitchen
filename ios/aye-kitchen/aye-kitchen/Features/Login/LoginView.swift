import AuthenticationServices
import SwiftUI

/// Entrar con la cuenta Aye (artboard "Entrar — iPhone").
struct LoginView: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var email = ""
    @State private var password = ""
    @State private var isWorking = false
    @State private var errorMessage: String?
    @State private var showingSignUp = false

    @ScaledMetric(relativeTo: .largeTitle) private var logoSize: CGFloat = 88
    @ScaledMetric(relativeTo: .body) private var appleButtonHeight: CGFloat = 54

    private var canSubmit: Bool {
        #if DEBUG
        if DebugAccount.matches(email: email, password: password) { return !isWorking }
        #endif
        return email.contains("@") && !password.isEmpty && !isWorking
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                header
                form
                separator
                appleButton
                Text("Si ya usas otra app Aye, entra con esa misma cuenta.")
                    .font(.footnote)
                    .foregroundStyle(.inkMuted)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, Spacing.xxl)
            .padding(.top, 24)
            .padding(.bottom, Spacing.xxl)
        }
        .scrollBounceBehavior(.basedOnSize)
        .keyboardDismissable()
        .background(.canvasBackground)
        .sheet(isPresented: $showingSignUp) {
            SignUpView(initialEmail: email)
        }
    }

    private var header: some View {
        VStack(spacing: 18) {
            Image(.appLogo)
                .resizable()
                .scaledToFit()
                .padding(logoSize * 0.14)
                .frame(width: logoSize, height: logoSize)
                .background(.accentFill, in: .rect(cornerRadius: 28))
                .accessibilityHidden(true)

            VStack(spacing: 6) {
                Text("¡Hola de nuevo!")
                    .font(.title.weight(.heavy))
                    .accessibilityAddTraits(.isHeader)
                Text("Entra para ver tus pedidos y lo que cuesta cada receta.")
                    .font(.body)
                    .foregroundStyle(.inkMuted)
                    .multilineTextAlignment(.center)
            }
        }
    }

    private var form: some View {
        VStack(spacing: Spacing.lg) {
            KitchenTextField(
                label: String(localized: "Correo"), text: $email,
                keyboard: .emailAddress, contentType: .username, capitalization: .never, autocorrection: false
            )
            KitchenTextField(
                label: String(localized: "Contraseña"), text: $password,
                isSecure: true, contentType: .password, capitalization: .never, autocorrection: false
            )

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
                    Text("Entrar")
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

            Button {
                showingSignUp = true
            } label: {
                Text("¿No tienes cuenta? **Crear una**")
                    .font(.subheadline)
                    .foregroundStyle(.tint)
            }
            .disabled(isWorking)
        }
        .onSubmit {
            if canSubmit { Task { await submit() } }
        }
    }

    private var separator: some View {
        HStack(spacing: Spacing.md) {
            Rectangle().fill(.borderLine).frame(height: 1)
            Text("o entra con")
                .font(.footnote)
                .foregroundStyle(.inkMuted)
                .fixedSize()
            Rectangle().fill(.borderLine).frame(height: 1)
        }
        .accessibilityHidden(true)
    }

    private var appleButton: some View {
        SignInWithAppleButton(.continue) { request in
            request.requestedScopes = [.fullName, .email]
        } onCompletion: { result in
            switch result {
            case .success(let authorization):
                Task { await signInWithApple(authorization) }
            case .failure(let error):
                if (error as? ASAuthorizationError)?.code != .canceled {
                    withAnimation(Motion.animation(Motion.content, reduceMotion: reduceMotion)) {
                        errorMessage = String(localized: "No pudimos entrar con Apple. Intenta de nuevo.")
                    }
                    Haptics.error()
                }
            }
        }
        .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
        .frame(height: appleButtonHeight)
        .clipShape(.rect(cornerRadius: Radius.card))
        .disabled(isWorking)
    }

    private func submit() async {
        isWorking = true
        withAnimation(Motion.animation(Motion.content, reduceMotion: reduceMotion)) {
            errorMessage = nil
        }
        defer { isWorking = false }
        do {
            try await session.signIn(email: email.trimmingCharacters(in: .whitespaces), password: password)
        } catch let error as APIError {
            let message = switch error.status {
            case 401: String(localized: "Ese correo y esa contraseña no coinciden.")
            // aye-auth rechazó la prueba de App Attest: misma salida que si el iPhone no pudiera darla.
            case 400 where error.code?.hasPrefix("ATTEST_") == true:
                String(localized: "Este iPhone no pudo verificar la app. Entra con Apple.")
            case 400: error.localizedDescription
            case 404: String(localized: "No hay una cuenta con ese correo. Toca Crear una para hacerla.")
            default: error.localizedDescription
            }
            withAnimation(Motion.animation(Motion.content, reduceMotion: reduceMotion)) {
                errorMessage = message
            }
            Haptics.error()
        } catch is AppAttestError {
            withAnimation(Motion.animation(Motion.content, reduceMotion: reduceMotion)) {
                errorMessage = String(localized: "Este iPhone no pudo verificar la app. Entra con Apple.")
            }
            Haptics.error()
        } catch {
            withAnimation(Motion.animation(Motion.content, reduceMotion: reduceMotion)) {
                errorMessage = error.localizedDescription
            }
            Haptics.error()
        }
    }

    private func signInWithApple(_ authorization: ASAuthorization) async {
        isWorking = true
        withAnimation(Motion.animation(Motion.content, reduceMotion: reduceMotion)) {
            errorMessage = nil
        }
        defer { isWorking = false }
        do {
            try await session.signInWithApple(authorization)
        } catch {
            withAnimation(Motion.animation(Motion.content, reduceMotion: reduceMotion)) {
                errorMessage = error.localizedDescription
            }
            Haptics.error()
        }
    }
}

#Preview {
    LoginView()
        .environment(SessionStore())
        .fontDesign(.rounded)
}
