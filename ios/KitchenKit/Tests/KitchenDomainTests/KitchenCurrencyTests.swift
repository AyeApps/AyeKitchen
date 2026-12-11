import Foundation
import Testing
@testable import KitchenDomain

@Suite("Moneda del negocio")
struct KitchenCurrencyTests {
    private let mexico = Locale(identifier: "es_MX")
    private let unitedStates = Locale(identifier: "en_US")

    @Test("Pesos en español de México se ven igual que antes", arguments: [0, 5, 18640, 123_450, -2500])
    func pesosUnchanged(cents: Int) {
        let before = (Decimal(cents) / 100).formatted(.currency(code: "MXN").locale(mexico))
        #expect(KitchenCurrency.format(cents: cents, code: "MXN", locale: mexico) == before)
    }

    @Test("En inglés, dólares y pesos salen solo con el signo de pesos", arguments: ["USD", "MXN"])
    func dollarSignInEnglish(code: String) {
        #expect(KitchenCurrency.format(cents: 123_450, code: code, locale: unitedStates) == "$1,234.50")
    }

    @Test("Euros")
    func euros() {
        #expect(KitchenCurrency.format(cents: 123_450, code: "EUR", locale: unitedStates) == "€1,234.50")
        #expect(KitchenCurrency.format(cents: 123_450, code: "EUR", locale: mexico) == "€1,234.50")
    }

    @Test("Un código fuera de la lista se formatea sin fallar")
    func unlistedCode() {
        let text = KitchenCurrency.format(cents: 123_450, code: "CHF", locale: unitedStates)
        #expect(text.contains("CHF"))
        #expect(text.contains("1,234.50"))
        #expect(KitchenCurrency.symbol(for: "CHF", locale: unitedStates) == "CHF")
    }

    @Test("La lista ofrece las diez monedas")
    func offeredCodes() {
        #expect(KitchenCurrency.offered.map(\.code)
            == ["MXN", "USD", "CAD", "EUR", "GBP", "GTQ", "PEN", "DOP", "ARS", "BRL"])
    }

    @Test("Cada moneda tiene símbolo y nombre, y su importe usa ese símbolo", arguments: KitchenCurrency.offered)
    func symbolAndName(currency: KitchenCurrency) {
        #expect(!currency.symbol.isEmpty)
        #expect(!currency.name.isEmpty)
        #expect(currency.name != currency.code)
        for locale in [mexico, unitedStates] {
            let text = KitchenCurrency.format(cents: 123_450, code: currency.code, locale: locale)
            #expect(text.hasPrefix(currency.symbol))
            #expect(text.hasSuffix("1,234.50"))
        }
    }

    @Test("Una moneda guardada fuera de la lista también se ofrece")
    func optionsKeepSavedCode() {
        #expect(KitchenCurrency.options(including: "USD") == KitchenCurrency.offered)
        let options = KitchenCurrency.options(including: "CHF")
        #expect(options.count == KitchenCurrency.offered.count + 1)
        #expect(options.last?.code == "CHF")
    }

    @Test("Moneda sugerida según la región")
    func suggestedByRegion() {
        #expect(KitchenCurrency.suggestedCode(for: unitedStates) == "USD")
        #expect(KitchenCurrency.suggestedCode(for: mexico) == "MXN")
        #expect(KitchenCurrency.suggestedCode(for: Locale(identifier: "es_PE")) == "PEN")
        #expect(KitchenCurrency.suggestedCode(for: Locale(identifier: "ja_JP")) == "MXN")
    }

    @Test("Al leer un precio escrito se quita el símbolo")
    func removesSymbol() {
        func clean(_ text: String, _ code: String) -> String {
            KitchenCurrency.removingSymbol(from: text, code: code, locale: mexico)
        }
        #expect(clean("$250", "MXN") == "250")
        #expect(clean("R$250", "BRL") == "250")
        #expect(clean("S/250", "PEN") == "250")
        #expect(clean("€250", "EUR") == "250")
        #expect(clean("$250", "EUR") == "250")
    }
}
