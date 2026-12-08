# Ficha de App Store — AyeKitchen 2.1.1 (primera versión)

Idioma principal: Español (México). Los límites de caracteres son los de App Store Connect.

## Nombre (máx. 30)
AyeKitchen: Costos y Pedidos

## Subtítulo (máx. 30)
Cuánto te cuesta y qué cobrar

## Texto promocional (máx. 170, se puede cambiar sin nueva revisión)
Saca el costo real de tus recetas con los precios de tus tiendas y lleva tus pedidos, cobros e inventario en un solo lugar. Funciona sin internet.

## Palabras clave (máx. 100, separadas por coma, sin espacios)
repostería,pasteles,recetas,costeo,precio,pedidos,ingredientes,inventario,ganancia,negocio,postres

## Descripción (máx. 4000)
¿Cuánto te cuesta de verdad ese pastel? ¿Y cuánto deberías cobrar para que te quede ganancia? AyeKitchen hace las cuentas por ti, con los precios reales de donde compras.

Hecha para reposteras y negocios de comida que trabajan por pedido desde casa.

COSTEA TUS RECETAS
• Guarda tus ingredientes con la marca, la tienda, el tamaño del paquete y el precio que pagaste.
• Escribe tus recetas en tazas y cucharadas: la app las convierte sola a gramos, mililitros o piezas.
• Usa una receta dentro de otra: betún, relleno, bizcocho base.
• Suma costos fijos como la caja o el gas.
• Ve cuánto te cuesta cada receta, cada porción y cada pieza, y cuánto te sugerimos cobrar.
• Te avisamos cuando un precio ya está viejo para que lo actualices.

LLEVA TUS PEDIDOS
• Registra pedidos con fecha y hora de entrega, cliente, anticipo y pagos.
• Sigue el estado de cada pedido: pendiente, en proceso, entregado o cancelado.
• Ve lo que te toca hacer para cada pedido y cuántas tandas necesitas.

TU DINERO EN ORDEN
• Finanzas: lo que ya cobraste, lo que te deben y tus gastos del mes.
• Descubre cuánto ganas en cada pedido.

INVENTARIO Y COMPRAS
• Lleva lo que tienes en tu alacena y recibe un aviso cuando algo se está acabando.
• Arma tu lista de compras a partir de tus pedidos.
• En el modo compras anotas el precio real mientras compras, y la app actualiza tus costos y registra el gasto.
• Ve en qué tienda te sale más barato cada ingrediente.

HECHA PARA LA COCINA
• Todo se guarda en tu teléfono y funciona sin internet.
• Respaldo automático en la nube de tu cuenta Aye.
• Fotos de referencia: el empaque de una marca, cómo queda una receta o el ticket de un gasto.
• Consejos en el camino para aprender a usarla sin manual.

AyeKitchen es parte de AyeApps. Entra con tu cuenta de Apple o con tu correo.

## Novedades de esta versión (máx. 4000)
Primera versión de AyeKitchen en el App Store: costeo de recetas, pedidos, finanzas, inventario y lista de compras, todo en tu teléfono y con respaldo automático.

## URLs
- Soporte: https://ayeapps.com/es/contact
- Marketing (opcional): https://ayeapps.com
- Política de privacidad: PENDIENTE (ver politica-de-privacidad.md; hay que publicarla, propuesta https://ayeapps.com/es/privacy)

## Categorías
- Principal: Negocios
- Secundaria: Comida y bebida

## Clasificación por edad
4+ (en el cuestionario, todo "Ninguno"; sin acceso web abierto, sin contenido generado por otros usuarios).

## Copyright
2026 AyeApps

## Privacidad de la app (cuestionario "App Privacy")
Rastreo (tracking): No. No hay SDK de terceros, publicidad ni analítica.

Datos recolectados, todos "vinculados al usuario", propósito "Funcionalidad de la app", sin rastreo:
- Información de contacto → Correo electrónico; Nombre (si la cuenta lo tiene).
- Identificadores → ID de usuario (cuenta Aye).
- Contenido del usuario → Fotos (fotos de referencia en el respaldo); Otro contenido del usuario (recetas, ingredientes, pedidos, clientes con nombre y teléfono opcional, gastos, inventario: viajan en el respaldo).

- Ubicación → Ubicación precisa (solo el punto que la persona marca con "Usar mi ubicación" para una tienda o puesto; viaja en el respaldo). Aplica desde la versión que agrega tiendas y puestos con mapa (2.2.0). Vinculada al usuario, propósito "Funcionalidad de la app", sin rastreo.

- Identificadores → ID de dispositivo (el token de notificaciones push y el identificador aleatorio de la instalación). **Solo desde la versión que activa el push remoto (fase 2 del panel; no aplica a la 2.2.0 si el push remoto aún no está activo).** No vinculado a la identidad del usuario, propósito "Funcionalidad de la app" y, para promociones aceptadas, "Publicidad o marketing del desarrollador". Sin rastreo.

No se recolectan: contactos de la agenda, datos financieros de tarjetas, salud, historial de navegación, diagnósticos.

## Información para la revisión (App Review Information)
Contacto: nombre, teléfono y correo del usuario (contact@ayeapps.com).

Cuenta de prueba: PENDIENTE. Crear una cuenta de correo real en producción (no test/test, que solo existe en Debug), entrar una vez desde TestFlight y cargar unos datos de ejemplo. Poner aquí correo y contraseña.

Notas (pegar en inglés, que es lo que lee el revisor):

AyeKitchen helps home bakers calculate the real cost of their recipes and manage orders. All data is stored on the device and works offline; the server is only used for sign-in and for automatic backups of the user's own data.

How to sign in: tap "Sign in with Apple", or use the demo account below (email and password). The demo account already has sample ingredients, recipes and orders.

Suggested flow: Catalog → open an ingredient (brands, stores, prices) → Recipes → open a recipe to see its cost and suggested price → Orders → open an order → Finance tab for income and expenses.

Account deletion: Home → account icon (top, person in a circle) → "Eliminar mi cuenta Aye" (Delete my Aye account). This deletes the user's data on our server, the Aye account and the local data.

Camera: used only when the user adds an optional reference photo (a product package, a finished recipe or an expense receipt).

The app does not contain in-app purchases, ads or third-party tracking.

## Antes de enviar
1. Publicar la política de privacidad y poner su URL.
2. Crear la cuenta de prueba y ponerla en la información para la revisión.
3. Probar en TestFlight desde un iPhone real: Sign in with Apple, la cuenta de correo de prueba y eliminar cuenta (con una cuenta desechable).
4. Capturas de pantalla: iPhone 6.9" (1320 × 2868 o 1290 × 2796) obligatorias; con datos de ejemplo bonitos, sin datos reales de clientes.
5. Revisar en Xcode la categoría del Info.plist (hoy hay un cambio sin commitear de Utilidades a Negocios; Negocios coincide con esta ficha).
