# I53 — Ajustes: soporte con datos de debug, privacidad y selector de tema

Bloque I53, rama main. Corre en paralelo con I54 (alcances disjuntos). Claude ya dejó hecho: nada de esqueleto, todo lo hace el agente. Lo ejecuta un subagente Sonnet. No cambia el formato de datos.

### PROMPT PARA GEMINI — copiar desde aquí

Objetivo: en Ajustes agregar tres cosas. Uno: un botón "Contactar soporte" que abre el correo hacia soporte@ayeapps.com con un mensaje que ya trae datos de diagnóstico escritos. Dos: una fila "Política de privacidad" que abre https://ayeapps.com/es/kitchen/privacy en Safari. Tres: un selector de tema con Sistema, Claro y Oscuro que se guarda en el dispositivo y se aplica a toda la app.

Archivos permitidos (rutas completas desde la raíz del repo, y nada más):
- ios/aye-kitchen/aye-kitchen/Features/Settings/SettingsView.swift
- ios/aye-kitchen/aye-kitchen/App/AyeKitchenApp.swift
- Archivos nuevos: ios/aye-kitchen/aye-kitchen/Core/Support/SupportMail.swift y ios/aye-kitchen/aye-kitchen/Core/Support/AppTheme.swift

Puntos de integración ya verificados en el código:
- SettingsView tiene la sección privada helpSection (encabezado "Ayuda") con una sola fila, "Volver a ver los consejos". Las filas nuevas de soporte y privacidad van en esa misma sección, después de esa fila. Ojo: el footer actual de esa sección repite por error el texto "Los verás otra vez la próxima vez que abras la app."; cámbialo por "Si algo no funciona, escríbenos y te ayudamos." porque la alerta ya dice lo de los consejos.
- El tema va en una sección nueva "Apariencia" dentro de SettingsView, justo antes de helpSection, con un Picker de tres opciones (Sistema, Claro, Oscuro) en estilo segmentado o de menú, según se vea mejor con los demás ajustes. Respeta Dynamic Type grande.
- AyeKitchenApp tiene un WindowGroup con RootView y modificadores .environment, .fontDesign y .foregroundStyle. El tema se aplica ahí con preferredColorScheme, leyendo el valor guardado con @AppStorage (clave "appearance.theme", valores "system", "light", "dark"; por defecto "system", que equivale a nil en preferredColorScheme). Así el cambio es inmediato en toda la app.
- Hay pantallas que ya fuerzan preferredColorScheme(.dark) por diseño (bienvenida, "Tu negocio", borrar cuenta): no las toques, mandan sobre la preferencia.
- Versión de la app: la versión de mercadotecnia sale de CFBundleShortVersionString y el número de compilación de CFBundleVersion en Bundle.main.
- Datos de la cuenta y del negocio: el store local es LocalStore.shared y expone data (KitchenData) con las listas ingredients, presentations, recipes, orders, customers y expenses. El identificador de cuenta sale del estado de sesión signedIn (me.id) en SessionStore, que SettingsView ya recibe por el entorno.

Requisitos:
1. AppTheme.swift: un enum con los tres casos, con el valor guardado como texto, el título en español de México ("Sistema", "Claro", "Oscuro") y la propiedad colorScheme opcional (nula para Sistema). Un valor guardado desconocido se trata como Sistema.
2. SupportMail.swift: un tipo que arma la URL mailto hacia soporte@ayeapps.com con asunto "Soporte aye-kitchen" y cuerpo con un encabezado en español pidiendo que la persona escriba su problema arriba de la línea, seguido de un bloque de diagnóstico con estas líneas: versión y compilación de la app; versión de iOS; identificador de modelo del iPhone (el de uname, por ejemplo iPhone16,2); idioma y región; tema elegido y tema efectivo; tamaño de texto (Dynamic Type) actual; si hay sesión abierta y el identificador de cuenta; cantidades de ingredientes, marcas, recetas, pedidos, clientes y gastos activos (solo números, nunca nombres ni contenido); la versión del esquema de datos que usa el respaldo (la constante que ya exista en KitchenDomain, no la inventes; si no hay una pública, omite esa línea); fecha y hora de generación en formato ISO. Todo con codificación de porcentaje correcta y saltos de línea. Nunca incluyas nombres de recetas, clientes, precios ni correo de la persona.
3. El botón "Contactar soporte" abre esa URL con openURL del entorno. Si el dispositivo no puede abrirla (no hay app de correo), muestra una alerta "No hay correo configurado" con el texto "Escríbenos a soporte@ayeapps.com" y un botón para copiar la dirección al portapapeles.
4. La fila "Política de privacidad" es un Link a la URL indicada, con icono de enlace externo discreto, igual de legible que las demás filas.
5. Etiquetas de accesibilidad claras en las filas nuevas, textos en español de México, sin signos de más.
6. No toques ningún otro ajuste ni la sección debug.

Pruebas: si la lógica del cuerpo del correo se puede probar sin la interfaz, agrega una prueba pequeña de que el cuerpo contiene las líneas de diagnóstico y no contiene nombres de recetas ni de clientes; si el target de pruebas de la app no existe, no lo crees: déjalo anotado en tu resumen. swift test de ios/KitchenKit debe seguir pasando.

Ya existe y no debe cambiar: Entities.swift, KitchenData.swift, CodingKeys, docs/backup-format.md, schema_version, los respaldos congelados, el resto de SettingsView y las pantallas que fuerzan modo oscuro.

Criterios de aceptación: en Ajustes aparecen Apariencia con tres opciones y, en Ayuda, las filas de soporte y privacidad. Cambiar el tema se ve al instante y se conserva al cerrar y abrir la app. El correo se abre con el diagnóstico escrito. No corras xcodebuild ni el simulador: Claude compila al auditar.

Cierre obligatorio: si algo choca con el alcance (prueba, linter, tipo), detente y pregunta en vez de cambiar código fuera de la lista. No dejes scripts auxiliares (bórralos). No reviertas cambios que veas en archivos fuera de tu alcance, otro agente puede estar trabajando.

### FIN DEL PROMPT PARA GEMINI
