# AyeApps Console: arquitectura del panel de avisos y configuración remota

Diseño de Claude, 2026-12-08, a partir de las decisiones del usuario: AyeKitchen es la primera app; el panel debe servir para esta y para las demás apps AyeApps; opción B (panel propio, no un JSON editado a mano); por ahora **no hay bloqueo**, pero la capacidad existe como interruptor de emergencia (vulnerabilidades); cada aviso decide dónde sale (solo push, solo tarjeta, o todos). **Este documento solo diseña el panel. Lo que se construye ahora es la app.** El contrato que la app ya habla está en `docs/app-config-contract.md`.

## 1. Principios

1. **La app es local primero y nunca depende del panel.** Sin red, sin respuesta o con una respuesta inválida, la app funciona igual y no muestra nada.
2. **Una consola para todas las apps.** Todo cuelga de un `app_id` (`kitchen`, `finance`, `tasks`…). Agregar una app es agregar un registro, no escribir otro panel.
3. **Privacidad por diseño.** La app pide por `app_id`, versión e idioma. Nunca manda cuenta, correo ni datos del negocio. El servidor decide qué mensajes aplican (la segmentación no se descarga).
4. **Consentimiento primero.** Notificaciones de pedidos = locales, sin servidor. Push remoto de servicio = opcional. Promociones = solo con aceptación explícita (regla de App Store 4.5.4), apagadas por defecto.
5. **Bloquear es excepcional.** Existe, está apagado, requiere dos pasos para encenderse y queda en el registro de auditoría.

## 2. Piezas

| Pieza | Qué hace | Quién la usa |
|---|---|---|
| **Console web** (`console.ayeapps.com`) | Panel de administración: apps, versiones, mensajes, campañas, dispositivos (conteos), auditoría | Solo tú y editores |
| **API pública** (`config.ayeapps.com`) | Entrega la configuración y los mensajes de una app; recibe el registro de tokens de push (solo con aceptación) | Las apps |
| **Worker de push** | Toma campañas programadas, elige dispositivos y envía por APNs (HTTP/2, llave `.p8`) | Interno |
| **MongoDB** | Datos de la consola | Interno |
| **aye-auth (existente)** | Inicio de sesión de administradores con roles y segundo factor | Console |

Stack propuesto (coincide con tus otras apps): backend **FastAPI**, frontend **Next.js**, **MongoDB**, todo en `docker-compose` detrás de **Caddy**, repo propio `aye-console`. La API pública y la consola se despliegan como servicios separados para que un problema de la consola no tumbe la configuración de las apps, y viceversa.

## 3. Modelo de datos (colecciones)

- `apps`: `app_id`, nombre, `bundle_id`, plataformas, `store_url` (App Store), `apns` (id de la llave, equipo; la llave vive en secretos, no en la base).
- `app_configs`: por `app_id`: `latest_version`, `recommended_version`, `minimum_version`, `blocking` (`enabled`, título y texto por idioma, `armed_by`, `armed_at`), `disabled_features` (lista de banderas para apagar funciones por vulnerabilidad: por ejemplo `location`, `backup_upload`), `updated_by`, `updated_at`.
- `messages`: ver §4. Estados: borrador, programado, activo, pausado, terminado.
- `devices` (solo con aceptación de push): `install_id` aleatorio (no es el id de la cuenta), `app_id`, `token`, `app_version`, `language`, `categories` (`service`, `marketing`), `opted_in_at`, `last_seen_at`. Sin correo, sin cuenta. Se borra al apagar la categoría o tras 12 meses sin verse; se elimina el token cuando APNs responde que ya no es válido.
- `deliveries`: contadores agregados por mensaje (enviados, entregados, fallidos). Sin registro por persona.
- `audit_log`: quién cambió qué y cuándo (mensajes, versiones, bloqueo, banderas).
- `signing_keys`: llaves de firma de la configuración (ver §7).

## 4. El mensaje

Campos: `id`, `app_id`, `type`, `title` y `body` por idioma (es, en), `cta` (etiqueta y destino: enlace permitido, "App Store" o una ruta interna de la app), `starts_at`, `ends_at`, `min_app_version`, `max_app_version`, `languages`, `priority`, `dismissible`, `frequency` (una vez, cada N días, cada apertura) y **`channels`: `card`, `sheet`, `push`** (cualquier combinación). Si incluye `push`, además `push_category` (`service` o `marketing`) y `push_at`.

**Preajustes por tipo** (la consola los propone al elegir el tipo; cada mensaje los puede cambiar):

| Tipo | Tarjeta en Inicio | Hoja al abrir | Push | Categoría | Se puede cerrar | Frecuencia |
|---|---|---|---|---|---|---|
| Informativo | sí | no | no | n/a | sí | una vez |
| Promoción / campaña | sí | no | no (se enciende por mensaje) | marketing | sí | cada 7 días |
| Actualización disponible | sí | sí (si es muy recomendada) | no | service | sí | cada 3 días |
| Mantenimiento | sí | sí | opcional | service | sí | cada apertura mientras dure |
| Crítico (seguridad) | sí | sí | sí | service | no, hasta actualizar | cada apertura |

Reglas del servidor: un mensaje con `push` y categoría `marketing` solo sale a dispositivos con esa categoría aceptada; la tarjeta y la hoja nunca requieren permiso de notificaciones.

## 5. API pública (la app la usa tal cual está en `docs/app-config-contract.md`)

- `GET /v1/apps/{app_id}/config?v={versión}&b={build}&lang={es|en}` → configuración de versiones, interruptores y la lista de mensajes que **ya aplican** a esa versión e idioma, firmada. Soporta `ETag` (304). Cacheable cinco minutos por Caddy. Sin identificadores del usuario.
- `PUT /v1/apps/{app_id}/devices/{install_id}` → registra o actualiza el token de push con `token`, `app_version`, `language` y `categories`. Solo se llama si la persona aceptó alguna categoría.
- `DELETE /v1/apps/{app_id}/devices/{install_id}` → baja del dispositivo (al apagar el interruptor).
- Límite de peticiones por dirección, tamaños máximos y respuestas sin cuerpo en errores.

## 6. Flujos

1. **Abrir la app.** Pide `config` (con `ETag`). Si responde 200 y la firma es válida, guarda copia local. Decide qué mostrar con la copia más reciente: aviso de actualización, tarjetas, hoja, novedades. Si falla, usa la copia anterior o nada.
2. **Campaña con push.** La consola crea el mensaje (canales y fecha) → el worker, a la hora, elige dispositivos activos de esa app con la categoría aceptada y versión e idioma que aplican → envía por APNs → registra contadores → retira tokens inválidos. La misma campaña, si tiene `card`, ya aparece en la configuración como tarjeta.
3. **Actualización disponible.** Subes la versión recomendada en la consola cuando Apple libera la nueva. Las apps con versión menor ven el aviso. (Respaldo en la app: consulta de iTunes si no hay configuración.)
4. **Interruptor de emergencia.** En la consola, en dos pasos y con confirmación: encender `blocking` con mensaje y `minimum_version`, o apagar banderas de funciones (`disabled_features`). Queda en auditoría. La app lo aplica en la próxima apertura. Apagarlo es un solo paso.
5. **Notificaciones de pedidos y recordatorios.** Se programan en el teléfono con los datos locales; no pasan por la consola (ver §8).

## 7. Seguridad

- **Configuración firmada** con Ed25519: la consola firma el JSON; la app trae embebida la llave pública y descarta lo que no verifique. Dos llaves públicas a la vez para poder rotar. Así, aunque alguien tomara el dominio, no podría mostrar mensajes ni bloquear.
- **Lista blanca de destinos** en la app: solo `https` hacia `ayeapps.com` y `apps.apple.com`; solo texto plano; tamaños máximos.
- **Consola:** acceso por aye-auth con segundo factor, roles (`admin`, `editor`; solo `admin` puede tocar bloqueo, banderas y versiones), registro de auditoría, sin acceso público a la base, llave APNs en secretos.
- **Limitación de peticiones** y caché en Caddy; la API pública no tiene escritura salvo el registro de tokens.
- **Retención mínima:** tokens solo mientras haya aceptación; contadores agregados; sin IPs guardadas.

## 8. Notificaciones: locales y remotas

| | Locales (pedidos y recordatorios) | Remotas (consola) |
|---|---|---|
| Quién las dispara | El teléfono, con los datos del negocio | El worker de la consola |
| Servidor | No | Sí (APNs) |
| Datos que salen del teléfono | Ninguno | Token, id aleatorio, versión, idioma |
| Permiso | Notificaciones de iOS | Notificaciones de iOS + categoría aceptada en Ajustes |
| Contenido | Entregas del día, faltantes para un pedido, ingredientes bajo el mínimo | Avisos de servicio (actualización, seguridad) y, solo si la aceptas, novedades y promociones |

Interruptores en Ajustes > Notificaciones: Entregas de pedidos, Faltantes de ingredientes, Ingredientes bajo el mínimo, Avisos de AyeApps (servicio, activado al dar permiso), Novedades y promociones (apagado por defecto, con texto de consentimiento).

## 9. Cómo se conecta la app

Módulos en la app: `AppConfigService` (descarga, `ETag`, copia local, verificación de firma, URL base configurable y desactivada hasta que exista el servidor), `MessageStore` (qué se vio o se cerró, frecuencia), tarjeta y hoja de avisos, aviso de actualización, pantalla de bloqueo (apagada), `NotificationService` (locales), `PushRegistration` (envía el token a la API solo con aceptación; desactivado hasta que exista el servidor y la capacidad de push). Las pruebas de lógica (versiones, elegibilidad, planificación de recordatorios) viven en KitchenKit.

## 10. Fases

0. **La app** (en curso): Acerca de, novedades, recordatorios locales, cliente de configuración y avisos con el contrato, avisos de privacidad.
1. **Consola mínima**: apps, versiones, mensajes con canales, firma y auditoría; API pública. Sin push.
2. **Push**: llave APNs, registro de dispositivos, worker, categorías y consentimiento.
3. **Segunda app** (Finance, Tasks…): registrar `app_id` y reutilizar el cliente.
4. **Métricas agregadas** (opcional): vistas y toques por mensaje, sin identificar personas.

## 11. Decisiones abiertas

- Dominios: `console.ayeapps.com` y `config.ayeapps.com` (propuestos).
- Dónde se hospeda (mismo servidor de tus otras apps o uno aparte).
- Quién más tendrá acceso (roles).
- Si habrá otros idiomas además de es y en.
