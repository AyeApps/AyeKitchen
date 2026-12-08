# C2 — Consejos en Inventario y en el detalle del ingrediente

Bloque C2, rama main. Va después de C1 (auditado). Corre en paralelo con C3, C4 y C5 (archivos disjuntos). Lo ejecuta un subagente Sonnet. Textos aprobados por el usuario el 2026-12-08 (docs/tips/propuesta-2.2.0.md).

### PROMPT PARA GEMINI — copiar desde aquí

Objetivo: colocar en pantalla los consejos de Inventario y de la gráfica, y aplicar tres cambios de texto aprobados.

Archivos permitidos (rutas completas):
- /Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/ios/aye-kitchen/aye-kitchen/Features/Catalog/InventoryView.swift
- /Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/ios/aye-kitchen/aye-kitchen/Features/Catalog/IngredientInventorySection.swift
- /Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/ios/aye-kitchen/aye-kitchen/Features/Catalog/IngredientUsageHistoryView.swift
Nada más. Otros agentes trabajan en paralelo en StockMovementSheet, Orders, SupplierFormView, Shopping, Recipes, Customers y Finance: no los toques. No edites KitchenTips.swift (ya tiene los tipos).

Puntos de integración ya verificados:
- Core/Tips/KitchenTips.swift (C1) define, entre otros, InventoryIntroTip, InventoryStartTip, InventoryActionsTip, InventorySourcesTip, InventoryMinimumTip y UsageChartTip. Los consejos existentes se colocan en línea con TipView(Tip()) seguido de .tipBackground(.surfaceCard) (por ejemplo en CatalogView e IngredientBrandsSection) o con .popoverTip(Tip(), arrowEdge:) sobre un botón (por ejemplo CatalogStoresTip). Lee ejemplos reales en Features/Catalog/CatalogView.swift e IngredientBrandsSection.swift.
- InventoryView.swift es la lista general de inventario (List con secciones "Bajo el mínimo", "Con inventario" y "Sin inventario", y un estado vacío cuando no hay ingredientes). IngredientInventorySection.swift es el Section de inventario del detalle del ingrediente, con trackedHeader (botón "Corregir"), untrackedHeader ("Contar lo que tengo"), el bloque "Por fuente", settingsRows (botón "Ajustar mínimo y merma"), actionButtonsRow (Compré, Contar, Ajustes) y los enlaces de historial. IngredientUsageHistoryView.swift es la pantalla "Uso y niveles" con la gráfica arriba.

Requisitos:
1. InventoryView: InventoryIntroTip en línea como primera fila de la lista (en su propia sección sin encabezado, con el fondo de tarjeta de los demás), solo cuando la lista de ingredientes no está vacía.
2. IngredientInventorySection: InventoryStartTip en línea justo encima del botón "Contar lo que tengo" en untrackedHeader; InventoryActionsTip como popoverTip sobre la fila de botones Compré, Contar y Ajustes (actionButtonsRow) con la flecha hacia arriba; InventorySourcesTip en línea dentro del bloque de fuentes, justo debajo de su título; InventoryMinimumTip como popoverTip sobre el botón "Ajustar mínimo y merma". Máximo un consejo visible a la vez por pantalla: si dos pudieran coincidir, prioridad InventoryStartTip, luego InventorySourcesTip, luego InventoryActionsTip, luego InventoryMinimumTip (muestra el siguiente solo cuando el anterior ya no está visible; usa un parámetro o la lógica de TipGroup de TipKit con ordenamiento si está disponible en el despliegue mínimo, o una prioridad calculada en la vista).
3. IngredientUsageHistoryView: UsageChartTip en línea encima de la gráfica, solo cuando la gráfica tiene datos (no en el estado de "Todavía no hay datos").
4. Textos aprobados: el título del bloque "Por fuente" pasa a "Por marca y a granel" (y su etiqueta de accesibilidad y cualquier mención en estos tres archivos); el botón "Corregir" de trackedHeader pasa a "Corregir cantidad" (con su pista de accesibilidad igual).
5. Estilo: los mismos estilos de los consejos existentes; sin colores nuevos.

Ya existe y no debe cambiar: Entities.swift, KitchenData.swift, CodingKeys, docs/backup-format.md, schema_version, respaldos, todo KitchenKit, KitchenTips.swift y el resto de la app.

Criterios de aceptación: abrir Inventario con ingredientes muestra el consejo 1; un ingrediente sin inventario muestra el consejo 2 sobre el botón; uno con inventario muestra primero los de "Por marca y a granel" y de los botones sin amontonarse; "Uso y niveles" con datos muestra el consejo de la gráfica; los títulos cambian como se pidió. swift test en ios/KitchenKit sigue pasando. No corras xcodebuild ni el simulador: Claude compila al auditar.

Cierre obligatorio: si algo choca con el alcance (prueba, linter, tipo), detente y pregunta en vez de cambiar código fuera de la lista. No dejes scripts auxiliares (bórralos). No reviertas cambios que veas en archivos fuera de tu alcance, otro agente puede estar trabajando.

### FIN DEL PROMPT PARA GEMINI
