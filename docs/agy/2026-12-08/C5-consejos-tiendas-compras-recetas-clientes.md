# C5 — Consejos en Tiendas, Compras, Recetas, Clientes y Finanzas

Bloque C5, rama main. Va después de C1 (auditado). Corre en paralelo con C2, C3 y C4 (archivos disjuntos). Lo ejecuta un subagente Sonnet. Textos aprobados por el usuario el 2026-12-08 (docs/tips/propuesta-2.2.0.md).

### PROMPT PARA GEMINI — copiar desde aquí

Objetivo: colocar los consejos aprobados en el formulario de tiendas y puestos, la lista de compras, el detalle de receta, la lista de clientes y el panel de costos de recetas.

Archivos permitidos (rutas completas):
- /Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/ios/aye-kitchen/aye-kitchen/Features/Catalog/SupplierFormView.swift
- /Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/ios/aye-kitchen/aye-kitchen/Features/Shopping/ShoppingListView.swift
- /Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/ios/aye-kitchen/aye-kitchen/Features/Recipes/RecipeDetailView.swift
- /Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/ios/aye-kitchen/aye-kitchen/Features/Customers/CustomersView.swift
- /Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/ios/aye-kitchen/aye-kitchen/Features/Finance/RecipeCostDashboardView.swift
Nada más. No edites KitchenTips.swift (ya tiene los tipos) ni los archivos de otros bloques.

Puntos de integración ya verificados:
- Core/Tips/KitchenTips.swift (C1) define SupplierLocationTip, ShoppingListTip, ShoppingPriceTip (con el parámetro estático shoppingHasItems), RecipeSalePriceTip (con el parámetro estático recipeHasNoSalePrice), CustomersTip y RecipeCostDashboardTip, y la función de registro del evento al guardar una tienda (por ejemplo KitchenTips.markSupplierSaved()); lee los nombres exactos en ese archivo. Los consejos se colocan en línea con TipView(Tip()) seguido de .tipBackground(.surfaceCard) o con .popoverTip (ejemplos en CatalogView, IngredientBrandsSection, FinanceView y OrderFormView).
- SupplierFormView.swift es la hoja de alta y edición de tienda o puesto (tipo, zona, notas y ubicación con GPS). ShoppingListView.swift es la lista de compras (resumen de gasto estimado, productos por tienda y palomeo). RecipeDetailView.swift muestra la receta y abre SalePriceSheet con "Tu precio"; la receta tiene un precio de venta opcional (salePriceCents). CustomersView.swift es la lista de clientes con estado vacío. RecipeCostDashboardView.swift es el panel de costos de recetas de Finanzas.

Requisitos:
1. SupplierFormView: SupplierLocationTip en línea justo encima de la sección Ubicación; al guardar con éxito, registra el evento de tienda guardada.
2. ShoppingListView: ShoppingListTip en línea arriba del resumen de gasto estimado; ShoppingPriceTip en línea justo debajo, y la pantalla prende shoppingHasItems cuando la lista tiene productos. Máximo uno visible a la vez: primero ShoppingListTip y después ShoppingPriceTip.
3. RecipeDetailView: RecipeSalePriceTip en línea junto a la fila o tarjeta de "Tu precio"; la pantalla prende recipeHasNoSalePrice cuando la receta no tiene precio de venta (y lo apaga cuando lo tiene). No debe competir con los consejos existentes de la pantalla (RecipeVersionsTip y RecipeChangeBrandTip): máximo uno visible; prioridad RecipeSalePriceTip, luego los existentes.
4. CustomersView: CustomersTip en línea arriba de la lista (o dentro del estado vacío si la lista está vacía).
5. RecipeCostDashboardView: RecipeCostDashboardTip en línea arriba del contenido.
6. Estilo igual a los consejos existentes, sin colores nuevos, Dynamic Type grande sin recortes.

Ya existe y no debe cambiar: Entities.swift, KitchenData.swift, CodingKeys, docs/backup-format.md, schema_version, respaldos, todo KitchenKit, KitchenTips.swift y el resto de la app.

Criterios de aceptación: cada pantalla muestra su consejo la primera vez y sin amontonarse; el de "Tu precio" solo sale mientras la receta no tiene precio; el del formulario de tienda deja de salir después de guardar una. swift test en ios/KitchenKit sigue pasando. No corras xcodebuild ni el simulador: Claude compila al auditar.

Cierre obligatorio: si algo choca con el alcance (prueba, linter, tipo), detente y pregunta en vez de cambiar código fuera de la lista. No dejes scripts auxiliares (bórralos). No reviertas cambios que veas en archivos fuera de tu alcance, otro agente puede estar trabajando.

### FIN DEL PROMPT PARA GEMINI
