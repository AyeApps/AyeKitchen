import SwiftUI
import KitchenDomain

/// Aviso arriba de un formulario cuando se recuperó un borrador (ver `DraftStore`).
/// "Recuperamos lo que dejaste sin guardar hace 5 min." + botón "Descartar" (vuelve al formulario vacío o
/// a lo guardado). Va como primera fila del formulario, una sola vez.
struct DraftRestoredBanner: View {
    let savedAt: Date
    let onDiscard: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.sm))
            : AnyLayout(HStackLayout(alignment: .center, spacing: Spacing.md))

        layout {
            Label {
                Text("Recuperamos lo que dejaste sin guardar \(relativeText).")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.accentTextDeep)
            } icon: {
                Image(systemName: "doc.badge.clock")
                    .foregroundStyle(.tint)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Button("Descartar", role: .destructive, action: onDiscard)
                .font(.subheadline.weight(.semibold))
                .buttonStyle(.plain)
                .foregroundStyle(.warningText)
        }
        .padding(Spacing.md)
        .background(.accentSoft, in: .rect(cornerRadius: Radius.control))
    }

    private var relativeText: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = KitchenLocale.locale
        formatter.unitsStyle = .short
        return formatter.localizedString(for: savedAt, relativeTo: .now)
    }
}

#if DEBUG
#Preview("Borrador recuperado") {
    VStack {
        DraftRestoredBanner(savedAt: .now.addingTimeInterval(-300)) {}
        DraftRestoredBanner(savedAt: .now.addingTimeInterval(-300)) {}
            .dynamicTypeSize(.accessibility3)
    }
    .padding()
    .background(.canvasBackground)
}
#endif
