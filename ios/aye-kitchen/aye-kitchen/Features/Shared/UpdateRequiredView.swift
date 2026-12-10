import SwiftUI

/// Pantalla de actualización obligatoria. Sustituye a la app SOLO cuando `UpdateAvailability` dice
/// bloqueo requerido (hoy imposible: el bloqueo está apagado en la configuración). No tiene botón de
/// cerrar y no toca los datos de la persona.
struct UpdateRequiredView: View {
    let title: String
    let message: String
    let onUpdate: () -> Void

    init(title: String? = nil, message: String? = nil, onUpdate: @escaping () -> Void) {
        self.title = title ?? String(localized: "Actualiza AyeKitchen")
        self.message = message ?? String(localized: "Esta versión ya no se puede usar. Actualiza para seguir. Tus datos están a salvo en tu teléfono.")
        self.onUpdate = onUpdate
    }

    var body: some View {
        VStack(spacing: Spacing.lg) {
            Spacer(minLength: 0)
            Image(systemName: "arrow.down.app")
                .font(.system(size: 48))
                .foregroundStyle(.tint)
                .accessibilityHidden(true)
            Text(title)
                .font(.title2.weight(.heavy))
                .foregroundStyle(.inkPrimary)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
            Text(message)
                .font(.body)
                .foregroundStyle(.inkMuted)
                .multilineTextAlignment(.center)
            Button("Actualizar", action: onUpdate)
                .buttonStyle(.kitchenPrimary)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Spacing.xxl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.canvasBackground)
    }
}

#if DEBUG
#Preview("Actualización obligatoria") {
    UpdateRequiredView {}
}

#Preview("Actualización obligatoria, oscuro, AX3") {
    UpdateRequiredView {}
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility3)
}
#endif
