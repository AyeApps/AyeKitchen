# C4 — Consejos en Pedidos: estado, descuento y abonos

Bloque C4, rama main. Va después de C1 (auditado). Corre en paralelo con C2, C3 y C5 (archivos disjuntos). Lo ejecuta un subagente Sonnet. Textos aprobados por el usuario el 2026-12-08 (docs/tips/propuesta-2.2.0.md).

### PROMPT PARA GEMINI — copiar desde aquí

Objetivo: colocar en el detalle del pedido, en la hoja de descuento de inventario y en la hoja de abonos los consejos aprobados.

Archivos permitidos (rutas completas):
- /Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/ios/aye-kitchen/aye-kitchen/Features/Orders/OrderDetailView.swift
- /Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/ios/aye-kitchen/aye-kitchen/Features/Orders/StockDeductionSheet.swift
- /Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/ios/aye-kitchen/aye-kitchen/Features/Orders/RecordPaymentSheet.swift
Nada más. No edites KitchenTips.swift (ya tiene los tipos) ni los archivos de otros bloques.

Puntos de integración ya verificados:
- Core/Tips/KitchenTips.swift (C1) define OrderStatusTip, StockDeductionTip y PaymentsTip, y las funciones de registro de eventos (por ejemplo KitchenTips.markDeductionConfirmed() y KitchenTips.markPaymentSaved()); lee los nombres exactos en ese archivo. Los consejos se colocan en línea con TipView(Tip()) seguido de .tipBackground(.surfaceCard) o con .popoverTip(Tip(), arrowEdge:) (ejemplos en CatalogView, IngredientBrandsSection y OrderFormView).
- OrderDetailView.swift tiene headerSection con la tarjeta de estado OrderStatusCard (I63) debajo de la fecha y el teléfono. StockDeductionSheet.swift es la hoja "Descontar del inventario" (I59) con su línea de ayuda y el plan por ingrediente y receta, con onConfirm. RecordPaymentSheet.swift es la hoja de abonos (muestra "Saldo pendiente", método y "Guardar pago").

Requisitos:
1. OrderDetailView: OrderStatusTip en línea justo encima de la tarjeta de estado (o como popoverTip sobre ella con la flecha hacia abajo si queda mejor), la primera vez.
2. StockDeductionSheet: StockDeductionTip en línea justo debajo de la línea de ayuda; al confirmar el descuento (onConfirm) registra el evento con KitchenTips.markDeductionConfirmed() para que deje de salir.
3. RecordPaymentSheet: PaymentsTip en línea arriba del saldo pendiente; al guardar el pago con éxito registra el evento con KitchenTips.markPaymentSaved().
4. Máximo un consejo visible por pantalla; estos tres están en pantallas distintas, así que no compiten. Estilo igual a los consejos existentes, sin colores nuevos, Dynamic Type grande sin recortes.

Ya existe y no debe cambiar: Entities.swift, KitchenData.swift, CodingKeys, docs/backup-format.md, schema_version, respaldos, todo KitchenKit, KitchenTips.swift, el flujo de cambio de estado y descuento, y el resto de la app.

Criterios de aceptación: abrir un pedido muestra OrderStatusTip la primera vez; la hoja de descuento y la de abonos muestran su consejo hasta que se completa la acción una vez. swift test en ios/KitchenKit sigue pasando. No corras xcodebuild ni el simulador: Claude compila al auditar.

Cierre obligatorio: si algo choca con el alcance (prueba, linter, tipo), detente y pregunta en vez de cambiar código fuera de la lista. No dejes scripts auxiliares (bórralos). No reviertas cambios que veas en archivos fuera de tu alcance, otro agente puede estar trabajando.

### FIN DEL PROMPT PARA GEMINI
