import Foundation
import Testing

@Suite("Catálogos de traducción")
struct LocalizationCatalogTests {
    static let catalogs = [
        "KitchenKit/Sources/KitchenDomain/Localizable.xcstrings",
        "aye-kitchen/aye-kitchen/Localizable.xcstrings",
        "aye-kitchen/aye-kitchen/InfoPlist.xcstrings",
    ]

    /// Tipos de los marcadores (`%@`, `%lld`…), sin importar el orden; `%%` no cuenta.
    private func placeholders(_ text: String) -> [String] {
        text.replacingOccurrences(of: "%%", with: "")
            .matches(of: /%(?:\d+\$)?(lld|ld|d|@|lf|f)/)
            .map { String($0.output.1) }
            .sorted()
    }

    @Test("Toda llave tiene inglés y conserva sus marcadores", arguments: catalogs)
    func complete(path: String) throws {
        let ios = URL(filePath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: ios.appending(path: path))
        let root = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let strings = try #require(root["strings"] as? [String: [String: Any]])

        func value(_ node: Any?) -> String? {
            ((node as? [String: Any])?["stringUnit"] as? [String: Any])?["value"] as? String
        }

        for (key, entry) in strings where entry["shouldTranslate"] as? Bool != false {
            let localizations = entry["localizations"] as? [String: Any]
            let english = localizations?["en"] as? [String: Any]
            let plural = (english?["variations"] as? [String: Any])?["plural"] as? [String: Any]
            let values = plural.map { $0.values.compactMap { value($0) } } ?? [value(english)].compactMap { $0 }
            #expect(!values.isEmpty, "Sin inglés: \(key)")

            let spanish = value(localizations?["es"]) ?? key
            for text in values {
                #expect(!text.isEmpty || spanish.isEmpty, "Inglés vacío: \(key)")
                #expect(placeholders(text) == placeholders(spanish), "Marcadores distintos: \(key) → \(text)")
            }
        }
    }
}
