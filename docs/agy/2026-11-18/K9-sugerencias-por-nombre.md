Bloque K9. Rama `main`. Corre en paralelo con I37 e I38 (I38 ya llama `IngredientSuggestions.match(name:)`, que hoy devuelve nulo; con K9 empieza a sugerir). Pedido del usuario (2026-11-18): "que en las equivalencias venga default una base de datos pequeña" e "igual una base precargada de categorías para que con el nombre del ingrediente se pueda colocar automáticamente", "que se llene solo pero que aún se pueda modificar o crear las propias". Claude ya dejó en `ios/KitchenKit/Sources/KitchenDomain/Rules/IngredientSuggestions.swift` los tipos (`SuggestedConversion`, `IngredientSuggestion`), la tabla `IngredientSuggestions.all` (valores investigados y ajustados a la taza de 240 ml del sistema) y `match(name:)` vacío. No cambia el formato guardado: la tabla no se guarda en ningún lado.

### PROMPT PARA GEMINI — copiar desde aquí

**Bloque K9 de AyeKitchen: reconocer un ingrediente común por su nombre (KitchenKit).** Trabaja en la rama `main`. Sigue `GEMINI.md`, sobre todo "Integridad de los datos". Antes de escribir, lee completos `ios/KitchenKit/Sources/KitchenDomain/Rules/IngredientSuggestions.swift`, `ios/KitchenKit/Sources/KitchenDomain/Rules/CatalogGroups.swift` (la función `KitchenData.catalogGroupKey`, que ya quita espacios de más, mayúsculas y acentos), `ios/KitchenKit/Sources/KitchenDomain/SystemUnits.swift` y `ios/KitchenKit/Sources/KitchenDomain/Rules/ConversionDisplay.swift` (para entender qué significa `shownAmount` en base pieza).

**Alcance cerrado:** en `IngredientSuggestions.swift` solo el cuerpo de `match(name:)` y las funciones privadas de ayuda que necesites dentro de ese mismo archivo; y un archivo de pruebas nuevo `ios/KitchenKit/Tests/KitchenDomainTests/IngredientSuggestionsTests.swift`. Nada más.

**Lo que ya existe y no cambia:** los tipos públicos y sus nombres (`SuggestedConversion`, `IngredientSuggestion`, `IngredientSuggestions.all`, la firma `match(name:)`), los valores de la tabla, `Entities.swift`, `KitchenData.swift`, `SystemUnits`, todas las pruebas existentes y los respaldos congelados. Si una prueba nueva descubre un error en la tabla (unidad que no existe, nombre repetido, un número que no se lee), no corrijas la tabla: detente y dime cuál.

**Requisitos de `match(name:)`.**
1. Calcula la clave del texto con `KitchenData.catalogGroupKey`. Si queda vacía, devuelve nulo.
2. Variantes del texto a comparar, en este orden: la clave tal cual; la clave con cada palabra terminada en "s" sin esa "s" (solo palabras de 4 letras o más); la clave con cada palabra terminada en "es" sin ese "es" (solo palabras de 5 letras o más). Así "Huevos blancos" se lee como "huevo blanco" y "Limones" como "limon".
3. Cada nombre de la tabla se compara también por su clave (`catalogGroupKey`, así "limón" y "limon" son iguales). Un nombre coincide con una variante si son iguales, o si la variante empieza con el nombre seguido de un espacio (así "harina de trigo selecta 1 kg" coincide con "harina de trigo").
4. Entre todas las coincidencias gana la del nombre más largo (en caracteres de la clave). Así "azúcar glass" gana sobre "azúcar", "leche condensada" sobre "leche", "mantequilla de cacahuate" sobre "mantequilla" y "harina de maíz" sobre "harina". Si hay empate, gana la que aparece primero en `all`.
5. Una coincidencia exacta con la clave tal cual gana sobre las de las variantes de plural, aunque sea más corta.
6. Texto parcial que no es un nombre completo no coincide: "har", "lech" y "azu" dan nulo.
7. Que sea rápido: se llama cada vez que la persona escribe una letra. Si quieres, precalcula una vez las claves de la tabla en una constante estática privada.

**Pruebas (Swift Testing, como las demás del paquete).**
1. Casos que deben dar el primer nombre indicado: "Harina" → "harina de trigo"; "  HARINA de Trigo Selecta " → "harina de trigo"; "Harina de maíz" → "harina de maíz"; "Azúcar Glass" → "azúcar glass"; "azucar" → "azúcar"; "Huevos" → "huevo"; "Limones" → "limón"; "Leche condensada La Lechera" → "leche condensada"; "Leche" → "leche"; "Mantequilla de cacahuate" → "crema de cacahuate"; "Queso crema Philadelphia" → "queso crema"; "Fresas" → "fresa"; "Pechuga de pollo" → "pollo" (su primer nombre).
2. Casos nulos: "", "   ", "har", "xyz", "Pastel de chocolate".
3. Validación de toda la tabla: cada `unitAbbreviation` existe en `SystemUnits.byId` por `unitId`; la base de esa unidad es distinta de la `baseUnit` de la sugerencia; si `baseUnit` es nula, no hay equivalencias; cada `shownAmount` se lee con `Qty.decimal` como un número mayor que cero; ninguna clave de nombre se repite entre dos sugerencias distintas; todos los nombres ya vienen en minúsculas.
4. Una prueba que confirma que la tabla no toca datos: arma un `KitchenData` vacío en la prueba, llama `match` con varios nombres y verifica que el `KitchenData` sigue igual (por ejemplo, codificándolo antes y después y comparando).

**Criterios de aceptación.**
1. `swift test` en `ios/KitchenKit/` pasa completo (las 149 de antes más las tuyas) y `FrozenBackupTests` sigue pasando.
2. `git status` solo muestra `IngredientSuggestions.swift` y el archivo de pruebas nuevo.

Si algo choca con el alcance (una prueba, un tipo, el linter), detente y pregunta en vez de cambiar código fuera del alcance. No dejes scripts de ayuda: bórralos. No reviertas cambios que veas en archivos fuera de tu alcance (otros agentes trabajan en las pantallas).

### FIN DEL PROMPT PARA GEMINI
