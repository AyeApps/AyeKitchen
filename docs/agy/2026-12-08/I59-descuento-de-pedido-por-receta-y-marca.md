# I59 — Descontar un pedido: de qué marca sale cada ingrediente, por receta

Bloque I59, rama main. Va después de K13 (ya auditado y commiteado). Corre en paralelo con K14 (alcances disjuntos: esto es solo interfaz de Pedidos). Lo ejecuta un subagente Sonnet. Pedido del usuario (2026-12-08): en la vida real no se usa la misma marca para todo (no se le pone la misma leche a un pastel que a un frappé); al descontar los ingredientes de un pedido se debe ver de qué marca sale cada ingrediente en cada receta, y poder cambiarla.

### PROMPT PARA GEMINI — copiar desde aquí

Objetivo: reemplazar la confirmación simple de "Descontar ingredientes" del detalle de un pedido por una hoja que muestra el plan de descuento (por ingrediente, por receta y por marca), deja cambiar la marca de cada línea y al confirmar descuenta con esas elecciones.

Archivos permitidos (rutas completas):
- /Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/ios/aye-kitchen/aye-kitchen/Features/Orders/OrderDetailView.swift
- /Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/ios/aye-kitchen/aye-kitchen/Features/Orders/OrderDetailModel.swift
- Archivo nuevo: /Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/ios/aye-kitchen/aye-kitchen/Features/Orders/StockDeductionSheet.swift
Nada más. No toques KitchenKit en este bloque ni la carpeta Catalog (otro agente trabaja en KitchenKit).

Puntos de integración ya verificados:
- En KitchenKit (K13) existen: orderStockPlan(orderId:), que devuelve líneas StockPlanLine con ingredientId, ingredientName, baseUnit, recipeId, recipeName, presentationId (la marca que esa receta usa para ese ingrediente: la fijada en la receta o la vigente; nulo = a granel o sin marca) y quantity (texto en unidad base); consumeOrderStock(orderId:allocations:ctx:), donde allocations es una lista opcional de StockAllocation (ingredientId, recipeId, presentationId opcional) que reemplaza la fuente de esa línea sin cambiar la cantidad; y orderStockPreview(orderId:). Lee las firmas reales en ios/KitchenKit/Sources/KitchenDomain/Rules/InventoryQueries.swift y InventoryRules.swift.
- OrderDetailModel tiene updateStatus(_:consume:giveBack:) (cambia el estado y opcionalmente descuenta o regresa en un solo mutate), consumeStockNow(), giveBackStockNow(), stockPreview, hasConsumedStock, pendingStockPrompt (con casos consume y giveBack) y el store.
- OrderDetailView tiene stockDialogs con dos confirmationDialog: "¿Descontar ingredientes del inventario?" con los botones "Descontar y pasar a En proceso", "Solo cambiar el estado" y "Cancelar" (al cambiar el estado desde otra pantalla), y "¿Regresar los ingredientes al inventario?". Además un menú con el botón "Descontar ingredientes" que llama a consumeStockNow cuando el pedido aún no descontó y tiene ingredientes con inventario.
- Las marcas de un ingrediente: store.data.presentations activas del ingrediente (presentations(forIngredient:) o la consulta equivalente que ya usa StockMovementModel con CatalogPresentation y presentationOptionLabel).

Requisitos:
1. StockDeductionSheet.swift: una hoja con título "Descontar del inventario" y una línea de ayuda "Elige de qué marca sale cada ingrediente. Puedes cambiarla si ese día usaste otra." Muestra el plan agrupado por ingrediente (nombre del ingrediente como encabezado). Bajo cada ingrediente, una fila por receta del plan con el nombre de la receta, la cantidad (formateada con la unidad base, como el resto de la app) y un selector de marca (menú) cuyo valor inicial es la marca del plan. El menú lista las marcas activas del ingrediente con su etiqueta de siempre y al final "A granel o sin marca". Si una fila cambió respecto del plan, se ve marcada de forma discreta (por ejemplo con el texto "Cambiada"). Si el plan está vacío, la hoja no se muestra y se descuenta como antes.
2. La hoja tiene el botón principal de confirmar y "Cancelar". El texto del botón depende del origen: cuando viene del cambio de estado dice "Descontar y pasar a En proceso", y cuando viene del menú "Descontar ingredientes" dice "Descontar". Desde el cambio de estado, además de confirmar y cancelar, se conserva la opción "Solo cambiar el estado" (puede ser un botón secundario de la hoja o seguir en el diálogo previo; elige lo que deje el flujo más claro sin quitar ninguna de las tres opciones que hoy existen).
3. Al confirmar, solo se pasan como allocations las filas que el usuario cambió (las demás usan el plan por defecto). El modelo tiene funciones que reciben las allocations: updateStatus(_:consume:giveBack:allocations:) y consumeStockNow(allocations:), con valor por defecto nulo para no romper llamadas existentes. Los errores del dominio se muestran como hoy.
4. El flujo de "Regresar ingredientes" no cambia. El texto "Ingredientes descontados del inventario" y la sección de inventario del pedido no cambian.
5. Accesibilidad y estilo: estilos kitchen existentes, textos en español de México, VoiceOver con etiquetas claras ("Leche, para Pastel, 250 mililitros, de Lala entera"), Dynamic Type grande sin recortes (en tamaños de accesibilidad el selector pasa debajo de la cantidad), reduceMotion respetado. Texto sobre fondos accentSoft con accentTextDeep, nunca accentInk.
6. Vistas previas para el modo DEBUG de la hoja con un pedido de ejemplo con dos recetas y marcas distintas de un mismo ingrediente, sin romper las demás vistas previas.

Ya existe y no debe cambiar: Entities.swift, KitchenData.swift, CodingKeys, schema_version, respaldos congelados, todo KitchenKit, la carpeta Catalog y el resto de la app. Los movimientos ya guardados no se reescriben.

Criterios de aceptación: en un pedido con Pastel y Frappé, ambos con leche pero con marcas distintas, la hoja muestra dos filas de leche, cada una con su marca; cambiar una a "A granel o sin marca" y confirmar descuenta con esa fuente; el inventario total baja lo mismo que antes. Los tres caminos de antes (cambio de estado con descuento, solo cambio de estado, y el menú) siguen funcionando. swift test en ios/KitchenKit sigue pasando. No corras xcodebuild ni el simulador: Claude compila al auditar.

Cierre obligatorio: si algo choca con el alcance (prueba, linter, tipo), detente y pregunta en vez de cambiar código fuera de la lista. No dejes scripts auxiliares (bórralos). No reviertas cambios que veas en archivos fuera de tu alcance, otro agente puede estar trabajando.

### FIN DEL PROMPT PARA GEMINI
