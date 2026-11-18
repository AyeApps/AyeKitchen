import Foundation

// MARK: - Grupos del catálogo tolerantes a mayúsculas y acentos (K8)
//
// Pedido del usuario (2026-11-17): al escribir el grupo de un ingrediente, que salgan los que ya usó
// para no escribirlos de nuevo y que "lacteos", "Lácteos" y "LÁCTEOS " no queden como grupos distintos.
// Nada de esto reescribe datos guardados: solo cambia cómo se agrupan, se filtran y se sugieren.

extension KitchenData {
    /// Clave para comparar grupos: sin espacios a los lados, espacios internos repetidos como uno solo,
    /// sin distinguir mayúsculas ni acentos ("  LÁCTEOS  " y "lacteos" dan la misma clave). Vacía si el texto lo es.
    public static func catalogGroupKey(_ raw: String) -> String {
        // ESQUELETO K8: cuerpo provisional.
        raw.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Cómo se muestra el grupo al que pertenece `raw`: entre los ingredientes activos con la misma clave,
    /// la forma escrita más usada (empate: la primera con `localizedStandardCompare`). Si ningún ingrediente
    /// activo tiene esa clave, devuelve `raw` sin espacios a los lados.
    public func catalogGroupTitle(for raw: String) -> String {
        // ESQUELETO K8: cuerpo provisional.
        raw.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Grupos ya usados para sugerir en el formulario de ingrediente: uno por clave (con su `catalogGroupTitle`),
    /// los más usados primero y empates por nombre. Si `text` tiene clave no vacía, solo los grupos cuya clave
    /// contiene esa clave.
    public func catalogGroupSuggestions(matching text: String = "") -> [String] {
        // ESQUELETO K8: cuerpo provisional.
        catalogGroups()
    }

    /// Si `text` tiene la misma clave que el grupo de algún otro ingrediente activo (sin contar
    /// `excludingIngredientId`), devuelve el `catalogGroupTitle` de ese grupo; si no, nulo.
    /// El formulario lo usa al guardar para no crear una variante nueva de un grupo que ya existe.
    public func existingCatalogGroup(matching text: String, excludingIngredientId: String? = nil) -> String? {
        // ESQUELETO K8: cuerpo provisional.
        nil
    }
}
