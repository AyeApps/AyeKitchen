import Foundation

// MARK: - Grupos del catálogo tolerantes a mayúsculas y acentos (K8)
//
// Pedido del usuario (2026-11-17): al escribir el grupo de un ingrediente, que salgan los que ya usó
// para no escribirlos de nuevo y que "lacteos", "Lácteos" y "LÁCTEOS " no queden como grupos distintos.
// Nada de esto reescribe datos guardados: solo cambia cómo se agrupan, se filtran y se sugieren.

struct CatalogGroupCluster {
    let key: String
    let totalCount: Int
    let title: String
}

extension KitchenData {
    /// Clave para comparar grupos: sin espacios a los lados, espacios internos repetidos como uno solo,
    /// sin distinguir mayúsculas ni acentos ("  LÁCTEOS  " y "lacteos" dan la misma clave). Vacía si el texto lo es.
    public static func catalogGroupKey(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        let words = trimmed.components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }
        let singleSpaced = words.joined(separator: " ")
        return singleSpaced
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "es_MX"))
            .lowercased(with: Locale(identifier: "es_MX"))
    }

    /// Cómo se muestra el grupo al que pertenece `raw`: entre los ingredientes activos con la misma clave,
    /// la forma escrita más usada (empate: la primera con `localizedStandardCompare`). Si ningún ingrediente
    /// activo tiene esa clave, devuelve `raw` sin espacios a los lados.
    public func catalogGroupTitle(for raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let key = Self.catalogGroupKey(trimmed)
        guard !key.isEmpty else { return trimmed }
        if let cluster = activeCatalogGroupClusters().first(where: { $0.key == key }) {
            return cluster.title
        }
        return trimmed
    }

    /// Grupos ya usados para sugerir en el formulario de ingrediente: uno por clave (con su `catalogGroupTitle`),
    /// los más usados primero y empates por nombre. Si `text` tiene clave no vacía, solo los grupos cuya clave
    /// contiene esa clave.
    public func catalogGroupSuggestions(matching text: String = "") -> [String] {
        let queryKey = Self.catalogGroupKey(text)
        var clusters = activeCatalogGroupClusters()
        if !queryKey.isEmpty {
            clusters = clusters.filter { $0.key.contains(queryKey) }
        }
        clusters.sort { a, b in
            if a.totalCount != b.totalCount {
                return a.totalCount > b.totalCount
            }
            return a.title.localizedStandardCompare(b.title) == .orderedAscending
        }
        return clusters.map(\.title)
    }

    /// Si `text` tiene la misma clave que el grupo de algún otro ingrediente activo (sin contar
    /// `excludingIngredientId`), devuelve el `catalogGroupTitle` de ese grupo; si no, nulo.
    /// El formulario lo usa al guardar para no crear una variante nueva de un grupo que ya existe.
    public func existingCatalogGroup(matching text: String, excludingIngredientId: String? = nil) -> String? {
        let targetKey = Self.catalogGroupKey(text)
        guard !targetKey.isEmpty else { return nil }
        return activeCatalogGroupClusters(excludingIngredientId: excludingIngredientId)
            .first(where: { $0.key == targetKey })?
            .title
    }

    func activeCatalogGroupClusters(excludingIngredientId: String? = nil) -> [CatalogGroupCluster] {
        var countsByKey: [String: (total: Int, forms: [String: Int])] = [:]
        for ing in ingredients where ing.isActive {
            if let excludingId = excludingIngredientId, ing.id == excludingId {
                continue
            }
            guard let rawGroup = ing.group else { continue }
            let trimmed = rawGroup.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            let key = Self.catalogGroupKey(trimmed)
            guard !key.isEmpty else { continue }

            var entry = countsByKey[key] ?? (total: 0, forms: [:])
            entry.total += 1
            entry.forms[trimmed, default: 0] += 1
            countsByKey[key] = entry
        }

        return countsByKey.compactMap { key, entry in
            guard let title = bestCatalogGroupTitle(from: entry.forms) else { return nil }
            return CatalogGroupCluster(key: key, totalCount: entry.total, title: title)
        }
    }
}

private func bestCatalogGroupTitle(from forms: [String: Int]) -> String? {
    forms.keys.sorted { a, b in
        let countA = forms[a] ?? 0
        let countB = forms[b] ?? 0
        if countA != countB {
            return countA > countB
        }
        return a.localizedStandardCompare(b) == .orderedAscending
    }.first
}
