# C3 — Consejos en las hojas Compré, Contar y Ajustes

Bloque C3, rama main. Va después de C1 (auditado). Corre en paralelo con C2, C4 y C5 (archivos disjuntos). Lo ejecuta un subagente Sonnet. Textos aprobados por el usuario el 2026-12-08 (docs/tips/propuesta-2.2.0.md).

### PROMPT PARA GEMINI — copiar desde aquí

Objetivo: colocar en la hoja de movimientos de inventario los consejos de Compré, Contar y Ajustes, y acortar un texto.

Archivos permitidos (rutas completas):
- /Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/ios/aye-kitchen/aye-kitchen/Features/Catalog/StockMovementSheet.swift
- /Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/ios/aye-kitchen/aye-kitchen/Features/Catalog/StockMovementModel.swift (solo si hace falta llamar a las funciones de registro de eventos al guardar con éxito)
Nada más. No edites KitchenTips.swift (ya tiene los tipos) ni los archivos de otros bloques.

Puntos de integración ya verificados:
- Core/Tips/KitchenTips.swift (C1) define PurchaseModeTip, PurchaseStoreTip (con el parámetro estático purchaseHasStores), CountGuidedTip, CountPackagesTip, CountDifferenceTip y AdjustTip, y funciones de registro de eventos (por ejemplo KitchenTips.markPurchaseSaved(), markCountSaved(), markAdjustSaved()); lee los nombres exactos en ese archivo. Los consejos se colocan en línea con TipView(Tip()) seguido de .tipBackground(.surfaceCard) (ejemplos en CatalogView e IngredientBrandsSection).
- StockMovementSheet.swift dibuja según model.mode: purchaseFields (control Por paquetes y A granel, selector de marca, tienda o puesto con StorePickerField, total pagado, nota), countFields (ayuda, tarjeta de pedidos en proceso, filas del conteo guiado con paquetes y suelto, total, diferencia y sección "¿De dónde sale la diferencia?") y adjustFields (motivo, dirección, fuente, cantidad, comentario). La acción Guardar llama a model.save() y, si sale bien, cierra la hoja.

Requisitos:
1. Compré: PurchaseModeTip en línea justo debajo de la línea de ayuda de la hoja y arriba del control Por paquetes y A granel; PurchaseStoreTip en línea justo encima del selector de tienda o puesto, y la hoja prende purchaseHasStores cuando el store tiene al menos una tienda activa. Máximo un consejo visible a la vez: primero PurchaseModeTip y, cuando ya no está visible, PurchaseStoreTip.
2. Contar: CountGuidedTip en línea debajo de la línea de ayuda y encima de la tarjeta de pedidos en proceso y de las filas; CountPackagesTip en línea justo encima de la primera fila de marca (solo cuando hay una fila de marca); CountDifferenceTip en línea dentro de la sección "¿De dónde sale la diferencia?", debajo de su resumen. Prioridad: CountGuidedTip, luego CountPackagesTip, luego CountDifferenceTip (uno visible a la vez).
3. Ajustes: AdjustTip en línea debajo de la línea de ayuda de la hoja.
4. Al guardar con éxito (donde hoy se llama a Haptics.success() y dismiss()), registra el evento del modo (compra, conteo o ajuste) con las funciones de KitchenTips, para que el consejo deje de salir después del primer uso.
5. Texto acortado aprobado: la nota larga sobre filas aproximadas del conteo ("Si lo esperado dice aprox., al guardar lo que escribas ...") pasa a "Lo que escribas se guarda como la cuenta real de esa marca." y mantiene su regla de mostrarse solo cuando alguna fila es aproximada.
6. Estilo: mismos estilos de los consejos existentes; sin colores nuevos; Dynamic Type grande sin recortes.

Ya existe y no debe cambiar: Entities.swift, KitchenData.swift, CodingKeys, docs/backup-format.md, schema_version, respaldos, todo KitchenKit, KitchenTips.swift, la lógica de guardado y cálculo de la hoja y el resto de la app.

Criterios de aceptación: la primera vez que se abre cada hoja sale su consejo y no se amontonan; después de guardar un movimiento con éxito el consejo de esa hoja ya no sale; el texto de aproximados es el nuevo. swift test en ios/KitchenKit sigue pasando. No corras xcodebuild ni el simulador: Claude compila al auditar.

Cierre obligatorio: si algo choca con el alcance (prueba, linter, tipo), detente y pregunta en vez de cambiar código fuera de la lista. No dejes scripts auxiliares (bórralos). No reviertas cambios que veas en archivos fuera de tu alcance, otro agente puede estar trabajando.

### FIN DEL PROMPT PARA GEMINI
