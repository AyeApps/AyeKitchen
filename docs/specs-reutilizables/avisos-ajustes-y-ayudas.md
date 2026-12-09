# Spec reutilizable: avisos remotos, ajustes y ayudas

Para implementar estos sistemas en cualquier app. Sale de lo que ya funciona en AyeKitchen (iOS, SwiftUI), escrito sin nada del negocio de esa app.

## Antes de empezar: qué cambia en cada app

Define estos valores y úsalos en todo el spec:

- Identificador de la app en el servidor de configuración (`app_id`).
- Dirección base del servidor de configuración (puede empezar vacía).
- Llaves públicas para verificar la firma.
- Dominios permitidos para los enlaces de los avisos.
- Pantallas internas a las que un aviso puede llevar (rutas).
- Enlace de la tienda de apps.
- Correo de soporte y asunto.
- Dirección de la política de privacidad.
- El "momento de éxito" en el que se pide la reseña.

Orden recomendado: 1) Ajustes, 2) Ayudas, 3) Avisos remotos. Los dos primeros no necesitan servidor.

---

# Parte 1. Avisos remotos

Permite mandar avisos, anunciar versiones nuevas y apagar funciones sin publicar una actualización.

## 1.1 Principios

1. La app funciona igual sin servidor. Con la dirección vacía no hace ninguna petición.
2. Nunca bloquea el arranque ni muestra errores de red.
3. No manda identificadores: solo versión, compilación e idioma.
4. Lo que llega de fuera no es confiable: se firma, se valida y se limpia.

## 1.2 Petición

`GET {base}/v1/apps/{app_id}/config?v={versión}&b={compilación}&lang={idioma}`

- Sin cookies ni cabeceras propias. Espera máxima de 5 segundos.
- Usa `ETag` / `If-None-Match`; un 304 significa "sin cambios".
- Una vez por apertura y como máximo cada 15 minutos.
- La última respuesta válida se guarda en disco y se carga al abrir, antes de pedir la nueva.

## 1.3 Respuesta (JSON)

| Campo | Qué es |
| --- | --- |
| `schema` | Versión del formato (1) |
| `app_id` | Debe coincidir con el de la app o se descarta todo |
| `latest_version` | Última versión publicada |
| `recommended_version` | Por debajo de esta se sugiere actualizar |
| `minimum_version` | Por debajo de esta se puede bloquear |
| `store_url` | Enlace para actualizar |
| `blocking` | `enabled`, `title`, `body` |
| `disabled_features` | Lista de funciones apagadas |
| `messages` | Lista de avisos |
| `signature` | `alg` (ed25519), `key_id`, `value` en base64 |

Cada aviso:

| Campo | Qué es | Si falta |
| --- | --- | --- |
| `id` | Único y estable | Se descarta |
| `type` | `info`, `promo`, `update`, `maintenance`, `critical` | `info` |
| `title`, `body` | Texto por idioma (`es`, `en`) | Sin título se descarta |
| `cta` | `label`, `kind` (`url`, `store`, `route`), `value` | Sin botón |
| `channels` | `card`, `sheet`, `push` | Todos apagados |
| `starts_at`, `ends_at` | Ventana en ISO 8601 | Siempre |
| `min_app_version`, `max_app_version` | A qué versiones va | Todas |
| `languages` | A qué idiomas va | Todos |
| `priority` | Mayor sale primero | 0 |
| `dismissible` | Si se puede cerrar | Sí |
| `frequency` | `once`, `every_days` (con `days`), `every_launch` | `once` |

## 1.4 Piezas a construir

1. **Comparador de versiones:** acepta de 2 a 4 números; los que faltan valen 0. Resultado, en este orden: bloqueo obligatorio (solo si `blocking.enabled` y la versión es menor a la mínima), recomendada, disponible, al día.
2. **Decodificador tolerante:** ignora campos y tipos desconocidos. Un aviso mal formado se descarta solo, sin tirar los demás.
3. **Filtro de seguridad:** enlaces solo `https` a dominios permitidos, sin usuario, contraseña ni puerto; rutas solo de la lista; quita caracteres de control; título máximo 80 y cuerpo 400.
4. **Verificación de firma:** Ed25519 sobre el JSON sin `signature`, con claves ordenadas, sin espacios y sin escapar `/`. Si no verifica, se descarta todo y queda la copia anterior. También se verifica la copia guardada.
5. **Planificador de avisos (función pura):** recibe configuración, fecha, versión, idioma e historial, y devuelve máximo 2 tarjetas y 1 hoja. Ordena por prioridad y luego por fecha de inicio más reciente.
6. **Historial local:** por cada `id`, última vez mostrado, cuántas veces y si se cerró.
7. **Interruptores:** una función `estáApagada(nombre)` que lee la configuración guardada, así sirve sin internet. Incluye `remote_messages` para apagar todos los avisos.

## 1.5 Pantallas

- **Tarjeta** en la pantalla principal, con botón de cerrar si se puede.
- **Hoja** al abrir la app, una por apertura.
- **Aviso de versión nueva:** "Actualizar" y "Ahora no". Se repite como máximo cada 3 días por versión.
- **Actualización obligatoria:** pantalla completa que reemplaza la app. Nace apagada.
- Un aviso `critical` no cerrable siempre se muestra; si no trae botón, ponle "Entendido" para que nadie quede atrapado.

## 1.6 Reglas de presentación

Una sola función en la raíz de la app decide qué hoja sale, nunca dos a la vez, y solo cuando la persona ya está dentro (no sobre el login ni la bienvenida). Prioridad:

1. Aviso crítico.
2. Versión nueva.
3. Novedades de la versión (parte 2.5).
4. Aviso normal.

## 1.7 Servidor

Basta con servir un JSON firmado por app; puede ser un archivo estático. La llave privada nunca va en el repositorio ni en la app.

**Cuidado:** el servidor debe firmar exactamente los mismos bytes que reconstruye la app. Distintos lenguajes escriben distinto los decimales y los caracteres especiales, así que haz una prueba con un ejemplo firmado por el servidor y verificado por la app, con acentos incluidos. En AyeKitchen esto todavía no se ha probado contra un servidor real.

## 1.8 Pruebas

- Comparador: iguales, menores, distinto número de partes, texto inválido.
- Planificador: fuera de fecha, versión o idioma; cada frecuencia; cerrado; crítico; límites de cantidad.
- Seguridad: enlace `http`, dominio ajeno, ruta desconocida, texto demasiado largo.
- Firma: válida, alterada, llave desconocida.
- Un modo de depuración con una configuración de ejemplo dentro de la app, para ver las pantallas sin servidor.

## 1.9 Antes de encenderlo

- Configura las llaves públicas **antes** que la dirección del servidor. Sin llaves la firma no se revisa.
- Actualiza el aviso de privacidad.
- Para promociones por push, Apple exige aceptación explícita (regla 4.5.4).

---

# Parte 2. Ajustes

Cinco cosas, independientes entre sí.

## 2.1 Soporte por correo

- Botón "Contactar soporte" que abre un `mailto` con destinatario, asunto y cuerpo ya escritos.
- El cuerpo empieza con "Escribe tu problema arriba de esta línea" y luego el diagnóstico: versión y compilación, versión del sistema, modelo del aparato, idioma y región, tema elegido y efectivo, tamaño de texto, si hay sesión, identificador de cuenta, cuántos registros hay de cada tipo, versión del formato de datos y fecha.
- **Solo números y versiones.** Nunca nombres ni contenido de la persona.
- Codifica el `+` como `%2B`; algunos clientes lo leen como espacio.
- Si no hay app de correo, muestra una alerta con la dirección y un botón "Copiar dirección".

## 2.2 Privacidad

- Fila "Política de privacidad" que abre la página web, con un icono de enlace externo.
- La página debe describir lo que la app hace de verdad. Revísala cada vez que agregues un permiso o mandes un dato nuevo.

## 2.3 Tema

- Selector de tres opciones: Sistema, Claro, Oscuro. Segmentado; como menú cuando la letra es muy grande.
- Se guarda como texto; un valor desconocido cuenta como Sistema.
- Aplícalo **a la ventana completa** (`overrideUserInterfaceStyle`) con una disolución de unos 0.3 s, al arrancar y al cambiar. Aplicarlo vista por vista hace que la hoja de Ajustes y el fondo cambien a destiempo.

## 2.4 Acerca de

Última sección de Ajustes:

- Versión y compilación.
- Fecha de instalación (fecha de creación de la carpeta de documentos).
- Fecha de última actualización (guarda la compilación vista y la fecha en que cambió).
- Estado: "Estás al día", "Hay una versión nueva" con botón "Actualizar", o "No pudimos revisar ahora". Sin la parte 1, omite esta fila.
- "Novedades de esta versión".
- Enlace a tu sitio y derechos reservados.

## 2.5 Hoja de Novedades

- El contenido va en un archivo JSON dentro de la app, así funciona sin internet. Lista de versiones, la más nueva primero; cada una con `version`, `date`, `title`, `showOnUpdate` e `items` (`icon`, `title`, `body`).
- Sale sola una vez al abrir después de actualizar, si la versión instalada tiene entrada y `showOnUpdate` es verdadero.
- En una instalación nueva no sale: se marca como vista sin mostrarla.
- Se marca como vista al presentarla, no al cerrarla.
- Desde "Acerca de" se ve el historial completo.
- Si el archivo falla, la lista queda vacía y no pasa nada.

**Trampa conocida en SwiftUI:** no pongas `.sheet` sobre un `Section` de una lista; se aplica a cada fila y la hoja se abre y se cierra al instante. Ponla en el encabezado o en la lista.

---

# Parte 3. Ayudas

## 3.1 Consejos en contexto (TipKit en iOS)

- Todos los consejos viven en un solo archivo: título, mensaje corto, icono y regla.
- Dos formas: **en línea** (tarjeta dentro de la pantalla) y **globo** (sobre un botón que no se entiende solo).
- Máximo un consejo visible por pantalla.
- **Por condición:** la pantalla prende un parámetro cuando el consejo tiene sentido (por ejemplo, la lista ya tiene elementos).
- **Hasta lograr la acción:** al completar la acción se registra un evento y el consejo deja de salir.
- Cerrado una vez, no vuelve.
- "Volver a ver los consejos" en Ajustes: TipKit solo se puede reiniciar antes de configurarse, así que guarda una marca, reinicia en el siguiente arranque y avísale a la persona.

Cómo escribirlos: antes de programar, haz una tabla con título, mensaje, pantalla y condición de cada uno, y apruébala. Tono directo, sin tecnicismos, con un ejemplo cuando ayude.

## 3.2 Primeros pasos

- Tarjeta en la pantalla principal con 3 o 4 pasos.
- Cada paso se palomea solo mirando los datos reales, no con un botón.
- Tocar un paso lleva a la pantalla correspondiente.
- Se puede cerrar y desaparece al completar todo.
- Se reinicia si la persona borra sus datos.

## 3.3 Pantallas vacías

Cada lista vacía explica para qué sirve y tiene un botón para crear el primer elemento.

## 3.4 Pedir reseña

- Una sola vez en la vida de la instalación.
- Justo después de un momento de éxito (en AyeKitchen: al guardar la primera receta).
- Espera 1.5 segundos a que se cierre la pantalla y usa la petición nativa (`requestReview`).
- Nunca después de un error ni al abrir la app. El sistema decide si de verdad la muestra.

---

# Lista de aceptación

- [ ] Sin dirección de servidor, la app no hace ninguna petición y se ve normal.
- [ ] Sin internet, abre igual de rápido.
- [ ] Una firma alterada o un enlace fuera de la lista no muestra nada.
- [ ] Nunca salen dos hojas a la vez.
- [ ] El correo de soporte no lleva datos personales y hay salida si no hay app de correo.
- [ ] El tema cambia al instante en toda la pantalla, incluidas las hojas.
- [ ] Novedades sale una vez al actualizar y no en una instalación nueva.
- [ ] Cada consejo aparece una vez y se pueden volver a ver.
- [ ] La reseña se pide una sola vez.
- [ ] Todo se lee en modo oscuro y con letra grande.
