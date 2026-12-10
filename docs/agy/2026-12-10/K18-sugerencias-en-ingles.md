# K18 · Sugerencias de ingredientes en inglés

Bloque K18 · rama ingles-3.0 · después de K17. En paralelo con I72 a I75.

### PROMPT PARA GEMINI — copiar desde aquí

Lee GEMINI.md y docs/agy/_ingles.md. Objetivo: al escribir "flour" o "milk" con la app en inglés, se llenan grupo, forma de medir y equivalencias igual que hoy con "harina" o "leche".

Alcance cerrado: ios/KitchenKit/Sources/KitchenDomain/Rules/IngredientSuggestions.swift (y archivos nuevos junto a él para la tabla en inglés) y una prueba nueva IngredientSuggestionsEnglishTests.swift.

Ya existe y no cambia: IngredientSuggestions.match(name:), SuggestedConversion, IngredientSuggestion, las pruebas actuales y la tabla en español. KitchenLocale.language (K17).

1. match recibe además el idioma, con valor por defecto KitchenLocale.language, para que las llamadas actuales sigan igual.
2. En inglés busca en una tabla de nombres en inglés (con sinónimos de Estados Unidos y plurales) que reutiliza los mismos valores de equivalencias y de unidad base que la entrada en español, y devuelve el grupo en inglés. Cubre todas las entradas que existen hoy; las muy locales (sin equivalente común en inglés) pueden quedar con su nombre en español como sinónimo.
3. La reducción de plurales en inglés tiene sus propias reglas; la española no se toca.
4. La tabla sigue sin guardarse en datos.

Pruebas: al menos veinte nombres en inglés, plurales, un nombre desconocido y que en español el resultado no cambia. swift test completo pasa.

Si algo choca con el alcance (una prueba, un tipo, un archivo que no está en la lista), detente y pregunta; no cambies código fuera del alcance. No compiles la app de iOS. No dejes scripts auxiliares; si creas uno, bórralo. No reviertas cambios que veas en archivos fuera de tu alcance: puede haber otro agente trabajando.

### FIN DEL PROMPT PARA GEMINI
