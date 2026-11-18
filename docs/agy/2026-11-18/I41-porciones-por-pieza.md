Bloque I41. Rama `main`. Corre solo (toca `RecipeEditorView.swift` y `RecipeEditorModel.swift`, que acaban de cambiar en I39 y en el arreglo f448f25). Pedido del usuario (2026-11-18, captura de "¿Cuánto sale?" con "Salen 2 piezas" y "En total salen 2 porciones"): con 100 g de harina a $10 el kilo ($1 en total), 2 galletas cuestan $0.50 cada una; si cada galleta se parte en 2 porciones, espera $0.25 por porción. Hoy la app guarda `servings` como el TOTAL de porciones de la receta y KitchenKit calcula `costPerServingCents = costo de la tanda / servings` (`CostingIndex.swift`, cerca de la línea 590), así que con 2 piezas y "2 porciones" da $0.50. El cálculo es correcto para un total; lo confuso es la pantalla: "La parto en porciones" y el ejemplo del pastel se leen como "cada pieza la parto en N". Decisión de Claude (2026-11-18): en piezas se pregunta por pieza y se guarda el total (piezas × porciones por pieza); en peso y volumen sigue siendo el total. No cambia KitchenKit, el formato ni el cálculo; nada guardado se reescribe solo.

### PROMPT PARA GEMINI — copiar desde aquí

**Bloque I41 de AyeKitchen: en recetas por piezas, las porciones se piden por pieza (iOS).** Trabaja en la rama `main`. Sigue `GEMINI.md` (sobre todo "Integridad de los datos" y la regla de iOS de no compilar), `DESIGN.md` y `docs/agy/_pantallas-locales.md`. Antes de escribir, lee completos `ios/aye-kitchen/aye-kitchen/Features/Recipes/RecipeEditorView.swift` (sobre todo `yieldSection`, `yieldQuantityRow`, `servingsToggleBinding`, `servingsSection`, `yieldSummary` y `showsSinglePieceWithoutServingsHint`) y `RecipeEditorModel.swift` (`servings`, `initialServings`, `hasChanges` y `save()`). Lee sin modificar, en `ios/KitchenKit/Sources/KitchenDomain/Costing/CostingIndex.swift`, dónde se calcula `costPerServingCents`.

**Alcance cerrado:** `RecipeEditorView.swift` y `RecipeEditorModel.swift` en `ios/aye-kitchen/aye-kitchen/Features/Recipes/`, y en `RecipeDetailView.swift` solo `costColumn(cost:)` (requisito 9). Nada más.

**Lo que ya existe y no cambia:** `Recipe.servings` sigue siendo el total de porciones de toda la receta (eso guarda y eso usa el costo); KitchenKit, el formato y el cálculo no cambian. La sección se sigue viendo como hoy (título, selector, campo fijo al centro con las palabras a los lados, interruptor "La parto en porciones" y su texto de ayuda). En peso (g) y volumen (ml) todo funciona igual que hoy ("En total salen N porciones").

**Requisitos.**
1. **Modo "por pieza".** Aplica cuando la unidad es piezas y la cantidad de piezas se lee como un número entero mayor que cero. En ese modo, el renglón del contador dice "Cada pieza la parto en" + "N porción/porciones", y el contador cambia las porciones por pieza (mínimo 1). Lo que se guarda en `servings` es piezas × porciones por pieza.
2. **Estado en el modelo.** Agrega a `RecipeEditorModel` las porciones por pieza (entero opcional, solo en memoria) y una forma clara de obtener el total que se guarda. El total se calcula a partir de las piezas de ese momento: si la persona cambia "Salen 2 piezas" a "Salen 3 piezas" con 2 por pieza, el total pasa de 4 a 6. `save()` guarda ese total en `servings`. Fuera del modo por pieza, `servings` funciona como hoy.
3. **Al abrir una receta guardada.** Si es de piezas con un número entero de piezas, tiene `servings` y `servings` se divide exacto entre las piezas, abre en modo por pieza con porciones por pieza = `servings` / piezas (24 piezas con 48 porciones abre como "Cada pieza la parto en 2"). Si no se divide exacto (por ejemplo 24 piezas y 10 porciones) o las piezas no son enteras, abre en el modo de hoy ("En total salen 10 porciones") y se queda así mientras la persona no cambie nada. Abrir y guardar sin tocar nada guarda exactamente el mismo `servings`, y `hasChanges` sigue siendo falso.
4. **Cambios de modo mientras se edita.** Si la persona cambia la unidad a piezas o escribe un número entero de piezas con el interruptor encendido, pasa a modo por pieza. Si había un total que se divide exacto, se convierte; si no, empieza en 1 por pieza. Si cambia a peso o volumen, pasa a modo total con el total que tenía (piezas × por pieza). Si las piezas dejan de ser un entero válido (campo vacío o "2.5"), muestra el modo total con el último total calculado. Nunca se guarda un `servings` menor que 1 ni con decimales.
5. **Interruptor.** Al encenderlo en modo por pieza empieza en 1 porción por pieza (total = piezas). Al apagarlo, `servings` vuelve a nulo como hoy.
6. **Resumen** (`yieldSummary`), en modo por pieza:
   - 1 pieza: "Te sale 1 pieza que partes en N porciones." (como hoy).
   - Más de una pieza: "Te salen 2 piezas; cada una la partes en 2 porciones: 4 porciones en total."
   - Con 1 porción por pieza: "Te salen 2 piezas, una porción cada una."
   En modo total, los textos de hoy. Plurales de unidades con `UnitName`, como hoy.
7. Cada cambio entre modos se anima con `Motion.content` respetando "Reducir movimiento", como el resto de la sección.
9. **Costo por pieza en el detalle.** En `RecipeDetailView.costColumn(cost:)`, debajo de "Te cuesta", si la receta es de piezas y salen más de 1, agrega antes del renglón "por porción" otro igual con "$X por pieza": `CostingMath.roundToCents` sobre `cost.costPerYieldUnit` leído como `Decimal` (KitchenKit ya lo calcula como costo de la tanda / piezas, en las mismas unidades que `batchCostCents`). Lee en `CostingIndex.swift` cómo se llena `costPerYieldUnit` para confirmar las unidades antes de usarlo; si no es lo que dice aquí, detente y pregunta. Mismo estilo que el renglón de porción.
10. **Previews:** agrega "Galletas — 2 piezas, 2 porciones por pieza", con `servings` 4 guardado, que abre en modo por pieza con 2.

**Criterios de aceptación.**
1. Revisas tu código a mano; no compiles (Claude compila Debug y Release al auditar). `git status` solo muestra los tres archivos del alcance.
2. El caso del usuario: receta de 2 piezas con "Cada pieza la parto en 2 porciones" se guarda con `servings` = 4; con un costo de $1, el detalle dice "Te cuesta $1.00", "$0.50 por pieza" y "$0.25 por porción".
3. Pastel: 1 pieza y 12 porciones se ve y se guarda igual que hoy (12).
4. Una receta guardada con 24 piezas y 10 porciones abre en modo total con 10 y, sin tocarla, se guarda con 10.
5. En peso y volumen nada cambia respecto a hoy.

Si algo choca con el alcance (una prueba, un tipo, el linter), detente y pregunta en vez de cambiar código fuera del alcance. No dejes scripts de ayuda: bórralos. No reviertas cambios que veas en archivos fuera de tu alcance.

### FIN DEL PROMPT PARA GEMINI
