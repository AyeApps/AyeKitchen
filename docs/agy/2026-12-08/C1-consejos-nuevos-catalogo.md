# C1 — Consejos nuevos (TipKit): definiciones

Bloque C1, rama main. Va primero: C2, C3, C4 y C5 (colocar cada consejo en su pantalla) esperan a que C1 esté auditado. Lo ejecuta un subagente Sonnet. El usuario aprobó los textos de los consejos el 2026-12-08 (documento docs/tips/propuesta-2.2.0.md, sección 3).

### PROMPT PARA GEMINI — copiar desde aquí

Objetivo: agregar al catálogo de consejos de la app los 21 consejos nuevos aprobados, definidos como tipos de TipKit, con su texto, su icono y sus reglas, sin colocarlos todavía en ninguna pantalla.

Archivos permitidos (rutas completas):
- /Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/ios/aye-kitchen/aye-kitchen/Core/Tips/KitchenTips.swift
Nada más.

Fuente de los textos: /Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/docs/tips/propuesta-2.2.0.md, sección 3, consejos numerados del 1 al 21. Copia el título y el mensaje EXACTAMENTE como están (con sus acentos, signos y puntos) y usa el icono (SF Symbol) que indica cada uno. No cambies ningún consejo existente de KitchenTips.swift ni sus textos.

Puntos de integración ya verificados:
- KitchenTips.swift tiene el enum KitchenTips (configure y requestResetOnNextLaunch) y, debajo, los consejos existentes como structs que cumplen Tip con title, message e image, y algunos con un parámetro estático y una regla (por ejemplo IngredientCurrentBrandTip con ingredientHasBrands y #Rule). Está organizado por secciones con comentarios MARK (Catálogo, Recetas, Pedidos, Finanzas, Ajustes).
- La configuración global ya usa displayFrequency inmediato.

Nombres EXACTOS de los tipos nuevos (los usan los bloques C2 a C5, no los cambies), en este orden y con su número del documento:
1 InventoryIntroTip; 2 InventoryStartTip; 3 InventoryActionsTip; 4 InventorySourcesTip; 5 InventoryMinimumTip; 6 PurchaseModeTip; 7 PurchaseStoreTip; 8 CountGuidedTip; 9 CountPackagesTip; 10 CountDifferenceTip; 11 AdjustTip; 12 UsageChartTip; 13 OrderStatusTip; 14 StockDeductionTip; 15 PaymentsTip; 16 SupplierLocationTip; 17 ShoppingListTip; 18 ShoppingPriceTip; 19 RecipeSalePriceTip; 20 CustomersTip; 21 RecipeCostDashboardTip.

Requisitos:
1. Cada consejo es un struct que cumple Tip, con title, message e image como los existentes, en una sección nueva con comentario MARK por tema (Inventario, Compra, Conteo y ajustes, Pedidos, Tiendas, Compras, Recetas, Clientes), con un comentario de una línea que diga dónde sale.
2. Consejos condicionales, con un parámetro estático Bool y una regla (#Rule) al estilo de IngredientCurrentBrandTip, para que la pantalla los prenda cuando aplican: PurchaseStoreTip con el parámetro purchaseHasStores (solo sale si hay tiendas guardadas), RecipeSalePriceTip con el parámetro recipeHasNoSalePrice (solo sale mientras la receta no tiene precio de venta), ShoppingPriceTip con el parámetro shoppingHasItems (solo sale cuando la lista tiene productos). Todos los demás salen sin condición.
3. Para los consejos de hojas (6, 7, 8, 9, 10, 11, 14, 15, 16) y de pantallas de uso repetido, define un evento de TipKit (Tips.Event) con id descriptivo (por ejemplo "purchaseSaved", "countSaved", "adjustSaved", "deductionConfirmed", "paymentSaved", "supplierSaved") y una regla adicional que oculte el consejo después de que la persona haya completado esa acción 1 vez o más (por ejemplo, donations count mayor o igual a 1 invierte la regla: el consejo solo se muestra mientras el evento tiene cero donaciones). Expón una función estática de ayuda por evento para registrarlo (por ejemplo KitchenTips.markPurchaseSaved()) que llama a donate() del evento. Así, una vez que la persona usó la hoja con éxito, el consejo deja de salir aunque no lo haya cerrado.
4. Los consejos de inventario 1, 2, 3, 4, 5 y 12, el 13, 16, 17, 19, 20 y 21 no necesitan evento (solo se cierran).
5. Mantén los consejos existentes, el orden de las secciones existentes y el estilo. El archivo debe compilar con Swift 6 sin advertencias nuevas (los parámetros estáticos de TipKit se declaran como los existentes).

Ya existe y no debe cambiar: todo lo demás del proyecto. Solo se toca KitchenTips.swift.

Criterios de aceptación: KitchenTips.swift define los 21 tipos con los nombres exactos, los textos y los iconos del documento, los tres parámetros condicionales, los eventos y sus funciones de registro; los consejos existentes no cambian. No corras xcodebuild ni el simulador: Claude compila al auditar.

Cierre obligatorio: si algo choca con el alcance (prueba, linter, tipo), detente y pregunta en vez de cambiar código fuera de la lista. No dejes scripts auxiliares (bórralos). No reviertas cambios que veas en archivos fuera de tu alcance, otro agente puede estar trabajando.

### FIN DEL PROMPT PARA GEMINI
