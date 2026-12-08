import Foundation
import KitchenDomain

/// Decide cuándo pedir la valoración de App Store: una sola vez, al guardar la primera receta.
enum ReviewPrompt {
    static let key = "review.requestedAfterFirstRecipe"

    /// Toca pedir solo si no se pidió antes, el guardado fue en modo crear
    /// y, tras guardar, hay exactamente una receta activa.
    static func shouldRequest(
        mode: RecipeEditorMode,
        activeRecipeCount: Int,
        defaults: UserDefaults = .standard
    ) -> Bool {
        guard !defaults.bool(forKey: key) else { return false }
        guard case .create = mode else { return false }
        return activeRecipeCount == 1
    }

    static func markRequested(defaults: UserDefaults = .standard) {
        defaults.set(true, forKey: key)
    }
}
