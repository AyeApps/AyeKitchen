Bloque I36. Rama `main`. Corre en paralelo con K8, I34 e I35 (ninguno toca `PackageSizeField.swift`). Pedido del usuario (2026-11-17): "que la opción de paquetes grandes esté en las demás modalidades, no solo en se pesa; que sea una opción para activar la compra por mayoreo en los 3 tipos". Verificado por Claude en el código: las reglas `createPresentation` / `updatePresentation` de KitchenKit ya aceptan `packCount` + `packItemQuantity` + `packItemUnitId` para cualquier base (g, ml o pz) y validan entre 1 y 10,000 piezas; lo que lo limita es solo `PackageSizeInput.isPiecesMode`, que hoy se activa solo si la base no es pieza y se elige una unidad de piezas en el menú. No cambia el formato guardado ni KitchenKit.

### PROMPT PARA GEMINI — copiar desde aquí

**Bloque I36 de AyeKitchen: compra por mayoreo como opción en los tres tipos de ingrediente (pantalla).** Trabaja en la rama `main`. Sigue `GEMINI.md` (sobre todo "Integridad de los datos" y la regla de iOS de no compilar), `DESIGN.md` y `docs/agy/_pantallas-locales.md`. Antes de escribir, lee completo `ios/aye-kitchen/aye-kitchen/Features/Catalog/PackageSizeField.swift`, y en `Features/Catalog/BrandFormView.swift` y `Features/Catalog/IngredientFormView.swift` cómo usan `packageSize` (`isPiecesMode`, `packCount`, `packItemQuantityText`, `selectedPackItemUnit`, `load(presentation:)`) al guardar y al mostrar el resumen. Lee también, sin modificarlas, las reglas `createPresentation` y `updatePresentation` en `ios/KitchenKit/Sources/KitchenDomain/Rules/CatalogRules.swift` para ver qué reciben.

**Alcance cerrado:** solo `ios/aye-kitchen/aye-kitchen/Features/Catalog/PackageSizeField.swift` (incluidos sus previews). Nada más. `BrandFormView.swift` e `IngredientFormView.swift` los están tocando otros agentes por otra cosa: no los toques. Por eso la API que ellos usan de `PackageSizeInput` (`isPiecesMode`, `packCount`, `packItemQuantityText`, `selectedPackItemUnit`, `quantityText`, `selectedUnit`, `isValid`, `totalInBase`, `totalInBaseText`, `load(presentation:)`, `updateBaseUnit`, `updateConversions` y el init) conserva nombres, tipos y significado. Si para cumplir algo de abajo necesitas cambiar uno de esos dos archivos, detente y pregunta.

**Lo que ya existe y no cambia:** KitchenKit y el formato guardado; el paquete simple ("1 kg", "900 ml", "12 pz") tal como funciona hoy; las validaciones y avisos de piezas (entero, entre 1 y 10,000); el total "En total: …".

**Requisitos.**
1. Agrega a `PackageSizeInput` una propiedad observable `isBulk` (compra por mayoreo), falsa por defecto. `isPiecesMode` pasa a significar exactamente `isBulk` para los tres tipos (g, ml y pz). Todo lo que hoy depende de `isPiecesMode` (`piecesDecimal`, `packCount`, `piecesWarningText`, `isValid`, `totalInBase`, los bordes de error) sigue igual, ahora con esa condición.
2. En `PackageSizeField`, debajo del título "Tamaño del paquete", un `Toggle` con el texto "Compra por mayoreo" y debajo, en letra chica y color tenue, "Una caja o reja con varias piezas iguales.". Con letra grande el texto se acomoda en varias líneas sin cortarse.
3. **Apagado (paquete simple):** un campo de cantidad y el menú de unidad, como hoy. El menú ofrece las unidades de la misma base del ingrediente (primero la de factor "1") y las que tienen equivalencia en el ingrediente; ya no ofrece las de base pieza para un ingrediente de g o ml salvo que tengan equivalencia.
4. **Encendido (mayoreo):** dos renglones.
   - "¿Cuántas trae?": campo de cantidad (`quantityText`) y menú solo con unidades de base pieza (pz primero, luego docena y las demás de base pieza). Esto da `packCount` como hoy (2 docenas = 24).
   - "Cada una trae": campo `packItemQuantityText` y menú `availablePackItemUnits` (las de la misma base del ingrediente, como hoy). En un ingrediente de base pz esto permite, por ejemplo, 12 paquetes de 30 pz.
   - Debajo, un ejemplo según la base: g "Por ejemplo, una caja de 10 bolsas de 1 kg."; ml "Por ejemplo, una reja de 24 botes de 900 ml."; pz "Por ejemplo, una caja de 12 paquetes de 30 piezas." Y el total "En total: …" cuando sea válido, como hoy.
5. **Al encender:** si la unidad elegida no es de base pieza, elige pz; si el campo de cantidad tenía algo que no es un entero de piezas, déjalo vacío. Rellena "Cada una trae" como hoy lo hace `onEnterPiecesMode` (si hay equivalencia de pz y la base no es pz). **Al apagar:** vuelve a la unidad por defecto del paquete simple y deja vacío `packItemQuantityText`; no inventes una cantidad.
6. **Cargar una marca** (`load(presentation:)`): si tiene `packCount` y `packItemQuantity`, `isBulk` queda encendido con esos valores (como hoy); si no, apagado. Una marca guardada se ve igual que antes de este bloque y, si no se toca, se vuelve a guardar con los mismos números.
7. `updateBaseUnit` y `updateConversions` (el usuario cambia el tipo en el formulario de ingrediente) no apagan ni encienden `isBulk`; solo vuelven a validar las unidades de los dos menús según el modo.
8. Previews: uno por cada base con mayoreo encendido (g, ml y pz), además de los que ya existan.

**Criterios de aceptación.**
1. Revisas tu código a mano; no compiles (Claude compila Debug y Release al auditar). `git status` solo muestra `PackageSizeField.swift`.
2. En un ingrediente que se cuenta (pz) se puede guardar una marca "12 × 30 pz" y queda con `packCount` 12, `packItemQuantity` "30" y `packageQuantity` "360" (lo calcula la regla).
3. En un ingrediente que se pesa, la reja "24 × 900 ml" de antes y "10 × 1 kg" se capturan igual que hoy, pero encendiendo el interruptor.
4. Ningún uso de `PackageSizeInput` en `BrandFormView.swift` o `IngredientFormView.swift` deja de compilar por un cambio de nombre o de tipo.

Si algo choca con el alcance (una prueba, un tipo, el linter), detente y pregunta en vez de cambiar código fuera del alcance. No dejes scripts de ayuda: bórralos. No reviertas cambios que veas en archivos fuera de tu alcance (otros agentes trabajan en KitchenKit y en otras pantallas de Catálogo).

### FIN DEL PROMPT PARA GEMINI
