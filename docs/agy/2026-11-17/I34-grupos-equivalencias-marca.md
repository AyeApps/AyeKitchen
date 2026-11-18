Bloque I34. Rama `main`. Corre en paralelo con K8 (solo `ios/KitchenKit/`) e I35 (otras pantallas, no toca los archivos de aquí). Pedidos del usuario (2026-11-17): (1) en "Grupo" del ingrediente, que salgan los grupos ya usados y no se separen por mayúsculas o acentos; (2) en un ingrediente que se cuenta, la equivalencia debe decir "1 pieza = X g" y no "1 gramo = X pz"; (3) la primera vez que se toca "Agregar marca" el sheet se abre y se cierra solo; (4) poder cerrar el teclado. Claude ya dejó en KitchenKit `Rules/CatalogGroups.swift` y `Rules/ConversionDisplay.swift` (K8 llena su lógica) y en la app `Design/KeyboardDismiss.swift` (`.keyboardDismissable()`, ya funciona). Causa del punto 3, verificada en el código: en `IngredientBrandsSection` los modificadores `.sheet`, `.confirmationDialog` y `.alert` están sobre un `Group` dentro de una sección de `List`, así que SwiftUI los copia en cada fila hija y quedan varios sheets ligados al mismo booleano.

### PROMPT PARA GEMINI — copiar desde aquí

**Bloque I34 de AyeKitchen: sugerencias de grupo, equivalencias por pieza, sheet de "Agregar marca" y teclado (pantallas).** Trabaja en la rama `main`. Sigue `GEMINI.md` (sobre todo "Integridad de los datos" y la regla de iOS de no compilar), `DESIGN.md` y `docs/agy/_pantallas-locales.md`. Antes de escribir, lee completos `ios/KitchenKit/Sources/KitchenDomain/Rules/CatalogGroups.swift` y `Rules/ConversionDisplay.swift` (sus comentarios explican qué hace cada función; K8 llena la lógica en paralelo, tú solo las llamas y escribes contra esas firmas aunque veas el cuerpo provisional), `ios/aye-kitchen/aye-kitchen/Design/KeyboardDismiss.swift`, y en la app `Features/Catalog/IngredientFormView.swift`, `Features/Catalog/IngredientDetailView.swift`, `Features/Catalog/IngredientBrandsSection.swift`, `Features/Catalog/CatalogModel.swift`, `Features/Recipes/RecipeLineModel.swift`, `Features/Recipes/RecipeLineSheet.swift` y `Core/Format/Quantity.swift`. Como modelo visual de las sugerencias, `categorySection` en `Features/Finance/ExpenseFormView.swift`.

**Alcance cerrado (rutas bajo `ios/aye-kitchen/aye-kitchen/`):**
- `Features/Catalog/IngredientFormView.swift`
- `Features/Catalog/IngredientDetailView.swift`
- `Features/Catalog/IngredientBrandsSection.swift`
- `Features/Catalog/CatalogModel.swift`
- `Features/Catalog/ConversionsHelpSheet.swift`
- `Features/Recipes/RecipeLineModel.swift`
- `Features/Recipes/RecipeLineSheet.swift`
- `Core/Tips/KitchenTips.swift`: solo el texto de `IngredientConversionsTip` (excepción a la regla 8 de `_pantallas-locales.md`).
- Nada más. No toques `ios/KitchenKit/`, `Design/` ni `project.pbxproj`. No toques `BrandFormView.swift` ni otras pantallas (I35 trabaja en ellas).

**Lo que ya existe y no cambia:** el formato guardado y las reglas de KitchenKit; el resto del formulario de ingrediente (nombre, cómo lo mides, primera marca, notas, guardado); los filtros del catálogo (`CatalogFilterSheet` sigue usando `model.groups`); la lógica de costo de la línea de receta.

**Parte A: sugerencias de grupo (`IngredientFormView.swift`).**
1. Debajo del campo "Grupo", si `store.data.catalogGroupSuggestions(matching: model.group)` no está vacía, muestra el título "Grupos usados:" y las sugerencias como cápsulas en una fila con desplazamiento horizontal, con el mismo estilo que `categorySection` de `ExpenseFormView` (incluido el estilo de seleccionada). Tocar una cápsula pone ese texto exacto en `model.group`. Una cápsula se ve seleccionada cuando `KitchenData.catalogGroupKey` del campo es igual a la de la cápsula.
2. El texto de ayuda "Ejemplo: Lácteos, Harinas…" se muestra solo cuando no hay ninguna sugerencia (sin filtrar por texto, es decir, cuando la usuaria aún no tiene grupos).
3. El campo "Grupo" usa mayúscula al inicio de cada palabra (parámetro `capitalization: .words` de `KitchenTextField`).
4. Al guardar (crear y editar), después de quitar espacios: si `store.data.existingCatalogGroup(matching:excludingIngredientId:)` devuelve un grupo (en edición se pasa el id del ingrediente; al crear, nulo), se guarda ese texto en vez del escrito. Si no, lo escrito, como hoy. Esto solo afecta lo que la usuaria está guardando ahora; nunca recorras ni cambies otros ingredientes.

**Parte B: grupos del catálogo (`CatalogModel.swift`).**
5. En `sections`, agrupa por `KitchenData.catalogGroupKey` del grupo (no por el texto). El `id` de la sección es la clave y el título es `store.data.catalogGroupTitle(for:)` de cualquiera de sus ingredientes. Las secciones se siguen ordenando por título como hoy y "Otros" sigue al final.

**Parte C: equivalencias por pieza.**
6. `IngredientFormView.swift`, struct `FormConversion`: agrega la abreviatura de la unidad (`KitchenUnit.abbreviation`, sale de `costingIndex().unitsById` al cargar y del `KitchenUnit` en `addConversion`) y dos campos para recordar lo cargado: el `quantityInBase` original y el texto que se mostró al cargar.
7. Al cargar un ingrediente, el texto del campo es `Quantity.format` de `ConversionDisplay.shownAmount(quantityInBase:baseUnit:)` (si da nulo, el valor guardado formateado, como hoy).
8. La fila de equivalencia (las dos variantes, normal y letra grande) con `ConversionDisplay.isPerPiece(model.baseUnit)`: verdadero → a la izquierda "1 pieza =" y a la derecha la abreviatura de la unidad de la equivalencia ("1 pieza = [50] g"); falso → como hoy ("1 taza = [125] g").
9. Todo lugar del modelo que arma `IngredientConversion` desde el formulario (`currentConversions` y el armado de `conversionInputs` en el guardado) convierte así: el texto pasa por `Quantity.parse` y luego por `ConversionDisplay.quantityInBase(fromShown:baseUnit:)` con la base actual del formulario. **Regla de integridad:** si la equivalencia vino del ingrediente guardado, la base del formulario sigue siendo la del ingrediente guardado y el texto del campo es idéntico al que se mostró al cargar, se usa el `quantityInBase` original sin recalcular. La validación de campos inválidos sigue marcando en rojo lo que no es un número mayor que cero (incluido un inverso que da nulo).
10. `IngredientDetailView.swift`, sección "Equivalencias": con base pz muestra "1 pieza = \<cantidad mostrada\> \<abreviatura de la unidad\>" usando `shownAmount` y `Quantity.format`; con g o ml, como hoy.
11. `RecipeLineModel.swift` y `RecipeLineSheet.swift` (pregunta de equivalencia al agregar una línea de receta con una medida sin equivalencia): con base pz, la tarjeta pregunta "La \<ingrediente\> la compras por piezas. ¿Cuánto es 1 pieza de \<ingrediente\> en \<unidad\>? Solo te lo preguntamos una vez." (ajusta el caso `.pz` de `equivalenceQuestionText`), la fila dice "1 pieza =" [campo] \<unidad elegida\>, y la etiqueta de accesibilidad nombra la unidad elegida. En el modelo, tanto el cálculo `quantityInBase` (rama de `equivalenceQuantity`) como `saveLine` convierten lo escrito con `Quantity.parse` y luego `ConversionDisplay.quantityInBase(fromShown:baseUnit:)` con la base del ingrediente. Con g o ml todo queda como hoy.
12. `KitchenTips.swift`: el mensaje de `IngredientConversionsTip` termina "Ejemplo: 1 taza de harina = 125 g; si lo cuentas por pieza, 1 huevo = 50 g." `ConversionsHelpSheet.swift`: agrega después del segundo párrafo uno nuevo: "Si lo compras por pieza, te preguntamos cuánto pesa o mide una pieza. Ejemplo: 1 huevo = 50 g."

**Parte D: sheet de "Agregar marca" (`IngredientBrandsSection.swift`).**
13. Saca `.sheet`, `.confirmationDialog` y `.alert` del `Group` que envuelve las filas y ponlos sobre una sola vista que no se repite: el botón "Agregar marca". `.onAppear` y `.onChange` del tip también van sobre ese botón. Comportamiento igual al de hoy: el sheet abre `BrandFormView` en modo crear, el diálogo de borrar y el aviso de error funcionan igual. Revisa que no quede ningún otro modificador de presentación sobre el `Group`.

**Parte E: teclado.**
14. Aplica `.keyboardDismissable()` una sola vez en `IngredientFormView` (sobre la `List` que está dentro de su `NavigationStack`) y una sola vez en `RecipeLineSheet` (sobre su contenido raíz dentro de su `NavigationStack`, si lo tiene; si no tiene `NavigationStack` propio, detente y pregunta). No lo pongas en vistas hijas.

**Criterios de aceptación.**
1. Revisas tu código a mano; no compiles (Claude compila Debug y Release al auditar). `git status` solo muestra archivos del alcance.
2. Una equivalencia guardada que no se toca se vuelve a guardar con el mismo `quantityInBase` exacto.
3. Un ingrediente nuevo que se cuenta, con "1 pieza = 50 g", queda guardado con `quantityInBase` "0.02" para la unidad gramo.
4. Escribir "lacteos" en un ingrediente cuando ya existe "Lácteos" lo guarda como "Lácteos"; en el catálogo los dos quedan en una sola sección.
5. "Agregar marca" abre el sheet al primer toque.

Si algo choca con el alcance (una prueba, un tipo, el linter), detente y pregunta en vez de cambiar código fuera del alcance. No dejes scripts de ayuda: bórralos. No reviertas cambios que veas en archivos fuera de tu alcance (otros agentes trabajan en KitchenKit y en otras pantallas).

### FIN DEL PROMPT PARA GEMINI
