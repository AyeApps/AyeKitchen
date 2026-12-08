# Consejos y guía de AyeKitchen: propuesta para la 2.2.0

Borrador de Claude, 2026-12-08. **Los textos de los consejos los aprueba el usuario** (regla de `KitchenTips.swift`): nada de esto se implementa hasta que lo apruebes o lo edites. Tono: tuteo, mexicano, corto, sin tecnicismos ("fuente" solo cuando ya se vio en pantalla; para la persona son "marcas y a granel").

## 1. Cómo se mostrarán

- **Consejo en línea (TipView):** tarjeta dentro de una lista o pantalla, se cierra y no vuelve. Para cosas que conviene leer antes de actuar.
- **Globo sobre un botón (popoverTip):** para un botón o control que no se entiende solo.
- **Guía rápida (nuevo):** una hoja de ayuda con 6 secciones cortas, en Ajustes > Ayuda > "Guía rápida", y un botón "?" (icono de pregunta, discreto) en las pantallas complejas que abre la sección correspondiente. Sirve de tutorial y de consulta: los consejos aparecen una sola vez; la guía siempre está.
- **Reglas:** máximo **un** consejo visible por pantalla; los de hojas (Compré, Contar, Ajustes) salen la primera vez que se abre esa hoja; los condicionales se prenden solo cuando aplican (como `IngredientCurrentBrandTip`). "Volver a ver los consejos" en Ajustes sigue reiniciándolos todos.

## 2. Lo que ya está explicado (13 consejos) y los huecos

Ya hay consejo en: Catálogo (marcas, tiendas), Ingrediente (la que usamos, equivalencias, tamaño del paquete), Recetas (cuánto sale, costos que no son ingrediente, subrecetas, costear con otra marca, versiones), Pedido nuevo (por pieza o tanda), Finanzas (gastos), Ajustes (respaldo). Hay hojas de ayuda para unidad base, equivalencias y costos fijos.

**Sin ninguna explicación hoy:** todo Inventario (el más urgente: Compré, Contar, Ajustes, Por fuente, mínimo y merma), estado del pedido y descuento de ingredientes, abonos, lista de compras, tiendas y puestos con mapa, "Tu precio" de la receta, Clientes, la gráfica de uso y niveles, y el panel de costos de recetas.

## 3. Consejos nuevos propuestos (para aprobar o editar)

Formato: **Título** — mensaje. Dónde sale. Cuándo.

### Inventario (prioridad alta)
1. **Lo que tienes, al día** — "Tu inventario se actualiza con tus compras, tus pedidos y tus conteos. Cuenta de vez en cuando para cuadrarlo." Pantalla Inventario (lista), la primera vez. *Icono: shippingbox.*
2. **Empieza a llevar inventario** — "Cuenta lo que tienes hoy. Desde ahí sumamos tus compras y restamos tus pedidos." Detalle de un ingrediente sin inventario, sobre "Contar lo que tengo". *Icono: checklist.*
3. **Compré, Contar y Ajustes** — "Compré suma lo que surtes. Contar cuadra con lo que hay de verdad. Ajustes corrige una merma o lo que usaste fuera de la app." Detalle de un ingrediente con inventario, globo sobre la fila de botones, la primera vez. *Icono: arrow.left.arrow.right.*
4. **Por marca y a granel** — "Aquí ves cuánto hay de cada marca y de lo que compras a granel. Si dice aprox., cuenta ese ingrediente para dejarlo exacto." Bloque "Por fuente" (renombrar a "Por marca y a granel" si lo apruebas; hoy dice "Por fuente"), la primera vez que aparece. *Icono: square.stack.3d.up.*
5. **Tu mínimo** — "Pon cuánto no quieres que baje y te avisamos en Inicio. La merma es lo que se pierde al preparar." Sobre "Ajustar mínimo y merma", la primera vez. *Icono: bell.*
6. **Por paquetes o a granel** — "Por paquetes: eliges la marca y cuántos compraste. A granel: escribes la cantidad; la marca es opcional." Hoja Compré, la primera vez. *Icono: cart.*
7. **¿Dónde compraste?** — "Elige la tienda o el puesto. Si no está, créalo ahí mismo; luego le puedes guardar la zona y el mapa." Hoja Compré, junto al selector de tienda, la primera vez que se abre con tiendas. *Icono: storefront.*
8. **Cuenta cada uno** — "Escribe lo que hay de cada marca y de lo que tienes a granel. Lo que dejes vacío se queda como estaba. Con Igual copias lo que la app espera." Hoja Contar, la primera vez. *Icono: list.bullet.clipboard.*
9. **Paquetes más suelto** — "Si tienes 2 paquetes y 200 g sueltos, escribe 2 en Paquetes y 200 en Más suelto. Nosotros sumamos." Hoja Contar, sobre la primera fila de marca, la primera vez. *Icono: plus.forwardslash.minus.*
10. **¿De dónde sale la diferencia?** — "Si contaste de más o de menos, cuéntanos por qué: te dieron de más, sobró, merma… Es opcional." Sección de diferencia en Contar, la primera vez que aparece. *Icono: questionmark.circle.*
11. **Ajustes sin contar** — "Úsalos para corregir algo puntual: una merma, algo que sobró o faltó. Elige de qué marca sale." Hoja Ajustes, la primera vez. *Icono: slider.horizontal.3.*
12. **Cómo leer la gráfica** — "Arriba, cuánto hay de cada marca. Abajo, cuánto se usó en pedidos. Toca un día, semana o mes para ver los números." Pantalla "Uso y niveles", la primera vez. *Icono: chart.bar.xaxis.*

### Pedidos
13. **El estado de tu pedido** — "Pendiente, En proceso y Entregado. Al pasar a En proceso puedes descontar los ingredientes de tu inventario." Detalle del pedido, sobre la tarjeta de estado, la primera vez. *Icono: flame.*
14. **¿De qué marca sale?** — "Cada receta usa la marca que le fijaste. Cámbiala si ese día usaste otra, y el inventario baja de la correcta." Hoja "Descontar del inventario", la primera vez. *Icono: arrow.triangle.branch.*
15. **Abonos** — "Registra cada abono y te mostramos cuánto falta por cobrar." Hoja de pagos, la primera vez. *Icono: banknote.*

### Tiendas, compras y recetas
16. **Tiendas y puestos** — "Guarda la zona (Mercado de la Cruz) y una nota para reconocerlo. Con Usar mi ubicación guardas el punto en el mapa; solo se usa en ese momento." Formulario de tienda o puesto, la primera vez. *Icono: mappin.and.ellipse.*
17. **Tu lista de compras** — "Armamos lo que te falta con lo que piden tus pedidos menos lo que ya tienes." Lista de compras, la primera vez. *Icono: cart.badge.plus.*
18. **Precio real** — "Al palomear un producto te pedimos el precio real. Así tus costos siempre están al día." Lista de compras, al palomear el primero. *Icono: tag.*
19. **Tu precio de venta** — "Pon cuánto cobras por tanda o por pieza y calculamos tu ganancia." Detalle de receta, sobre "Tu precio", cuando aún no tiene precio. *Icono: dollarsign.circle.*
20. **Tus clientes** — "Guarda su nombre, teléfono y notas para llenar tus pedidos más rápido." Lista de clientes vacía o la primera vez. *Icono: person.2.*
21. **Qué receta te deja más** — "Aquí comparas el costo de tus recetas con tu precio de venta." Panel de costos de recetas (Finanzas), la primera vez. *Icono: chart.line.uptrend.xyaxis.*

## 4. Guía rápida (hoja de ayuda, siempre disponible)

Ajustes > Ayuda > **Guía rápida**, y botón "?" en: Inventario, detalle del ingrediente (bloque de inventario), hoja Contar, detalle del pedido y lista de compras. Seis secciones, cada una de 3 a 5 líneas y con un ejemplo:

1. **Primeros pasos**: ingrediente con marca y precio, receta, pedido, finanzas.
2. **Marcas, tiendas y puestos**: una marca por producto, "la que usamos", tienda o puesto con zona y mapa.
3. **Inventario por marca y a granel**: cómo se suma y se resta, qué significa "aprox.".
4. **Contar bien**: un ejemplo con paquetes más suelto y con una diferencia explicada; recordar pedidos en proceso.
5. **Pedidos y descuento**: estados, descontar ingredientes, qué marca sale de cada receta, regresar al inventario.
6. **Gráfica y costos**: leer "Uso y niveles" y el costo por marca de cada receta.

## 5. Otros textos que conviene aclarar (no son consejos)

- Bloque "Por fuente" → **"Por marca y a granel"** (la palabra "fuente" no se usa en el resto de la app).
- Botón **Contar** en el detalle del ingrediente → mantener, y que **Corregir** (junto a "Tienes X") diga **"Corregir cantidad"**.
- Estado vacío de Inventario sin ingredientes: ya explica; sumar "Después cuenta lo que tienes en cada ingrediente".
- Frase de la hoja Contar sobre "aprox." (larga hoy): acortar a "Lo que escribas se guarda como la cuenta real de esa marca."

## 6. Para decidir

- ¿Apruebas los 21 textos tal cual, o cuáles editas o quitas? (Sugiero empezar con los **12 de Inventario** y los **4 de Pedidos y Tiendas**, y dejar los demás para una segunda tanda.)
- ¿Te gusta la **Guía rápida** con botón "?" o prefieres solo consejos?
- ¿Aceptas renombrar "Por fuente" a "Por marca y a granel"?
