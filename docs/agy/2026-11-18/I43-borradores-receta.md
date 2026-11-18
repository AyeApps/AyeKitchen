Bloque I43. Rama `main`. **Espera a que Claude audite I41** (los dos tocan `RecipeEditorView.swift` y `RecipeEditorModel.swift`). Claude dejó `DraftStore`, `DraftRestoredBanner` y las reglas en `docs/agy/_borradores.md`. Verificado: `RecipesView` abre `RecipeEditorView(mode: .create, store:)` y `RecipeDetailView` con `.edit(recipeId:)`. El editor ya tiene `hasUnsavedChanges` y un `confirmationDialog` "¿Descartar los cambios?" en Cancelar; este bloque lo reemplaza por el de `_borradores.md`.

### PROMPT PARA GEMINI — copiar desde aquí

**Bloque I43 de AyeKitchen: borradores en el editor de recetas (iOS).** Trabaja en la rama `main`. Sigue `GEMINI.md` (sobre todo "Integridad de los datos" y la regla de iOS de no compilar), `DESIGN.md`, `docs/agy/_pantallas-locales.md` y, completo, `docs/agy/_borradores.md` (las reglas de este bloque). Antes de escribir, lee completos `ios/aye-kitchen/aye-kitchen/Core/Local/DraftStore.swift`, `ios/aye-kitchen/aye-kitchen/Design/DraftRestoredBanner.swift`, `Features/Recipes/RecipeEditorView.swift` y `Features/Recipes/RecipeEditorModel.swift` (incluye lo que agregó I41: porciones por pieza).

**Alcance cerrado:** `ios/aye-kitchen/aye-kitchen/Features/Recipes/RecipeEditorView.swift` y `RecipeEditorModel.swift`. Nada más.

**Lo que ya existe y no cambia:** cómo se guarda la receta, `hasUnsavedChanges` (lo usas para saber si hay cambios), la sección "¿Cuánto sale?" con porciones por pieza, ingredientes, subrecetas y costos extra.

**Requisitos.**
1. `RecipeEditorDraft` con: nombre, descripción, texto de "Salen/Pesa/Da", unidad de rendimiento, porciones (lo necesario para restaurar el modo por pieza o total tal como estaba), y cada ingrediente o subreceta con su tipo, id, texto de cantidad, unidad por id y marca elegida si la tiene, y cada costo extra con lo que el editor guarda de él. Lee cómo el editor representa hoy sus líneas y guarda lo que haga falta para reconstruirlas igual; si alguna línea no se puede reconstruir sin cambiar algo fuera del alcance, detente y pregunta.
2. Al restaurar, una línea cuyo ingrediente o subreceta ya no existe o está borrada se omite, y el aviso lleva debajo, en `.footnote` y `.inkMuted`, "Quitamos un ingrediente que ya no existe." (o "N ingredientes").
3. Llaves: "nuevo" `DraftStore.Key.new(.recipe)`; "editar" `.edit(.recipe, id:)` con el `updatedAt` de la receta.
4. Cancelar con cambios usa el diálogo de `_borradores.md` en lugar del "¿Descartar los cambios?" de hoy.
5. Todo lo demás según `docs/agy/_borradores.md`.

**Criterios de aceptación.**
1. Revisas tu código a mano; no compiles (Claude compila Debug y Release al auditar). `git status` solo muestra los dos archivos del alcance.
2. Recetas → Nueva → nombre, 3 ingredientes, "Salen 2 piezas, cada una en 12 porciones" → deslizar → Nueva: todo igual con el aviso.
3. Editar una receta, quitar un ingrediente, Cancelar → "Guardar borrador": la receta guardada sigue con ese ingrediente y su costo no cambió; al volver a Editar, el borrador lo trae quitado.
4. Ninguna receta cambia sin tocar Guardar.

Si algo choca con el alcance (una prueba, un tipo, el linter), detente y pregunta en vez de cambiar código fuera del alcance. No dejes scripts de ayuda: bórralos. No reviertas cambios que veas en archivos fuera de tu alcance (otros agentes trabajan en ingredientes, clientes y pedidos).

### FIN DEL PROMPT PARA GEMINI
