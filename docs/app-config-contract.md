# Contrato `app-config` (v1)

Lo que la app consume de la consola (`docs/panel/arquitectura-aye-console.md`). Hasta que el servidor exista, la app trae la dirección desactivada y se comporta como si no hubiera mensajes. El mismo formato sirve para todas las apps AyeApps.

## Petición

`GET {base}/v1/apps/{app_id}/config?v=2.2.0&b=12&lang=es`  (`app_id` de Kitchen: `kitchen`)

Sin cabeceras personalizadas ni identificadores. Soporta `If-None-Match` (`ETag`) y responde 304 si no cambió. Tiempo máximo de espera: 5 segundos. Cualquier error o respuesta inválida se ignora.

## Respuesta

```json
{
  "schema": 1,
  "app_id": "kitchen",
  "generated_at": "2026-12-08T18:00:00Z",
  "latest_version": "2.2.0",
  "recommended_version": "2.2.0",
  "minimum_version": "2.0.0",
  "store_url": "https://apps.apple.com/mx/app/ayekitchen-costos-y-pedidos/id6828682144",
  "blocking": {
    "enabled": false,
    "title": { "es": "Actualiza AyeKitchen", "en": "Update AyeKitchen" },
    "body": { "es": "Esta versión ya no es segura. Actualiza para seguir.", "en": "This version is no longer safe. Update to continue." }
  },
  "disabled_features": [],
  "messages": [
    {
      "id": "promo-2026-12-aniversario",
      "type": "promo",
      "title": { "es": "Gracias por usar AyeKitchen", "en": "Thanks for using AyeKitchen" },
      "body": { "es": "Mira lo nuevo de esta versión.", "en": "See what is new in this version." },
      "cta": { "label": { "es": "Ver novedades", "en": "See what is new" }, "kind": "route", "value": "whats-new" },
      "channels": { "card": true, "sheet": false, "push": false },
      "starts_at": "2026-12-08T00:00:00Z",
      "ends_at": "2026-12-31T23:59:59Z",
      "min_app_version": "2.2.0",
      "max_app_version": null,
      "languages": ["es"],
      "priority": 50,
      "dismissible": true,
      "frequency": { "mode": "every_days", "days": 7 }
    }
  ],
  "signature": { "alg": "ed25519", "key_id": "2026-1", "value": "BASE64..." }
}
```

## Reglas

- `kind` del botón: `url` (solo `https` hacia `ayeapps.com` o `apps.apple.com`), `store` (abre `store_url`) o `route` (`whats-new`, `notifications-settings`, `about`).
- `frequency.mode`: `once`, `every_days` (con `days`), `every_launch`.
- `title` y `body` son textos por idioma; si falta el idioma, `es`.
- La app muestra `card` en Inicio y `sheet` como hoja al abrir (máximo una hoja por apertura). `push` lo procesa el servidor; la app lo ignora.
- La app ignora los campos que no conoce y descarta cualquier mensaje con enlaces fuera de la lista blanca o con textos demasiado largos (título 80, cuerpo 400 caracteres).
- `blocking.enabled = true` y versión menor a `minimum_version` → pantalla de actualización obligatoria. Hoy está apagado y la consola lo exige en dos pasos.
- `disabled_features`: lista de banderas que la app respeta (apagar una función). Banderas conocidas hoy: `location`, `backup_upload`, `remote_messages`.
- `signature`: firma Ed25519 del JSON sin ese campo. Si hay llave pública en la app y la firma no verifica, se descarta todo.

## Registro de dispositivo para push (solo con aceptación)

`PUT {base}/v1/apps/{app_id}/devices/{install_id}` con `{ "token": "...", "app_version": "2.2.0", "language": "es", "categories": ["service"] }`. `install_id` es un UUID aleatorio generado en la app, sin relación con la cuenta. `DELETE` al apagar. Desactivado hasta la fase 2.
