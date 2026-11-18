Bloque K8. Rama `main`. Corre en paralelo con I34 e I35 (I34 solo toca pantallas de Catálogo y la línea de receta; I35 otras pantallas). Pedidos del usuario (2026-11-17): (1) en el campo "Grupo" del ingrediente, sugerir los grupos ya usados y que no se separen por mayúsculas o acentos; (2) en un ingrediente que se cuenta por pieza, la equivalencia debe preguntarse "1 pieza = X gramos" y no "1 gramo = X piezas". Claude ya dejó el esqueleto: `Rules/CatalogGroups.swift` (cuatro funciones) y `Rules/ConversionDisplay.swift` (tres funciones), con cuerpo provisional marcado "ESQUELETO K8". No cambia el formato guardado.

### PROMPT PARA GEMINI — copiar desde aquí

**Bloque K8 de AyeKitchen: grupos del catálogo tolerantes y equivalencias por pieza (KitchenKit).** Trabaja en la rama `main`. Antes de escribir, lee completos `ios/KitchenKit/Sources/KitchenDomain/Rules/CatalogGroups.swift` y `Rules/ConversionDisplay.swift` (sus comentarios son parte del spec), `Rules/CatalogListQueries.swift` (funciones `catalogList` y `catalogGroups`), el tipo `Qty` en `KitchenData.swift` (`Qty.decimal`, `Qty.text`) y la sección "Integridad de los datos" de `GEMINI.md`.

**Alcance cerrado, solo dentro de `ios/KitchenKit/`:**
- `Sources/KitchenDomain/Rules/CatalogGroups.swift`: los cuerpos de las cuatro funciones y funciones privadas de apoyo en ese archivo. Quita los comentarios "ESQUELETO K8".
- `Sources/KitchenDomain/Rules/ConversionDisplay.swift`: los cuerpos de las tres funciones y funciones privadas de apoyo en ese archivo. Quita los comentarios "ESQUELETO K8".
- `Sources/KitchenDomain/Rules/CatalogListQueries.swift`: solo el cuerpo de `catalogGroups()` y el paso 5 (filtro por grupo) de `catalogList`.
- `Tests/KitchenDomainTests/CatalogGroupsTests.swift` (nuevo) y `Tests/KitchenDomainTests/ConversionDisplayTests.swift` (nuevo).
- Nada más. No cambies firmas ni tipos públicos (I34 ya los usa en paralelo). No toques `Entities.swift`, `KitchenData.swift`, `CatalogRules.swift`, `CatalogQueries.swift` ni ninguna prueba existente.

**Lo que ya existe y no cambia:** el formato guardado (`Ingredient.group`, `IngredientConversion.quantityInBase`), las reglas `createIngredient` y `updateIngredient`, `activeIngredients(q:group:now:)`, el costeo y todas las pruebas de hoy (132). Ninguna función de este bloque escribe datos: todas son de lectura o cálculo puro.

**Requisitos de grupos (`CatalogGroups.swift`).**
1. `catalogGroupKey`: quita espacios y saltos de línea a los lados, deja un solo espacio entre palabras, y quita mayúsculas y acentos (por ejemplo `folding` con opciones de mayúsculas y diacríticos y locale `es_MX`). "  LÁCTEOS ", "lacteos" y "Lácteos" dan la misma clave; "Harinas  finas" y "harinas finas" también.
2. `catalogGroupTitle(for:)`: entre los ingredientes activos cuyo grupo tiene la misma clave que `raw`, la forma escrita (sin espacios a los lados) más repetida; empate: la primera con `localizedStandardCompare`. Sin coincidencias: `raw` sin espacios a los lados.
3. `catalogGroupSuggestions(matching:)`: un elemento por clave de los grupos de ingredientes activos (vacíos no cuentan), mostrado con `catalogGroupTitle`; orden: más ingredientes primero, empates por `localizedStandardCompare`. Si la clave de `text` no es vacía, solo los grupos cuya clave contiene esa clave ("lac" encuentra "Lácteos").
4. `existingCatalogGroup(matching:excludingIngredientId:)`: clave de `text` vacía → nulo. Si algún ingrediente activo distinto de `excludingIngredientId` tiene un grupo con la misma clave, devuelve el título de ese grupo calculado solo con esos otros ingredientes; si no, nulo.
5. Calcula todo en una pasada por los ingredientes; no recorras la lista una vez por grupo.

**Requisitos en `CatalogListQueries.swift`.**
6. `catalogGroups()`: un elemento por clave, mostrado con su título (regla 2), ordenados con `localizedStandardCompare`. Sigue sin contar vacíos ni borrados.
7. Paso 5 de `catalogList`: un ingrediente pasa el filtro de grupo si la clave de su grupo es igual a la clave de `filter.group`. Un `filter.group` cuya clave es vacía no filtra.

**Requisitos de equivalencias (`ConversionDisplay.swift`).**
8. `isPerPiece`: verdadero solo para `.pz`.
9. `shownAmount`: base g o ml devuelve el mismo texto si es un número mayor que cero. Base pz: 1 entre el valor, redondeado a 6 decimales, sin ceros sobrantes, como texto del dominio (`Qty.text`). Nulo si el texto no es número o no es mayor que cero.
10. `quantityInBase(fromShown:baseUnit:)`: base g o ml devuelve el mismo texto si es un número mayor que cero. Base pz: 1 entre el valor, redondeado a 10 decimales, sin ceros sobrantes. Nulo si no es número, no es mayor que cero o si el redondeo da cero.
11. Usa `Decimal` y redondeo de `Decimal` (sin `Double`).

**Pruebas.**
- `CatalogGroupsTests.swift` (datos armados en la prueba con hora fija, como en `CatalogListTests.swift`): ingredientes con grupos "Lácteos" (2), "lacteos" (1), "  Secos " (1), "Harinas finas" (1), uno sin grupo y uno borrado con grupo "Dulces". Casos: claves iguales y distintas (incluido el espacio interno doble); `catalogGroups()` da `["Harinas finas", "Lácteos", "Secos"]`; sugerencias sin texto en orden de uso ("Lácteos" primero, con 3); sugerencias con "LAC" y con "har"; `catalogList` con grupo "LACTEOS" trae los tres lácteos; `existingCatalogGroup` con "lácteos " devuelve "Lácteos"; con el id de un ingrediente excluido sigue encontrando a los otros; con "Dulces" (solo un borrado) es nulo; con "Frutas" es nulo; con texto vacío es nulo.
- `ConversionDisplayTests.swift`: base g y ml devuelven lo mismo en ambos sentidos; base pz "50" se guarda como "0.02" y "0.02" se muestra como "50"; base pz "3" se guarda como "0.3333333333" y eso se muestra como "3"; "0", "-1", "abc" y "" dan nulo en las dos funciones; un número tan grande que el inverso redondea a cero da nulo.

**Criterios de aceptación.**
1. Desde `ios/KitchenKit/`, `swift test` pasa (las 132 de hoy, sin cambiarlas, más las tuyas) sin advertencias nuevas.
2. `git status` solo muestra los archivos del alcance.
3. Firmas públicas idénticas a las del esqueleto.

Si algo choca con el alcance (una prueba, un tipo, el linter), detente y pregunta en vez de cambiar código fuera del alcance. No dejes scripts de ayuda: bórralos. No reviertas cambios que veas en archivos fuera de tu alcance (otros agentes trabajan en la app).

### FIN DEL PROMPT PARA GEMINI
