import SwiftUI

/// Hoja de novedades. Con una sola entrada es el aviso al actualizar; con varias, el historial.
struct WhatsNewView: View {
    let entries: [WhatsNewEntry]
    var closeTitle: String = String(localized: "Entendido")
    let onClose: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = 40

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.section) {
                ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                    if index > 0 { Divider() }
                    entryView(entry, isLatest: index == 0)
                }

                Button(closeTitle, action: onClose)
                    .buttonStyle(.kitchenPrimary)
                    .padding(.top, Spacing.sm)
            }
            .padding(.horizontal, Spacing.xl)
            .padding(.vertical, Spacing.xxl)
        }
        .background(.canvasBackground)
        .presentationDragIndicator(.visible)
    }

    private func entryView(_ entry: WhatsNewEntry, isLatest: Bool) -> some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                if isLatest {
                    Image(systemName: "sparkles")
                        .font(.largeTitle)
                        .foregroundStyle(.tint)
                        .accessibilityHidden(true)
                }
                Text(entry.title)
                    .font(isLatest ? .title2.weight(.bold) : .title3.weight(.bold))
                    .foregroundStyle(.accentTextDeep)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                if let date = entry.displayDate {
                    Text(date)
                        .font(.subheadline)
                        .foregroundStyle(.inkMuted)
                }
            }

            ForEach(entry.items) { item in
                itemRow(item)
            }
        }
    }

    @ViewBuilder
    private func itemRow(_ item: WhatsNewItem) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.sm))
            : AnyLayout(HStackLayout(alignment: .top, spacing: Spacing.md))
        layout {
            Image(systemName: item.icon)
                .font(.title3)
                .foregroundStyle(.tint)
                .frame(width: iconSize, height: iconSize)
                .background(.accentSoft, in: .rect(cornerRadius: Radius.control))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(item.title)
                    .font(.headline)
                    .foregroundStyle(.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(item.body)
                    .font(.subheadline)
                    .foregroundStyle(.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Previews

#if DEBUG
private enum WhatsNewPreviewData {
    static let current = WhatsNewEntry(
        version: "2.2.0", date: "2026-12-08", title: "Novedades de AyeKitchen 2.2", showOnUpdate: true,
        items: [
            WhatsNewItem(icon: "shippingbox", title: "Inventario por marca y a granel",
                         body: "Ahora ves cuánto tienes de cada marca y de lo que compras a granel."),
            WhatsNewItem(icon: "bell", title: "Recordatorios de entregas",
                         body: "Te avisamos el día de la entrega y si te faltan ingredientes para un pedido."),
        ])
    static let previous = WhatsNewEntry(
        version: "2.1.0", date: "2026-11-20", title: "Novedades de AyeKitchen 2.1", showOnUpdate: true,
        items: [
            WhatsNewItem(icon: "lightbulb", title: "Consejos en cada pantalla",
                         body: "Pequeños mensajes que te explican cada función la primera vez."),
        ])
}

#Preview("Novedades - Una versión") {
    WhatsNewView(entries: [WhatsNewPreviewData.current], onClose: {})
}

#Preview("Novedades - Con anterior, oscuro") {
    WhatsNewView(entries: [WhatsNewPreviewData.current, WhatsNewPreviewData.previous], closeTitle: "Listo", onClose: {})
        .preferredColorScheme(.dark)
}

#Preview("Novedades - Letra grande") {
    WhatsNewView(entries: [WhatsNewPreviewData.current], onClose: {})
        .dynamicTypeSize(.accessibility3)
}
#endif
