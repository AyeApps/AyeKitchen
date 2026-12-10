# I77 · Traducción al inglés y versión 3.0.0

Bloque I77 · rama ingles-3.0 · va al final, solo. Antes, Claude compila, exporta las localizaciones con xcodebuild y deja en docs/i18n/llaves.md la lista completa de textos por catálogo.

### PROMPT PARA GEMINI — copiar desde aquí

Lee GEMINI.md, docs/agy/_ingles.md (el glosario manda) y docs/i18n/llaves.md. Si ese archivo no existe, detente y avisa.

Alcance cerrado: ios/aye-kitchen/aye-kitchen/Localizable.xcstrings, ios/aye-kitchen/aye-kitchen/InfoPlist.xcstrings, ios/KitchenKit/Sources/KitchenDomain/Localizable.xcstrings, ios/aye-kitchen/aye-kitchen/Core/WhatsNew/WhatsNew.json y WhatsNew.en.json, una prueba nueva LocalizationCatalogTests.swift en KitchenKit, y en project.pbxproj únicamente MARKETING_VERSION (a 3.0.0) y agregar en a knownRegions (autorizado solo para esto).

1. Cada llave de la lista queda en su catálogo con traducción al inglés, marcada como traducida. Respeta los marcadores de interpolación en número y tipo; si en inglés cambia el orden, usa marcadores numerados.
2. Usa el glosario sin excepciones. Los textos de botones y pestañas deben ser cortos.
3. No cambies ninguna llave ni ningún texto en español.
4. Agrega en ambos archivos de novedades la entrada 3.0.0, primera de la lista, con showOnUpdate verdadero: AyeKitchen ya está en inglés y sigue el idioma del iPhone.
5. La prueba nueva lee los catálogos como JSON y verifica que toda llave tiene inglés no vacío y que los marcadores coinciden entre español e inglés.

Criterios de aceptación: swift test pasa; ninguna llave sin traducir.

Si algo choca con el alcance (una prueba, un tipo, un archivo que no está en la lista), detente y pregunta; no cambies código fuera del alcance. No compiles la app de iOS. No dejes scripts auxiliares; si creas uno, bórralo. No reviertas cambios que veas en archivos fuera de tu alcance: puede haber otro agente trabajando.

### FIN DEL PROMPT PARA GEMINI
