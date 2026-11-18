import SwiftUI
import UIKit

/// Movimiento de la app (pedido del usuario, 2026-11-18: "pequeñas animaciones que la hagan sentir más amigable").
///
/// Reglas:
/// - Cortas y suaves: confirman lo que pasó, nunca hacen esperar. Nada dura más de `Motion.screen`.
/// - Con "Reducir movimiento" activo (Ajustes de iOS) no hay desplazamientos ni escalas: solo fundido.
///   Usa `Motion.animation(_:reduceMotion:)` y `.kitchenScreenTransition()` en vez de valores sueltos.
/// - No se anima lo que el usuario escribe ni las listas largas al cargar.
enum Motion {
    /// Cambio de pantalla completa: entrar, preparar datos, abrir la app.
    static let screen: Animation = .smooth(duration: 0.45)
    /// Algo aparece, desaparece o cambia dentro de una pantalla (una fila, un aviso, una sección).
    static let content: Animation = .smooth(duration: 0.28)
    /// Respuesta rápida a un toque (selección, chip, contador).
    static let tap: Animation = .snappy(duration: 0.2)

    /// La animación a usar respetando "Reducir movimiento": con él activo, un fundido corto.
    static func animation(_ animation: Animation, reduceMotion: Bool) -> Animation {
        reduceMotion ? .easeInOut(duration: 0.2) : animation
    }
}

extension AnyTransition {
    /// Entrada de una pantalla completa: aparece desde un poco más pequeña y se desvanece al salir.
    static let kitchenScreen: AnyTransition = .asymmetric(
        insertion: .opacity.combined(with: .scale(scale: 0.97)),
        removal: .opacity
    )
}

private struct KitchenScreenTransitionModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.transition(reduceMotion ? .opacity : .kitchenScreen)
    }
}

extension View {
    /// Transición para cada rama de un `switch` de pantallas completas (ver `RootView`).
    func kitchenScreenTransition() -> some View {
        modifier(KitchenScreenTransitionModifier())
    }
}

/// Vibración corta al terminar algo con éxito (guardar, registrar un pago).
/// Se llama justo antes de `dismiss()`: un `.sensoryFeedback` en la sheet no alcanza a sonar porque la vista se va.
/// iOS no vibra si la persona lo apagó en Ajustes (Sonidos y vibración › Vibración del sistema).
enum Haptics {
    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func error() {
        UINotificationFeedbackGenerator().notificationOccurred(.error)
    }

    /// Toque ligero al elegir algo (un chip, un interruptor propio).
    static func selection() {
        UISelectionFeedbackGenerator().selectionChanged()
    }
}
