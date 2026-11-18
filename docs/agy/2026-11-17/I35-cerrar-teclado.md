Bloque I35. Rama `main`. Corre en paralelo con K8 (solo KitchenKit) e I34 (que aplica lo mismo en `IngredientFormView` y `RecipeLineSheet`). Pedido del usuario (2026-11-17): "estaría bien gestos para cerrar el teclado, no he podido cerrarlo luego de terminar de escribir". Claude ya dejó `Design/KeyboardDismiss.swift` con el modificador `.keyboardDismissable()` (deslizar la lista hacia abajo baja el teclado + botón "Listo" sobre el teclado) y la función `dismissKeyboard()`; ya compila y funciona.

### PROMPT PARA GEMINI — copiar desde aquí

**Bloque I35 de AyeKitchen: poder cerrar el teclado en todas las pantallas con campos de texto.** Trabaja en la rama `main`. Sigue `GEMINI.md` (regla de iOS: no compilar), `DESIGN.md` y la regla 8 de `docs/agy/_pantallas-locales.md`. Antes de escribir, lee completo `ios/aye-kitchen/aye-kitchen/Design/KeyboardDismiss.swift`: su comentario dice dónde va el modificador y por qué una sola vez por pantalla.

**Alcance cerrado (rutas bajo `ios/aye-kitchen/aye-kitchen/Features/`):**
- `Catalog/BrandFormView.swift`, `Catalog/BrandDetailView.swift`, `Catalog/SuppliersView.swift`, `Catalog/CatalogFilterSheet.swift`
- `Recipes/RecipeEditorView.swift`, `Recipes/SalePriceSheet.swift`, `Recipes/AddExtraCostSheet.swift`, `Recipes/CostVersionNameSheet.swift`
- `Finance/ExpenseFormView.swift`
- `Orders/OrderFormView.swift`, `Orders/RecordPaymentSheet.swift`
- `Customers/CustomerFormView.swift`
- `Settings/BusinessSettingsView.swift`, `Settings/CustomUnitFormView.swift`
- `Onboarding/BusinessSetupView.swift`
- `Login/LoginView.swift`, `Login/SignUpView.swift`
- Nada más. **No toques** `Catalog/IngredientFormView.swift`, `Catalog/IngredientBrandsSection.swift`, `Catalog/IngredientDetailView.swift`, `Recipes/RecipeLineSheet.swift` ni `Recipes/RecipeLineModel.swift` (son de I34), ni `Design/`, `Core/`, `App/`, `ios/KitchenKit/` o `project.pbxproj`. Tampoco los componentes que se usan dentro de otras pantallas (`PackageSizeField.swift`, `StorePickerField.swift`): los cubre la pantalla que los contiene.

**Lo que ya existe y no cambia:** todo el comportamiento de cada pantalla; los `@FocusState` y `.onSubmit` que ya existan siguen igual.

**Requisitos.**
1. En cada archivo del alcance que tenga campos de texto, aplica `.keyboardDismissable()` **una sola vez por pantalla o sheet**, sobre la vista de contenido raíz que está dentro de su propio `NavigationStack` (la misma vista que lleva `.navigationTitle` o `.toolbar`). Si la pantalla es una `List`, `Form` o `ScrollView`, va sobre esa vista.
2. Si una pantalla del alcance no tiene `NavigationStack` propio porque se abre empujada dentro de otra (navegación con `NavigationLink`), aplícalo sobre su contenido raíz solo si la pantalla padre no lo aplica ya. Si no puedes saberlo, detente y pregunta.
3. Si un archivo del alcance resulta no tener campos de texto, no lo toques y dilo en tu resumen.
4. Si en alguna pantalla ya hay un botón propio para cerrar el teclado o un `ToolbarItemGroup(placement: .keyboard)`, no lo dupliques: quita el propio y deja solo el modificador, salvo que haga algo más que cerrar el teclado (en ese caso déjalo, no apliques el modificador y dilo).
5. Pantallas que hoy no se desplazan (sin `List`, `Form` ni `ScrollView`): igual aplica el modificador; el botón "Listo" es suficiente.

**Criterios de aceptación.**
1. Revisas tu código a mano; no compiles (Claude compila Debug y Release al auditar). `git status` solo muestra archivos del alcance.
2. En tu resumen, una lista: archivo → vista sobre la que pusiste el modificador (o "sin campos de texto" / "ya lo pone la pantalla padre").
3. Ningún archivo queda con el modificador dos veces, y ninguna vista hija (fila, sección, componente) lo lleva.

Si algo choca con el alcance (una prueba, un tipo, el linter), detente y pregunta en vez de cambiar código fuera del alcance. No dejes scripts de ayuda: bórralos. No reviertas cambios que veas en archivos fuera de tu alcance (otros agentes trabajan en KitchenKit y en Catálogo).

### FIN DEL PROMPT PARA GEMINI
