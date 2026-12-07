Bloque I51 de aye-kitchen. Repo: `/Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen`, rama `main`. Corre solo. Pedido del usuario (2026-12-07): las fotos de la receta quedan hasta abajo; las quiere arriba como portada de la receta, con la imagen que se desvanece hacia el fondo de la app y los detalles debajo. Esto cambia la decisión de 2026-11-06 ("referencias: apoyo, no imagen de la cosa"): solo para el detalle de receta, las fotos ahora también sirven de portada. Listas, pedidos y demás pantallas no cambian.

### PROMPT PARA GEMINI — copiar desde aquí

**Bloque I51 de AyeKitchen: portada con foto en el detalle de receta.**

**Dónde trabajas.** Solo en el repo `/Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen`, rama `main`, dentro de `ios/aye-kitchen/aye-kitchen/`.

**Antes de escribir, lee completos:**
- `/Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/GEMINI.md`, "Reglas de iOS": no compilas la app con xcodebuild ni abres el simulador; revisa tu código a mano. Claude compila al auditar.
- `/Volumes/External Disk Sn-001/01-Tech/Code/aye/aye-kitchen/DESIGN.md` y `docs/agy/_pantallas-locales.md`.
- `Features/Recipes/RecipeDetailView.swift` completo.
- `Features/Shared/References/ReferencesSection.swift` y `Features/Shared/References/ReferenceViewer.swift`.

**Alcance cerrado (solo estos archivos):**
1. `Features/Recipes/RecipeDetailView.swift`.
2. Nuevo: `Features/Recipes/RecipeCoverHeader.swift`.

**Lo que ya existe y debes usar (verificado):**
- Fotos de una receta, en orden: `store.data.references(of: .recipe(recipe.id))` (KitchenKit, `ReferenceRules.swift`), igual que hace `ReferencesSection`.
- Imagen de una foto: `ReferenceStore.shared.image(for: id)`, que devuelve `UIImage?` (nulo si el archivo aún no está en el teléfono; en ese caso esa foto se salta en la portada).
- Visor a pantalla completa: `ReferenceViewer(owner:initialReferenceId:store:imageResolver:)`, presentado con `.fullScreenCover`, como en `ReferencesSection` (líneas 79 a 90). Pasa `imageResolver: nil`.
- `RecipeDetailView.content` arma hoy un `ScrollView` con `headerSection`, `versionSelectorSection`, `creamCostCard`, `warningsSection`, `costBreakdownSection` y, al final, `ReferencesSection(owner: .recipe(recipe.id), store: store)`. El `VStack` tiene padding horizontal `Spacing.xl`.
- `body` usa `.navigationTitle(model.recipe?.name ?? "")` con `.navigationBarTitleDisplayMode(.large)` y un `.toolbar` con el botón Editar y el menú de versiones. El fondo es `.canvasBackground`.

**Requisitos:**
1. **Sin fotos (o ninguna con imagen en el teléfono):** la pantalla queda exactamente como hoy. Nada cambia.
2. **Con al menos una foto con imagen:**
   - Arriba de todo, dentro del `ScrollView` y antes de `headerSection`, va `RecipeCoverHeader`: la foto a todo el ancho de la pantalla (sin el padding horizontal del contenido), llenando el espacio (`scaledToFill`) y recortada, con un alto de 340 puntos, que llega hasta arriba por detrás de la barra de navegación y la barra de estado (ignora el área segura superior solo la portada).
   - En la parte de abajo de la foto, un degradado vertical de transparente a `.canvasBackground` que ocupa más o menos el 45 % inferior, para que la imagen se desvanezca en el fondo de la app. Solo colores de Design (`.canvasBackground` y `.clear`); cero colores literales.
   - Justo debajo, sobre el final del degradado (súbelo con un desplazamiento negativo de unos 56 puntos para que se encime con el degradado), el nombre de la receta en `.largeTitle.weight(.heavy)`, `.inkPrimary`, con el padding horizontal normal del contenido. Después siguen `headerSection` y el resto igual que hoy.
   - Varias fotos: la portada es un `TabView` con estilo de página que se desliza entre ellas, con los puntos de página visibles solo si hay más de una. Una sola foto: imagen fija.
   - Tocar la foto abre `ReferenceViewer` en esa foto.
   - Con portada, el título grande de la barra no se muestra (el nombre ya está en la portada): usa modo de título en línea, oculta el título de la barra con un `ToolbarItem(placement: .principal)` vacío y pon el fondo de la barra transparente (`.toolbarBackground(.hidden, for: .navigationBar)`), para que la foto se vea detrás de los botones de regresar y Editar. Los botones existentes del toolbar no cambian.
   - Si la persona baja en la lista, la foto sube con el contenido (no se queda fija).
3. La sección "Fotos" de abajo (`ReferencesSection`) se queda donde está: ahí se agregan y quitan fotos. No la cambies.
4. `RecipeCoverHeader` recibe las imágenes ya resueltas (o los ids y un resolvedor) y una acción para tocar; no lee `LocalStore` por su cuenta. Incluye un `#Preview` con una imagen de sistema o de color sólido de Design.
5. Accesibilidad: la portada lleva etiqueta "Foto de la receta" (con "1 de 3" si hay varias) y el rasgo de botón; con tamaños de texto de accesibilidad, el nombre puede ocupar varias líneas sin cortarse.
6. Cuando cambia el conjunto de fotos (se agrega o se quita una abajo), la portada se actualiza sola, igual que `ReferencesSection`.

**Pruebas:** no hay pruebas automáticas de vistas. Revisa a mano que compilaría (tipos, imports, modificadores). No corras xcodebuild.

**Criterios de aceptación:**
1. `git status` solo muestra los 2 archivos del alcance.
2. Receta sin fotos: idéntica a hoy (título grande en la barra, mismo contenido).
3. Receta con foto: la foto arriba a todo el ancho, detrás de la barra, desvaneciéndose en el fondo; el nombre debajo; los botones regresar y Editar siguen funcionando.
4. Tocar la foto abre el visor. Agregar o quitar fotos abajo actualiza la portada.
5. Cero colores literales nuevos.

Si algo choca con el alcance (una firma, un tipo, un modificador que no existe en la versión de iOS del proyecto), detente y pregunta en vez de cambiar código fuera del alcance. No dejes scripts de ayuda: bórralos. No reviertas cambios que veas en archivos fuera de tu alcance.

### FIN DEL PROMPT PARA GEMINI
