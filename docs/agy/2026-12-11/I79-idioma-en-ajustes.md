# I79 · Opción "Idioma" en Ajustes

Bloque I79 · rama main (3.0.0) · solo, sin bloques en paralelo. Claude ya verificó: la app trae es y en (knownRegions del proyecto), y `KitchenLocale.language` lee la traducción elegida por el sistema, así que el idioma por app de iOS (Ajustes del iPhone > AyeKitchen > Idioma) ya funciona sin tocar la lógica.

### PROMPT PARA GEMINI — copiar desde aquí

Lee GEMINI.md y docs/agy/_ingles.md. Objetivo: que la persona encuentre dentro de la app dónde cambiar el idioma. La app no cambia el idioma por su cuenta: abre la pantalla de ajustes de iOS de esta app, donde iOS muestra la opción Idioma.

Alcance cerrado, nada más:
1. ios/aye-kitchen/aye-kitchen/Features/Settings/SettingsView.swift
2. ios/aye-kitchen/aye-kitchen/Localizable.xcstrings (solo agregar las llaves nuevas de este bloque con su inglés; no reordenar ni tocar otras llaves)
3. CHANGELOG.md (una línea en la sección 3.0.0 > Inglés)

Lo que ya existe y no cambia: KitchenLocale (ios/KitchenKit/Sources/KitchenDomain/KitchenLocale.swift), el selector de Tema, el resto de las secciones de Ajustes, y cualquier archivo fuera del alcance.

Puntos de integración ya verificados:
- SettingsView ya tiene la propiedad de entorno openURL y una sección computada appearanceSection con título "Apariencia" que contiene el selector de Tema (dos variantes según dynamicTypeSize.isAccessibilitySize).
- El patrón para abrir los ajustes de la app ya se usa en Features/Settings/NotificationsSettingsView.swift: construir la URL con UIApplication.openSettingsURLString y pasarla a openURL. Copia ese patrón.
- Para saber el idioma actual usa KitchenLocale.language (devuelve "en" o "es"); importa KitchenDomain si el archivo no lo hace ya.

Requisitos:
1. Dentro de appearanceSection, debajo del selector de Tema (fuera del if/else, para que aparezca en ambas variantes), agrega una fila tipo botón con la etiqueta "Idioma", ícono del sistema "globe", y a la derecha, en texto secundario, el nombre del idioma actual escrito en su propio idioma: "Español" cuando el idioma es es y "English" cuando es en. Esos dos nombres no se traducen (marca que no se traduzcan, por ejemplo con Text verbatim).
2. Al tocar la fila se abre la URL de ajustes de la app con openURL, igual que en NotificationsSettingsView.
3. Agrega al Section un pie (footer) con el texto: "Se cambia en los ajustes del iPhone. Al volver, la app se abre en el idioma que elijas." Si cambiar a Section con footer obliga a reescribir el encabezado, conserva el mismo título "Apariencia".
4. Accesibilidad: la fila se lee como "Idioma, Español" (o English) y con la pista "Abre los ajustes del iPhone". Usa accessibilityHint.
5. Los textos tienen que verse con el color de texto normal de la fila (no azul de enlace), igual que las otras filas de Ajustes que navegan; el chevron o ícono de salida a la derecha es opcional, pero si lo pones usa "arrow.up.forward" en gris.
6. En Localizable.xcstrings agrega con su inglés: "Idioma" → "Language"; el pie → "You change it in iPhone Settings. When you come back, the app opens in the language you chose."; "Abre los ajustes del iPhone" → "Opens iPhone Settings". Sigue el glosario de docs/agy/_ingles.md. Inserta las llaves sin reformatear el resto del archivo (el diff del catálogo debe ser solo las llaves nuevas).
7. CHANGELOG.md, sección "## 3.0.0 (en preparación)" > "### Inglés", agrega la línea: "- Ajustes > Idioma: cambia el idioma de la app sin cambiar el del iPhone."

Pruebas: corre swift test dentro de ios/KitchenKit y deben pasar todas (incluida la de catálogos de traducción). No compiles la app con xcodebuild ni abras el simulador: Claude compila al auditar.

Criterios de aceptación: en Ajustes > Apariencia, bajo Tema, aparece "Idioma · Español" (o "Language · English" con el iPhone en inglés); al tocarla abre la pantalla de AyeKitchen en Ajustes de iOS; el diff toca solo los tres archivos del alcance; swift test pasa.

Si algo no cuadra con el alcance (una prueba, el linter, un tipo), detente y pregunta en lugar de cambiar código fuera del alcance. No dejes scripts auxiliares: bórralos. No reviertas cambios que veas en archivos fuera de tu alcance (puede haber otro agente trabajando).

### FIN DEL PROMPT PARA GEMINI
