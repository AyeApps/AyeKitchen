import Foundation
import Testing
@testable import KitchenDomain

/// Respaldos congelados (`Fixtures/backup_*.json`): copias del formato tal como lo tienen guardado los
/// usuarios reales. NUNCA se editan ni se borran; cada cambio de formato agrega uno nuevo.
/// Cada uno debe poder leerse y, al volver a guardarse, conservar cada llave y cada valor.
@Suite("Respaldos congelados: integridad de los datos de usuarios reales")
struct FrozenBackupTests {
    private static func fixtureURLs() throws -> [URL] {
        let dir = try #require(
            Bundle.module.url(forResource: "Fixtures", withExtension: nil)
                ?? Bundle.module.resourceURL
        )
        let urls = try FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent.hasPrefix("backup_") && $0.pathExtension == "json" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        return urls
    }

    @Test("Hay al menos un respaldo congelado")
    func hasFixtures() throws {
        #expect(try !Self.fixtureURLs().isEmpty)
    }

    @Test("Cada respaldo congelado se lee y al guardarse no pierde ni cambia nada")
    func everyFrozenBackupSurvivesRoundTrip() throws {
        for url in try Self.fixtureURLs() {
            let original = try Data(contentsOf: url)
            let decoded = try KitchenCoding.decode(original)
            let reencoded = try KitchenCoding.encode(decoded)

            let before = try JSONSerialization.jsonObject(with: original)
            let after = try JSONSerialization.jsonObject(with: reencoded)
            var problems: [String] = []
            Self.compare(before, after, path: url.lastPathComponent, problems: &problems)
            #expect(problems.isEmpty, "\(problems.joined(separator: "\n"))")

            // Y una segunda vuelta queda idéntica a la primera.
            #expect(try KitchenCoding.decode(reencoded) == decoded)
        }
    }

    @Test("El respaldo del 2026-11-13 conserva sus datos clave")
    func knownValues() throws {
        let url = try #require(try Self.fixtureURLs().first { $0.lastPathComponent == "backup_v1_2026-11-13.json" })
        let data = try KitchenCoding.decode(Data(contentsOf: url))
        #expect(data.ingredients.count == 4)
        #expect(data.ingredients.first { $0.id == "ing-borrado" }?.deletedAt != nil)
        let kirkland = try #require(data.presentations.first { $0.id == "pres-kirkland" })
        #expect(kirkland.packCount == 24)
        #expect(kirkland.packItemQuantity == "900")
        #expect(kirkland.packageQuantity == "21600")
        #expect(data.priceRecords.first { $0.presentationId == "pres-kirkland" }?.priceCents == 38900)
        #expect(data.orders.first?.items.count == 2)
        #expect(data.orders.first?.payments.first?.amountCents == 20000)
        #expect(data.recipes.first { $0.id == "rec-pastel" }?.salePriceCents == 45000)
        #expect(data.references.first?.sha256.count == 64)
    }

    @Test("El respaldo del 2026-11-27 conserva sus datos clave")
    func knownValues20261127() throws {
        let url = try #require(try Self.fixtureURLs().first { $0.lastPathComponent == "backup_v1_2026-11-27.json" })
        let data = try KitchenCoding.decode(Data(contentsOf: url))
        let harina = try #require(data.ingredients.first { $0.id == "ing-harina" })
        #expect(harina.wastePercent == 15)
        #expect(harina.minStock == "2000")
        let azucar = try #require(data.ingredients.first { $0.id == "ing-azucar" })
        #expect(azucar.wastePercent == nil)
        #expect(azucar.minStock == nil)
        #expect(data.stockMovements.count == 7)
        #expect(data.stockMovements.first { $0.id == "mov-6" }?.deletedAt != nil)
        #expect(data.stockMovements.first { $0.id == "mov-7" }?.kind.rawValue == "future_kind")
    }

    @Test("El respaldo del 2026-12-08 conserva sus datos clave")
    func knownValues20261208() throws {
        let url = try #require(try Self.fixtureURLs().first { $0.lastPathComponent == "backup_v1_2026-12-08.json" })
        let data = try KitchenCoding.decode(Data(contentsOf: url))
        #expect(data.schemaVersion == 1)
        let puesto = try #require(data.suppliers.first { $0.id == "sup-puesto" })
        #expect(puesto.type == .stall)
        #expect(puesto.area == "Mercado de Abastos")
        #expect(puesto.latitude == 19.4326)
        #expect(puesto.longitude == -99.1332)
        #expect(puesto.notes == "Fruta y verdura")
        let tienda = try #require(data.suppliers.first { $0.id == "sup-tienda" })
        #expect(tienda.type == nil && tienda.area == nil && tienda.latitude == nil && tienda.longitude == nil)
        #expect(data.stockMovements.first { $0.id == "mov-8" }?.supplierId == "sup-puesto")
        let granel = try #require(data.stockMovements.first { $0.id == "mov-9" })
        #expect(granel.presentationId == "pres-harina")
        #expect(granel.packages == nil)
        #expect(data.stockMovements.first { $0.id == "mov-10" }?.kind == .adjustment)
        #expect(data.stockMovements.first { $0.id == "mov-10" }?.quantity == "100")
        #expect(data.stockMovements.first { $0.id == "mov-11" }?.quantity == "-80")
    }

    @Test("El respaldo del 2026-12-08b conserva los orígenes de los conteos")
    func knownValues20261208b() throws {
        let url = try #require(try Self.fixtureURLs().first { $0.lastPathComponent == "backup_v1_2026-12-08b.json" })
        let data = try KitchenCoding.decode(Data(contentsOf: url))
        #expect(data.schemaVersion == 1)
        let positivo = try #require(data.stockMovements.first { $0.id == "mov-12" })
        #expect(positivo.kind == .count)
        #expect(positivo.quantity == "20")
        let fuentes = try #require(positivo.sources)
        #expect(fuentes.count == 2)
        #expect(fuentes[0].reason == .givenExtra && fuentes[0].presentationId == nil && fuentes[0].quantity == "10")
        #expect(fuentes[1].reason == .leftover && fuentes[1].presentationId == "pres-harina" && fuentes[1].note == "Sobró una bolsa")
        let negativo = try #require(data.stockMovements.first { $0.id == "mov-13" })
        #expect(negativo.sources?.count == 1 && negativo.sources?.first?.reason == .waste)
        #expect(data.stockMovements.first { $0.id == "mov-11" }?.sources == nil)
    }

    @Test("El respaldo del 2026-12-08c conserva el desglose por receta y marca")
    func knownValues20261208c() throws {
        let url = try #require(try Self.fixtureURLs().first { $0.lastPathComponent == "backup_v1_2026-12-08c.json" })
        let data = try KitchenCoding.decode(Data(contentsOf: url))
        #expect(data.schemaVersion == 1)
        let lala = try #require(data.stockMovements.first { $0.id == "mov-15" })
        #expect(lala.kind == .orderUse && lala.quantity == "-200" && lala.presentationId == "pres-lala" && lala.orderId == "ord-2")
        #expect(lala.uses == [StockUse(recipeId: "rec-pastel", recipeName: "Pastel", quantity: "200")])
        let nutri = try #require(data.stockMovements.first { $0.id == "mov-16" })
        #expect(nutri.presentationId == "pres-nutrileche" && nutri.uses?.first?.recipeId == "rec-frappe")
        let ajuste = try #require(data.stockMovements.first { $0.id == "mov-17" })
        #expect(ajuste.kind == .adjustment && ajuste.presentationId == "pres-lala" && ajuste.uses == nil)
        #expect(data.stockMovements.first { $0.id == "mov-2" }?.uses == nil)
    }

    @Test("El respaldo del 2026-12-08d conserva el conteo por fuente")
    func knownValues20261208d() throws {
        let url = try #require(try Self.fixtureURLs().first { $0.lastPathComponent == "backup_v1_2026-12-08d.json" })
        let data = try KitchenCoding.decode(Data(contentsOf: url))
        #expect(data.schemaVersion == 1)
        let conteo = try #require(data.stockMovements.first { $0.id == "mov-18" })
        #expect(conteo.kind == .count && conteo.quantity == "-400" && conteo.countedQuantity == "4000")
        #expect(conteo.counts == [
            StockCounted(presentationId: "pres-lala", quantity: "1500"),
            StockCounted(presentationId: "pres-nutrileche", quantity: "1500"),
            StockCounted(presentationId: nil, quantity: "1000"),
        ])
        #expect(data.stockMovements.first { $0.id == "mov-12" }?.counts == nil)
        #expect(data.stockOnHand(ingredientId: "ing-leche") == 4000)
        #expect(data.stockBySource(ingredientId: "ing-leche").reduce(Decimal(0)) { $0 + $1.expected } == 4000)
    }

    /// Todo lo que hay en `before` debe estar igual en `after` (un `null` en `before` equivale a no estar).
    /// `after` puede traer llaves de más (campos nuevos con valor por defecto).
    private static func compare(_ before: Any, _ after: Any?, path: String, problems: inout [String]) {
        switch before {
        case let dict as [String: Any]:
            guard let afterDict = after as? [String: Any] else {
                problems.append("\(path): era un objeto y ya no"); return
            }
            for (key, value) in dict {
                if value is NSNull, afterDict[key] == nil || afterDict[key] is NSNull { continue }
                guard let afterValue = afterDict[key] else {
                    problems.append("\(path).\(key): se perdió"); continue
                }
                compare(value, afterValue, path: "\(path).\(key)", problems: &problems)
            }
        case let array as [Any]:
            guard let afterArray = after as? [Any], afterArray.count == array.count else {
                problems.append("\(path): la lista cambió de tamaño"); return
            }
            for (i, value) in array.enumerated() {
                compare(value, afterArray[i], path: "\(path)[\(i)]", problems: &problems)
            }
        default:
            let a = before as? NSObject
            let b = after as? NSObject
            if a != b {
                problems.append("\(path): \(String(describing: before)) → \(String(describing: after ?? "nada"))")
            }
        }
    }
}
