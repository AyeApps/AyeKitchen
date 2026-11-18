import Foundation
import Testing
@testable import KitchenDomain

@Suite("Cómo se muestran y capturan las equivalencias (K8)")
struct ConversionDisplayTests {
    @Test("isPerPiece es verdadero solo para .pz")
    func isPerPieceUnit() {
        #expect(ConversionDisplay.isPerPiece(.pz) == true)
        #expect(ConversionDisplay.isPerPiece(.g) == false)
        #expect(ConversionDisplay.isPerPiece(.ml) == false)
    }

    @Test("Base g y ml devuelven lo mismo en ambos sentidos")
    func baseGAndMlIdentity() {
        #expect(ConversionDisplay.shownAmount(quantityInBase: "125", baseUnit: .g) == "125")
        #expect(ConversionDisplay.quantityInBase(fromShown: "125", baseUnit: .g) == "125")

        #expect(ConversionDisplay.shownAmount(quantityInBase: "250", baseUnit: .ml) == "250")
        #expect(ConversionDisplay.quantityInBase(fromShown: "250", baseUnit: .ml) == "250")

        #expect(ConversionDisplay.shownAmount(quantityInBase: "0.5", baseUnit: .g) == "0.5")
        #expect(ConversionDisplay.quantityInBase(fromShown: "0.5", baseUnit: .g) == "0.5")
    }

    @Test("Base pz: 50 se guarda como 0.02 y 0.02 se muestra como 50")
    func basePzFifty() {
        #expect(ConversionDisplay.quantityInBase(fromShown: "50", baseUnit: .pz) == "0.02")
        #expect(ConversionDisplay.shownAmount(quantityInBase: "0.02", baseUnit: .pz) == "50")
    }

    @Test("Base pz: 3 se guarda como 0.3333333333 y eso se muestra como 3")
    func basePzThree() {
        #expect(ConversionDisplay.quantityInBase(fromShown: "3", baseUnit: .pz) == "0.3333333333")
        #expect(ConversionDisplay.shownAmount(quantityInBase: "0.3333333333", baseUnit: .pz) == "3")
    }

    @Test("Valores inválidos (0, -1, abc, vacío) dan nulo en ambas funciones")
    func invalidValuesReturnNil() {
        let invalidInputs = ["0", "-1", "abc", "", "   ", "-0.5"]
        for input in invalidInputs {
            #expect(ConversionDisplay.shownAmount(quantityInBase: input, baseUnit: .g) == nil)
            #expect(ConversionDisplay.shownAmount(quantityInBase: input, baseUnit: .ml) == nil)
            #expect(ConversionDisplay.shownAmount(quantityInBase: input, baseUnit: .pz) == nil)

            #expect(ConversionDisplay.quantityInBase(fromShown: input, baseUnit: .g) == nil)
            #expect(ConversionDisplay.quantityInBase(fromShown: input, baseUnit: .ml) == nil)
            #expect(ConversionDisplay.quantityInBase(fromShown: input, baseUnit: .pz) == nil)
        }
    }

    @Test("Número tan grande que el inverso redondea a cero da nulo")
    func hugeNumberRoundingToZero() {
        // En quantityInBase (escala 10 decimales): 1 / 100_000_000_000 = 1e-11 -> redondea a 0
        #expect(ConversionDisplay.quantityInBase(fromShown: "100000000000", baseUnit: .pz) == nil)
        #expect(ConversionDisplay.quantityInBase(fromShown: "1000000000000", baseUnit: .pz) == nil)

        // En shownAmount (escala 6 decimales): 1 / 10_000_000 = 1e-7 -> redondea a 0
        #expect(ConversionDisplay.shownAmount(quantityInBase: "10000000", baseUnit: .pz) == nil)
    }
}
