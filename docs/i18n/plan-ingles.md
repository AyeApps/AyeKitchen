# AyeKitchen en inglés: plan

Escrito el 2026-12-10. Va después de publicar la 2.2.0. Hoy la app solo tiene español (`developmentRegion = es`, sin archivos de traducción).

## Tamaño (conteo aproximado por búsqueda de texto)

- 145 archivos Swift en la app y 32 en KitchenKit.
- Unas 940 cadenas puestas directamente en vistas (`Text`, `Button`, etc.).
- Unas 1,500 cadenas con pinta de texto en la app y 410 en KitchenKit (incluye algunas que no son visibles).
- 28 plurales armados a mano.
- Formatos con `es_MX` fijo: fechas, dinero y cantidades en Inicio, Catálogo, Finanzas, Ajustes y la gráfica.
- Unas 219 líneas de pruebas comparan texto en español.

## Reglas

1. El español sigue siendo el idioma base; ninguna pantalla en español cambia.
2. Los datos guardados no se traducen ni se reescriben. El formato de respaldo no cambia.
3. El idioma no decide la moneda: la moneda sigue siendo la del negocio, aunque la app esté en inglés.
4. La lectura de números con `en_US_POSIX` es de formato interno y no se toca.
5. No se publica el inglés a medias: se activa cuando todo esté traducido.

## Fases

1. **Base.** Catálogo de textos (`Localizable.xcstrings`) en la app y en KitchenKit (`defaultLocalization: "es"`). Un solo lugar que dé el idioma y región para formatos, en lugar de cada `es_MX` fijo. Revisar qué textos en español se guardan en datos o se usan para comparar.
2. **KitchenKit.** Textos de reglas, errores, recordatorios y plurales. Las pruebas existentes siguen pasando en español sin editarse.
3. **Pantallas**, en bloques paralelos con archivos separados: Catálogo e inventario; Recetas; Pedidos y clientes; Inicio, Finanzas y Ajustes. Incluye los textos que se arman en variables `String`, que Xcode no extrae solo.
4. **Resto.** Consejos (`KitchenTips.swift`), `WhatsNew.json`, notificaciones, permisos de cámara y ubicación, sugerencias de ingredientes.
5. **Glosario y revisión.** Fijar términos antes de traducir (merma, puesto, a granel, abono, mayoreo, costeo) y recorrer la app en inglés en el iPhone.
6. **Publicación.** Ficha en inglés, capturas, política de privacidad y soporte en la web.

## Por decidir

- Mercado: ¿inglés de Estados Unidos? Afecta unidades (oz, lb, cups) y ejemplos. Las unidades imperiales serían una función aparte, no parte de la traducción.
- Sugerencias de ingredientes: traducir la lista actual o hacer una propia en inglés.

## Versión 2.3.0: bloques

Specs en `docs/agy/2026-12-10/`, reglas y glosario en `docs/agy/_ingles.md`. Rama `ingles-3.0`.

1. K17, base en KitchenKit.
2. I71, base en la app (formatos y unidades).
3. En paralelo: I72 catálogo y compras, I73 recetas, I74 pedidos y clientes, I75 inicio y ajustes, K18 sugerencias en inglés.
4. I76, consejos, novedades y avisos.
5. Claude compila y exporta la lista de textos a `docs/i18n/llaves.md`.
6. I77, traducción y versión 2.3.0.
7. Recorrido en iPhone en inglés y en español; ficha y capturas.

Se asume inglés de Estados Unidos, sin unidades nuevas. La moneda hoy es fija en MXN (solo lectura en Ajustes): en inglés se verá como "MX$". Poder elegir moneda queda por decidir.
