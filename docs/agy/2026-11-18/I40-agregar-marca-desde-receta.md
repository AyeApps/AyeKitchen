Bloque I40. Rama `main`. Corre en paralelo con K9, I37, I38 e I39 (ninguno toca `BrandChoiceSheet.swift`; I37 solo agrega una vibración dentro de `BrandFormView`, que aquí solo se presenta). Pedido del usuario (2026-11-18, captura de la hoja "Huevo" que se abre desde el costo de una receta): "al tocar ver marcas del ingrediente debería haber un botón para agregar otras marcas". Verificado por Claude: `BrandChoiceModel.presentations` se calcula de `store.data` cada vez, así que una marca nueva aparece sola en la lista; `BrandFormView(mode: .create(ingredientId:), store:, onSave:)` ya crea una marca para un ingrediente (así lo usa `IngredientBrandsSection`); el id del ingrediente en la hoja es `line.refId`. No cambia KitchenKit ni el formato.

### PROMPT PARA GEMINI — copiar desde aquí

**Bloque I40 de AyeKitchen: agregar otra marca desde la hoja de elegir marca en una receta (iOS).** Trabaja en la rama `main`. Sigue `GEMINI.md` (sobre todo la regla de iOS de no compilar), `DESIGN.md` y `docs/agy/_pantallas-locales.md`. Antes de escribir, lee completo `ios/aye-kitchen/aye-kitchen/Features/Recipes/BrandChoiceSheet.swift` y `BrandChoiceModel.swift`; en `Features/Catalog/IngredientBrandsSection.swift` cómo presenta `BrandFormView(mode: .create(ingredientId:), store:)` con `.sheet`; y el `init` de `BrandFormView` en `Features/Catalog/BrandFormView.swift` (sin modificarlo). Lee también `ios/aye-kitchen/aye-kitchen/Design/Motion.swift`.

**Alcance cerrado:** solo `ios/aye-kitchen/aye-kitchen/Features/Recipes/BrandChoiceSheet.swift` (incluye sus previews). Nada más. `BrandFormView.swift` lo está tocando otro agente: no lo modifiques, solo preséntalo.

**Lo que ya existe y no cambia:** elegir una marca, "Como en la base", el aviso de versión base, el manejo de errores al guardar, y el enlace "Ver marcas del ingrediente" (sigue cerrando la hoja y llamando `onOpenIngredient`).

**Requisitos.**
1. Agrega un botón "Agregar otra marca" con ícono `plus.circle.fill`, en `.body.weight(.semibold)` y color `Color.accentColor`, igual al botón "Agregar equivalencia" del formulario de ingrediente. Va debajo de la lista de marcas (`brandsList`) y antes de "Ver marcas del ingrediente". Si el ingrediente no tiene marcas (`emptyStateView`), el mismo botón va ahí debajo del texto, con el título "Agregar marca", y el texto vacío cambia a "Todavía no tiene marcas." (ya no dice "Agrégalas en Catálogo").
2. Al tocarlo se abre `BrandFormView(mode: .create(ingredientId: line.refId), store: <el mismo store de la hoja>)` en `.sheet`. Para eso guarda el `store` que recibe el `init` en una propiedad. Pon el `.sheet` en la vista dentro del `NavigationStack` (donde están `.navigationTitle` y `.toolbar`), no dentro de `RowGroup` ni de filas.
3. Al volver con una marca guardada, aparece en la lista sola (no hace falta recargar). Usa el `onSave` de `BrandFormView` para recordar el id de la marca nueva y resaltar esa fila una vez con un fondo `.accentSoft` que se desvanece con `Motion.content` (respeta "Reducir movimiento"). No la elijas automáticamente: la persona la toca para usarla, como las demás.
4. Mientras `isSaving` es verdadero, el botón está desactivado.
5. Previews: agrega uno con un ingrediente sin marcas que muestre "Agregar marca".

**Criterios de aceptación.**
1. Revisas tu código a mano; no compiles (Claude compila Debug y Release al auditar). `git status` solo muestra `BrandChoiceSheet.swift`.
2. Desde el costo de una receta: Huevo → "Agregar otra marca" → guardar "Bachoco · Walmart" → la hoja sigue abierta con San Juan y Bachoco, Bachoco resaltada, y al tocarla se elige como siempre.
3. Cancelar el formulario de marca regresa a la hoja sin cambios.

Si algo choca con el alcance (una prueba, un tipo, el linter), detente y pregunta en vez de cambiar código fuera del alcance. No dejes scripts de ayuda: bórralos. No reviertas cambios que veas en archivos fuera de tu alcance (otros agentes trabajan en KitchenKit, en Recetas y en otras pantallas).

### FIN DEL PROMPT PARA GEMINI
