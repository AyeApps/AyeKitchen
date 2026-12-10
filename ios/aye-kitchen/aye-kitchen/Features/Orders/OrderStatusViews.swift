import SwiftUI
import KitchenDomain

// MARK: - Icono y color por estado (definidos una sola vez)

extension OrderStatus {
    /// Icono del estado. El lleno se usa para el paso actual.
    var iconName: String {
        switch self {
        case .pendiente: "clock"
        case .enProceso: "flame"
        case .entregado: "checkmark.circle.fill"
        case .cancelado: "xmark.circle"
        }
    }

    /// Fondo del estado: el mismo tono que usa el chip.
    var tintBackground: Color { chipTone.background }

    /// Texto e icono del estado: el mismo tono que usa el chip.
    var tintForeground: Color { chipTone.foreground }

    /// Significado del estado actual, en palabras de la cocina.
    var meaningText: String {
        switch self {
        case .pendiente: String(localized: "Aún no empiezas este pedido.")
        case .enProceso: String(localized: "Lo estás preparando.")
        case .entregado: String(localized: "Ya se entregó.")
        case .cancelado: String(localized: "Este pedido está cancelado.")
        }
    }

    /// Entregado y cancelado se ven un poco más tenues en la lista.
    var isSettled: Bool { self == .entregado || self == .cancelado }
}

// MARK: - Pastilla de estado (lista de pedidos)

/// Pastilla más grande con icono y nombre del estado.
struct OrderStatusPill: View {
    let status: OrderStatus

    var body: some View {
        HStack(spacing: Spacing.xs) {
            Image(systemName: status.iconName)
                .accessibilityHidden(true)
            Text(status.label)
        }
        .font(.subheadline.weight(.bold))
        .foregroundStyle(status.tintForeground)
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, Spacing.xs)
        .frame(minHeight: 32)
        .background(status.tintBackground, in: .capsule)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Estado: \(status.label)")
    }
}

// MARK: - Tarjeta de estado (detalle del pedido)

/// Recorrido Pendiente, En proceso, Entregado, con cancelar o reabrir aparte.
/// Cambiar de estado usa el mismo flujo de siempre: lo resuelve quien la usa en `onSelect`.
struct OrderStatusCard: View {
    let status: OrderStatus
    let onSelect: (OrderStatus) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var stepIconSize: CGFloat = 40

    private static let journey: [OrderStatus] = [.pendiente, .enProceso, .entregado]

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text("Estado del pedido")
                .sectionTitleStyle()

            if status == .cancelado {
                canceledContent
            } else {
                journeyContent
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .softCard()
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Estado del pedido: \(status.label)")
    }

    // MARK: Recorrido

    private var journeyContent: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: Spacing.sm) {
                    ForEach(Self.journey, id: \.self) { step in
                        stepButton(step, horizontalLayout: true)
                    }
                }
            } else {
                HStack(alignment: .top, spacing: 0) {
                    ForEach(Array(Self.journey.enumerated()), id: \.element) { index, step in
                        if index > 0 {
                            connector(completed: isCompleted(step) || step == status)
                        }
                        stepButton(step, horizontalLayout: false)
                    }
                }
            }

            Text(status.meaningText)
                .font(.subheadline)
                .foregroundStyle(.inkMuted)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)

            Divider()

            Button {
                onSelect(.cancelado)
            } label: {
                Text("Cancelar pedido")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.warningText)
                    .frame(minHeight: 44, alignment: .leading)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Cancelar pedido")
        }
    }

    private func isCompleted(_ step: OrderStatus) -> Bool {
        guard let current = Self.journey.firstIndex(of: status),
              let index = Self.journey.firstIndex(of: step) else { return false }
        return index < current
    }

    private func connector(completed: Bool) -> some View {
        Rectangle()
            .fill(completed ? status.tintForeground.opacity(0.5) : Color.dividerLine)
            .frame(height: 2)
            .frame(maxWidth: .infinity)
            .padding(.top, stepIconSize / 2 - 1)
            .accessibilityHidden(true)
    }

    private func stepButton(_ step: OrderStatus, horizontalLayout: Bool) -> some View {
        let isCurrent = step == status
        let completed = isCompleted(step)

        let icon = ZStack {
            Circle()
                .fill(isCurrent ? step.tintBackground : Color.neutralSoft.opacity(0.5))
            Image(systemName: completed ? "checkmark" : step.iconName)
                .font(.body.weight(isCurrent ? .heavy : .regular))
                .foregroundStyle(isCurrent ? step.tintForeground : Color.inkMuted)
        }
        .frame(width: stepIconSize, height: stepIconSize)
        .overlay {
            Circle()
                .strokeBorder(isCurrent ? step.tintForeground : Color.clear, lineWidth: 2)
        }
        .animation(Motion.animation(Motion.content, reduceMotion: reduceMotion), value: status)
        .accessibilityHidden(true)

        let name = Text(step.label)
            .font(.footnote.weight(isCurrent ? .heavy : .regular))
            .foregroundStyle(isCurrent ? Color.inkPrimary : Color.inkMuted)
            .multilineTextAlignment(horizontalLayout ? .leading : .center)
            .fixedSize(horizontal: false, vertical: true)

        return Button {
            guard !isCurrent else { return }
            onSelect(step)
        } label: {
            Group {
                if horizontalLayout {
                    HStack(spacing: Spacing.md) {
                        icon
                        name
                        Spacer(minLength: 0)
                    }
                } else {
                    VStack(spacing: Spacing.xs) {
                        icon
                        name
                    }
                    .frame(minWidth: 72)
                }
            }
            .opacity(isCurrent || completed ? 1 : 0.7)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Cambiar estado a \(step.label)")
        .accessibilityValue(isCurrent ? String(localized: "actual") : "")
    }

    // MARK: Cancelado

    private var canceledContent: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            HStack(spacing: Spacing.sm) {
                Image(systemName: OrderStatus.cancelado.iconName)
                    .accessibilityHidden(true)
                Text(OrderStatus.cancelado.label)
            }
            .font(.body.weight(.heavy))
            .foregroundStyle(OrderStatus.cancelado.tintForeground)
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.sm)
            .background(OrderStatus.cancelado.tintBackground, in: .capsule)

            Text("Este pedido está cancelado")
                .font(.subheadline)
                .foregroundStyle(.inkMuted)
                .fixedSize(horizontal: false, vertical: true)

            Divider()

            Button {
                onSelect(.pendiente)
            } label: {
                Text("Reabrir como pendiente")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.tint)
                    .frame(minHeight: 44, alignment: .leading)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Reabrir como pendiente")
        }
    }
}

// MARK: - Previews

#if DEBUG
private func previewOrder(status: OrderStatus) -> Order {
    Order(
        id: "ord-status-\(status.rawValue)",
        customerName: "Ana López",
        deliveryAt: Date().addingTimeInterval(86400),
        items: [
            OrderItem(
                recipeId: "rec-pastel",
                recipeName: "Pastel de vainilla",
                soldBy: .batch,
                quantity: "1",
                unitPriceCents: 16000,
                unitCostCentsSnapshot: 11000
            )
        ],
        status: status,
        createdAt: Date(),
        updatedAt: Date()
    )
}

private struct OrderStatusPreviewGallery: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                ForEach(OrderStatus.allCases, id: \.self) { status in
                    OrderStatusCard(status: status) { _ in }
                }
                RowGroup {
                    ForEach(OrderStatus.allCases, id: \.self) { status in
                        OrderRow(order: previewOrder(status: status))
                    }
                }
            }
            .padding(Spacing.xl)
        }
        .background(.canvasBackground)
    }
}

#Preview("Estado - claro") {
    OrderStatusPreviewGallery()
        .preferredColorScheme(.light)
}

#Preview("Estado - oscuro") {
    OrderStatusPreviewGallery()
        .preferredColorScheme(.dark)
}

#Preview("Estado - letra AX3") {
    OrderStatusPreviewGallery()
        .dynamicTypeSize(.accessibility3)
}
#endif
