Bloque I39. Rama `main`. Corre en paralelo con K9, I37 e I38 (I37 ya no toca `Features/Recipes/`). Pedidos del usuario (2026-11-18): "en recetas se me hace confuso el cuánto rinde, porque tenemos las piezas, gramos o mililitros y abajo porciones, se podría confundir y solo aumentar porciones, hay que mejorar esta parte", y en la lista de ingredientes de una receta "25 mililitro" debe decir "25 mililitros". Claude ya dejó `UnitName` en `Core/Format/Quantity.swift` (`UnitName.withQuantity(_:name:)`, `forQuantity`, `plural`, probado: "25 mililitros", "1 taza", "0.5 tazas", "2 onzas líquidas", "3 tazas de café", "2 nueces", "2 g"), `Haptics.success()` y `Motion` en `Design/Motion.swift`, y un texto nuevo del consejo `RecipeYieldTip`. No cambia el formato guardado: `yieldQuantity`, `yieldUnit` y `servings` se guardan igual que hoy.

### PROMPT PARA GEMINI — copiar desde aquí

**Bloque I39 de AyeKitchen: "¿Cuánto sale?" más claro y unidades en plural en recetas (iOS).** Trabaja en la rama `main`. Sigue `GEMINI.md` (sobre todo "Integridad de los datos" y la regla de iOS de no compilar), `DESIGN.md` y `docs/agy/_pantallas-locales.md`. Antes de escribir, lee completos `ios/aye-kitchen/aye-kitchen/Features/Recipes/RecipeEditorView.swift` y `RecipeEditorModel.swift`; en `RecipeDetailView.swift`, `yieldDescription(recipe:)`, `yieldUnitWord` y `detailText`; y `UnitName` al final de `ios/aye-kitchen/aye-kitchen/Core/Format/Quantity.swift` y `ios/aye-kitchen/aye-kitchen/Design/Motion.swift`.

**El problema que resuelve.** Hoy la sección "¿Cuánto rinde?" tiene un campo de cantidad que arranca en "1", un selector Piezas/Gramos/Mililitros y, abajo, un contador "Porciones". La persona sube las porciones y deja "1 pieza" sin darse cuenta, o no entiende cuál de los dos usa el costo. La cantidad con su unidad es lo principal (con eso se calcula el costo por pieza, gramo o mililitro); las porciones son opcionales y solo dicen en cuántas partes se divide todo lo que sale.

**Alcance cerrado:** `ios/aye-kitchen/aye-kitchen/Features/Recipes/RecipeEditorView.swift`, `RecipeEditorModel.swift` y `RecipeDetailView.swift`. Nada más. `Core/`, `Design/` y KitchenKit son de Claude o de otros agentes: si te falta algo ahí, detente y pregunta.

**Lo que ya existe y no cambia:** cómo se guarda la receta (`yieldQuantity`, `yieldUnit`, `servings` con los mismos valores y validaciones; `servings` nulo = sin porciones), el valor inicial "1" de `yieldQuantity` en una receta nueva, los cálculos de costo y la detección de cambios (`hasChanges` con sus valores iniciales). Abrir y guardar una receta sin tocar nada guarda exactamente lo mismo.

**Requisitos.**
1. **Título y orden.** La sección se llama "¿Cuánto sale?". Primero el selector, con la pregunta "¿Cómo la cuentas?" en `.subheadline.weight(.bold)` arriba y las opciones "Piezas", "Peso (g)" y "Volumen (ml)" (mismas etiquetas `BaseUnit.pz`, `.g`, `.ml`; segmentado con letra normal y menú con letra grande, como hoy).
2. **La cantidad se lee como frase.** Debajo, en un renglón: un texto antes del campo según la unidad: pz "Salen", g "Pesa en total", ml "Da en total"; luego el campo de `yieldQuantity` (el mismo de hoy) y, después del campo, la unidad en palabras con `UnitName.forQuantity(yieldQuantity parseado o "2" si no se lee, name:)` usando "pieza", "gramo" o "mililitro" (así dice "Salen [24] piezas", "Pesa en total [1,200] gramos", "Da en total [1] mililitro"). Con letra grande el texto va arriba y el campo con su unidad debajo.
3. **Porciones como paso opcional y subordinado.** Debajo, un `Toggle` "La parto en porciones" (encendido si `servings` no es nulo). Debajo del interruptor, en `.footnote` y `.inkMuted`: "Opcional. Por ejemplo, un pastel que partes en 12 rebanadas. Te decimos cuánto cuesta cada porción." Al encenderlo, `servings` pasa a 1 si era nulo y aparece el renglón del contador (`Stepper` de hoy) con el texto "En total salen" + "N porción/porciones". Al apagarlo, `servings` vuelve a nulo. El contador ya no puede bajar a nulo por sí solo: su mínimo es 1 (para quitar porciones se apaga el interruptor). Aparece y desaparece con `Motion.content` respetando "Reducir movimiento".
4. **Resumen en palabras** al final de la sección, en `.subheadline` y `.tint`, que se actualiza al escribir:
   - Sin porciones: "Te salen 24 piezas." / "Te salen 1,200 gramos." (singular si es 1: "Te sale 1 pieza.").
   - Con porciones y pz con cantidad 1: "Te sale 1 pieza que partes en 12 porciones."
   - Con porciones y pz con cantidad mayor a 1: "Te salen 24 piezas en 12 porciones (2 piezas por porción)." Si no da exacto, el número por porción con `Quantity.format` redondeado a 2 decimales.
   - Con porciones y g o ml: "Te salen 2,000 gramos en 12 porciones (unos 166.67 gramos por porción)."
   - Si la cantidad no se lee como número: no muestres resumen.
   Todas las unidades con `UnitName` (nada de plurales a mano).
5. **Aviso suave del caso confuso**: si la unidad es pz, la cantidad es 1 y hay porciones, no pasa nada (es el pastel). Si la unidad es pz, la cantidad es 1, NO hay porciones y la receta tiene ingredientes, muestra debajo del resumen en `.footnote` y `.inkMuted`: "¿Te sale más de una pieza? Escribe cuántas para saber cuánto cuesta cada una." No bloquea guardar.
6. **Plurales de unidades en recetas.** `formatQuantityAndUnit(quantity:unitName:)` en `RecipeEditorModel.swift` pasa a devolver `UnitName.withQuantity(quantity, name: unitName)` (borra la lista de casos a mano; conserva la firma para no tocar a quien la llama). En `RecipeDetailView`, `detailText` arma la cantidad con `UnitName.withQuantity(line.quantity, name: line.unitName)` en sus dos casos, y `yieldDescription` usa `UnitName` para la palabra de la unidad de rendimiento (si `yieldUnitWord` queda sin uso, bórrala). El texto de porciones de `yieldDescription` no cambia.
7. **Vibración al guardar** en `RecipeEditorView`: `Haptics.success()` justo antes del `dismiss()` que sigue a un guardado exitoso; no en Cancelar ni en descartar cambios. Si no está claro cuál es el camino de éxito, detente y pregunta.
8. **Previews:** agrega en `RecipeEditorView` uno con una receta de 1 pieza y 12 porciones (pastel) y otro con 24 piezas sin porciones, con datos armados en el archivo.

**Criterios de aceptación.**
1. Revisas tu código a mano; no compiles (Claude compila Debug y Release al auditar). `git status` solo muestra los tres archivos del alcance.
2. Una receta existente con `servings` nulo abre con el interruptor apagado; una con `servings` 12 lo abre encendido con 12; guardarlas sin tocar nada no cambia nada.
3. La línea "Huevo · 25 mililitro" del editor ahora dice "25 mililitros", y en el detalle igual.
4. Ningún plural escrito a mano en los tres archivos para unidades (piezas/porciones de los textos fijos sí pueden ir escritos).

Si algo choca con el alcance (una prueba, un tipo, el linter), detente y pregunta en vez de cambiar código fuera del alcance. No dejes scripts de ayuda: bórralos. No reviertas cambios que veas en archivos fuera de tu alcance (otros agentes trabajan en KitchenKit, en el formulario de ingrediente y en otras pantallas).

### FIN DEL PROMPT PARA GEMINI
