import Foundation

/// Borradores de formularios (pedido del usuario, 2026-11-18): si sales de un ingrediente, receta, pedido o
/// cliente sin guardar, lo que llenaste se queda guardado aparte y vuelve la próxima vez que abras ese
/// formulario. Nada llega a tus datos hasta que tocas Guardar.
///
/// Integridad de los datos:
/// - Los borradores NO son parte de `KitchenData` ni del respaldo: viven en
///   `Application Support/Kitchen/<cuenta>/drafts/<tipo>-<id|new>.json`, junto al archivo de la cuenta.
///   Cambiar el formato de un borrador no afecta los datos; si uno no se puede leer, se ignora y se borra.
/// - Un borrador de edición recuerda el `updatedAt` del registro cuando se empezó. Si el registro cambió
///   después (o ya no existe), el borrador ya no aplica: `load` lo descarta y devuelve nulo.
/// - "Borrar mis datos" los borra (`LocalReset.eraseAllData`); "Eliminar cuenta" se los lleva con la carpeta.
///
/// Sin cuenta abierta (previews, sin sesión) todo es no-op.
///
/// Uso desde un formulario (el detalle lo dicen los specs I42–I44):
/// 1. El modelo define un `struct <Form>Draft: Codable` con los campos que la persona escribe (texto tal cual).
/// 2. Al abrir: `DraftStore.shared.load(key, as: <Form>Draft.self, currentUpdatedAt:)` y, si hay, llenar campos
///    y mostrar `DraftRestoredBanner`.
/// 3. Al salir sin guardar (Cancelar → "Guardar borrador", deslizar la hoja, app a segundo plano) y con cambios:
///    `save(_:for:baseUpdatedAt:)`. Sin cambios: `discard`.
/// 4. Al guardar con éxito o al tocar "Descartar": `discard`.
@MainActor
final class DraftStore {
    static let shared = DraftStore()

    enum Kind: String, Sendable {
        case ingredient, recipe, order, customer, shopping
    }

    /// Un borrador por formulario: el de "nuevo" (`recordId` nulo) y uno por registro que se edita.
    struct Key: Hashable, Sendable {
        let kind: Kind
        let recordId: String?

        static func new(_ kind: Kind) -> Key { Key(kind: kind, recordId: nil) }
        static func edit(_ kind: Kind, id: String) -> Key { Key(kind: kind, recordId: id) }

        var fileName: String {
            let safeId = (recordId ?? "new").replacingOccurrences(of: "/", with: "_")
            return "\(kind.rawValue)-\(safeId).json"
        }
    }

    struct Draft<Value: Codable>: Codable {
        var value: Value
        var savedAt: Date
        /// `updatedAt` del registro cuando se empezó a editar; nulo en borradores de "nuevo".
        var baseUpdatedAt: Date?
    }

    private let fileManager = FileManager.default
    private let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        return e
    }()
    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()

    private init() {}

    /// El borrador guardado, o nulo si no hay, no se puede leer o (en edición) el registro cambió desde entonces.
    /// `currentUpdatedAt`: el `updatedAt` actual del registro que se edita (nulo en "nuevo").
    func load<Value: Codable>(_ key: Key, as type: Value.Type, currentUpdatedAt: Date? = nil) -> Draft<Value>? {
        guard let url = fileURL(for: key), fileManager.fileExists(atPath: url.path) else { return nil }
        guard let data = try? Data(contentsOf: url),
              let draft = try? decoder.decode(Draft<Value>.self, from: data) else {
            discard(key)
            return nil
        }
        if key.recordId != nil {
            guard let base = draft.baseUpdatedAt, let current = currentUpdatedAt,
                  abs(base.timeIntervalSince(current)) < 0.001 else {
                discard(key)
                return nil
            }
        }
        return draft
    }

    func hasDraft(_ key: Key) -> Bool {
        guard let url = fileURL(for: key) else { return false }
        return fileManager.fileExists(atPath: url.path)
    }

    func save<Value: Codable>(_ value: Value, for key: Key, baseUpdatedAt: Date? = nil) {
        guard let url = fileURL(for: key) else { return }
        let draft = Draft(value: value, savedAt: .now, baseUpdatedAt: baseUpdatedAt)
        guard let data = try? encoder.encode(draft) else { return }
        try? fileManager.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: url, options: [.atomic, .completeFileProtection])
    }

    func discard(_ key: Key) {
        guard let url = fileURL(for: key) else { return }
        try? fileManager.removeItem(at: url)
    }

    /// Todos los borradores de la cuenta abierta ("Borrar mis datos").
    func discardAll() {
        guard let folder = folderURL() else { return }
        try? fileManager.removeItem(at: folder)
    }

    private func folderURL() -> URL? {
        guard let accountId = LocalStore.shared.openAccountId,
              let base = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return nil
        }
        return base.appendingPathComponent("Kitchen", isDirectory: true)
            .appendingPathComponent(accountId, isDirectory: true)
            .appendingPathComponent("drafts", isDirectory: true)
    }

    private func fileURL(for key: Key) -> URL? {
        folderURL()?.appendingPathComponent(key.fileName)
    }
}
