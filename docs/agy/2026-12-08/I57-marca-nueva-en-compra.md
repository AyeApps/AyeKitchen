# I57 — Compré: elegir o crear una marca (también a granel)

Bloque I57, rama main. Corre en paralelo con K12 (alcances disjuntos; es solo interfaz). Lo ejecuta un subagente Sonnet. Pedido del usuario (2026-12-08): en la compra a granel, la marca debe poder escogerse o agregarse, no solo elegir una que ya existe.

### PROMPT PARA GEMINI — copiar desde aquí

Objetivo: en la hoja de compra, tanto en el modo A granel (marca opcional) como en el modo Por paquetes, el selector de marca incluye la opción "Nueva marca…" que abre el formulario de marca que ya existe, y al guardarla la deja seleccionada.

Archivos permitidos (rutas completas):
- /Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/ios/aye-kitchen/aye-kitchen/Features/Catalog/StockMovementSheet.swift
- /Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/ios/aye-kitchen/aye-kitchen/Features/Catalog/StockMovementModel.swift
Nada más. K12 modifica en paralelo KitchenKit: no lo toques. I58 llegará después sobre estos mismos archivos.

Puntos de integración ya verificados:
- BrandFormView (Features/Catalog/BrandFormView.swift) se crea con el modo create(ingredientId:), el store y un cierre opcional onSave que recibe la Presentation guardada. Es la misma hoja que usa IngredientBrandsSection para "Nueva marca". Pide nombre, tienda, tamaño del paquete y precio opcional. No la modifiques.
- StockMovementModel ya tiene purchaseByPackages (por paquetes o a granel), selectedPresentationId (marca del modo por paquetes), bulkPresentationId (marca opcional del modo a granel), presentations (marcas activas del ingrediente), applyBrandSupplier (preselecciona la tienda de la marca mientras la persona no haya elegido otra) y supplier. En la hoja, el selector de marca de cada modo es un Picker de estilo menú con las marcas y la opción "Sin marca" donde aplica.
- Si el ingrediente no tiene marcas, hoy el modo Por paquetes no se ofrece y la hoja abre en A granel.

Requisitos:
1. En el selector de marca de A granel agrega, al final, la opción "Nueva marca…". Al elegirla se abre BrandFormView en modo create con el ingrediente actual dentro de una hoja (sheet) propia de la hoja de compra. Al guardar, la marca nueva queda seleccionada en bulkPresentationId y se llama a applyBrandSupplier. Si la persona cancela, la selección anterior se conserva.
2. En el selector de marca de Por paquetes agrega la misma opción "Nueva marca…" con el mismo comportamiento, dejando la marca nueva en selectedPresentationId.
3. Aunque el ingrediente no tenga marcas, el modo A granel muestra el selector de marca opcional con "Sin marca" y "Nueva marca…" (así se puede crear la primera marca desde la compra). Cuando se crea la primera marca, el modo Por paquetes pasa a estar disponible sin cerrar la hoja; la hoja se queda en el modo en que estaba.
4. Como un Picker de SwiftUI no puede lanzar una acción, resuélvelo con un Menu con botones (o la técnica equivalente) manteniendo el mismo aspecto visual que el selector actual (borde, fondo, alto mínimo de 56, chevron) y las etiquetas de accesibilidad "Marca: <nombre>" o "Marca: sin marca".
5. El modelo expone lo mínimo para esto (por ejemplo una función que selecciona la marca recién creada según el modo actual). Las marcas del modelo se recalculan solas desde el store, así que la nueva aparece sin recargar.
6. Estilo: kitchen existente, textos en español de México, Dynamic Type grande sin recortes, texto sobre fondos accentSoft con accentTextDeep (nunca accentInk).

Ya existe y no debe cambiar: BrandFormView, Entities.swift, KitchenData.swift, CodingKeys, schema_version, respaldos congelados, todo KitchenKit, el resto de la app y el flujo de guardado de la compra.

Criterios de aceptación: en una compra a granel, tocar el selector de marca y elegir "Nueva marca…" abre el formulario; al guardar la marca queda elegida y la compra se guarda con esa marca; lo mismo en Por paquetes; cancelar no cambia nada. swift test en ios/KitchenKit sigue pasando. No corras xcodebuild ni el simulador: Claude compila al auditar.

Cierre obligatorio: si algo choca con el alcance (prueba, linter, tipo), detente y pregunta en vez de cambiar código fuera de la lista. No dejes scripts auxiliares (bórralos). No reviertas cambios que veas en archivos fuera de tu alcance, otro agente puede estar trabajando.

### FIN DEL PROMPT PARA GEMINI
