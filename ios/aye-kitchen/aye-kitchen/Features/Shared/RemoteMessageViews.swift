import SwiftUI
import KitchenDomain

/// Lo que hace el botón de un aviso. Solo abre lo que pasa la lista blanca de `ContentSafety`.
enum RemoteActions {
    static func perform(_ message: PlannedMessage, openURL: OpenURLAction) {
        guard let kind = message.ctaKind else { return }
        switch kind {
        case .url:
            if let value = message.ctaValue, ContentSafety.isAllowedURL(value), let url = URL(string: value) {
                openURL(url)
            }
        case .store:
            openURL(UpdateAvailability.shared.updateURL)
        case .route:
            if let value = message.ctaValue, ContentSafety.isAllowedRoute(value) {
                RemoteRoutes.shared.pending = value
            }
        default:
            break
        }
    }
}

// MARK: - Tarjetas en Inicio

/// Las tarjetas de avisos de Inicio (máximo dos). Mostrar una tarjeta registra que se mostró.
struct RemoteCardsSection: View {
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var reported: Set<String> = []

    var body: some View {
        let cards = MessageStore.shared.sessionCards
        if !cards.isEmpty {
            VStack(spacing: Spacing.md) {
                ForEach(cards) { card in
                    RemoteMessageCard(
                        message: card,
                        onAction: { RemoteActions.perform(card, openURL: openURL) },
                        onDismiss: {
                            withAnimation(Motion.animation(Motion.content, reduceMotion: reduceMotion)) {
                                MessageStore.shared.markDismissed(card.id)
                            }
                        })
                    .onAppear {
                        if reported.insert(card.id).inserted {
                            MessageStore.shared.markShown(card.id)
                        }
                    }
                }
            }
        }
    }
}

struct RemoteMessageCard: View {
    let message: PlannedMessage
    let onAction: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
                Text(message.title)
                    .font(.subheadline.weight(.heavy))
                    .foregroundStyle(.accentTextDeep)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)

                Spacer(minLength: 0)

                if message.dismissible {
                    Button(action: onDismiss) {
                        Image(systemName: "xmark")
                            .font(.footnote.weight(.bold))
                            .foregroundStyle(.inkMuted)
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Cerrar aviso")
                }
            }

            if !message.body.isEmpty {
                Text(message.body)
                    .font(.body)
                    .foregroundStyle(.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let label = message.ctaLabel, message.ctaKind != nil {
                Button(action: onAction) {
                    Text(label)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.accentTextDeep)
                        .frame(minHeight: 44, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.accentSoft, in: .rect(cornerRadius: Radius.card))
        .overlay {
            RoundedRectangle(cornerRadius: Radius.card)
                .strokeBorder(.borderLine, lineWidth: 1)
        }
        .accessibilityElement(children: .contain)
    }
}

// MARK: - Hoja de aviso

/// Hoja de un aviso remoto. Un aviso crítico no cerrable no tiene botón de cerrar ni se desliza:
/// si no trae botón propio se agrega "Entendido" para que la persona no quede atrapada.
struct RemoteMessageSheet: View {
    let message: PlannedMessage
    let onAction: () -> Void
    let onClose: () -> Void

    private var isLocked: Bool { !message.dismissible }
    private var hasCTA: Bool { message.ctaLabel != nil && message.ctaKind != nil }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.lg) {
                    Text(message.title)
                        .font(.title2.weight(.heavy))
                        .foregroundStyle(.inkPrimary)
                        .accessibilityAddTraits(.isHeader)

                    if !message.body.isEmpty {
                        Text(message.body)
                            .font(.body)
                            .foregroundStyle(.inkPrimary)
                    }

                    if let label = message.ctaLabel, hasCTA {
                        Button(label) {
                            onAction()
                            onClose()
                        }
                        .buttonStyle(.kitchenPrimary)
                    }

                    if isLocked && !hasCTA {
                        Button("Entendido", action: onClose)
                            .buttonStyle(.kitchenPrimary)
                    }
                }
                .padding(Spacing.xl)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(.canvasBackground)
            .toolbar {
                if !isLocked {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Cerrar", action: onClose)
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .interactiveDismissDisabled(isLocked)
    }
}

// MARK: - Aviso de actualización

struct UpdateNoticeSheet: View {
    let version: String
    let onUpdate: () -> Void
    let onLater: () -> Void

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                Text("Hay una versión nueva")
                    .font(.title2.weight(.heavy))
                    .foregroundStyle(.inkPrimary)
                    .accessibilityAddTraits(.isHeader)

                Text("Versión \(version)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.accentTextDeep)

                Text("Actualiza para tener las últimas mejoras.")
                    .font(.body)
                    .foregroundStyle(.inkPrimary)

                Button("Actualizar", action: onUpdate)
                    .buttonStyle(.kitchenPrimary)

                Button("Ahora no", action: onLater)
                    .buttonStyle(.kitchenSecondary)

                Spacer(minLength: 0)
            }
            .padding(Spacing.xl)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.canvasBackground)
        }
        .presentationDetents([.medium, .large])
    }
}

#if DEBUG
/// `PlannedMessage` no tiene inicializador público: se obtiene planeando un aviso de ejemplo.
private let previewCard: PlannedMessage = {
    let message = RemoteMessage(
        id: "p1", type: .promo,
        title: ["es": "Prueba las cotizaciones"],
        body: ["es": "Arma una cotización y mándala por WhatsApp en un minuto."],
        cta: RemoteCTA(label: ["es": "Ver novedades"], kind: .route, value: "whats-new"),
        channels: RemoteChannels(card: true, sheet: true), priority: 1)
    let config = RemoteConfig(appId: "kitchen", messages: [message])
    return MessagePlanner.plan(
        config: config, now: Date(), appVersion: AppVersion("1.0")!, language: "es",
        states: [:], surface: .card).first!
}()

#Preview("Tarjeta") {
    VStack {
        RemoteMessageCard(message: previewCard, onAction: {}, onDismiss: {})
        RemoteMessageCard(message: previewCard, onAction: {}, onDismiss: {})
            .dynamicTypeSize(.accessibility3)
    }
    .padding()
    .background(.canvasBackground)
}

#Preview("Tarjeta oscuro") {
    RemoteMessageCard(message: previewCard, onAction: {}, onDismiss: {})
        .padding()
        .background(.canvasBackground)
        .preferredColorScheme(.dark)
}

#Preview("Hoja de aviso") {
    RemoteMessageSheet(message: previewCard, onAction: {}, onClose: {})
}

#Preview("Hoja de aviso crítico oscuro") {
    var critical = previewCard
    critical.type = .critical
    critical.dismissible = false
    critical.ctaLabel = nil
    critical.ctaKind = nil
    return RemoteMessageSheet(message: critical, onAction: {}, onClose: {})
        .preferredColorScheme(.dark)
}

#Preview("Aviso de actualización") {
    UpdateNoticeSheet(version: "2.3.0", onUpdate: {}, onLater: {})
}

#Preview("Aviso de actualización oscuro") {
    UpdateNoticeSheet(version: "2.3.0", onUpdate: {}, onLater: {})
        .preferredColorScheme(.dark)
}
#endif
