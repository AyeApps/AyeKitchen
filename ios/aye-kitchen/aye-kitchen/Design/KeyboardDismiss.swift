import SwiftUI
import UIKit

/// Formas de cerrar el teclado en pantallas con campos de texto (pedido del usuario, 2026-11-17):
/// deslizar la lista hacia abajo lo baja junto con el dedo, y un botón "Listo" arriba del teclado lo cierra
/// (los teclados numéricos no traen tecla para cerrarse).
///
/// Se pone **una sola vez por pantalla**, en la vista que está dentro del `NavigationStack` de esa pantalla
/// o sheet (donde van `.navigationTitle` y `.toolbar`), nunca en vistas hijas ni en filas: si dos vistas de
/// la misma jerarquía lo ponen, iOS muestra el botón "Listo" repetido.
struct KeyboardDismissModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Listo") {
                        dismissKeyboard()
                    }
                    .fontWeight(.semibold)
                }
            }
    }
}

extension View {
    /// Ver `KeyboardDismissModifier`.
    func keyboardDismissable() -> some View {
        modifier(KeyboardDismissModifier())
    }
}

/// Cierra el teclado esté donde esté el foco.
@MainActor
func dismissKeyboard() {
    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
}
