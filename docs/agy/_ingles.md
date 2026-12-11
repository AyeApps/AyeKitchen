# Reglas compartidas: AyeKitchen en inglés (versión 2.3.0)

Las usan todos los specs K17, I71 a I77 y K18. Plan general: `docs/i18n/plan-ingles.md`. Rama de trabajo: `ingles-3.0` (main queda para arreglos de la 2.2).

## Reglas que no se rompen

1. El español es el idioma base y la llave de cada traducción es el texto en español tal como está hoy. Ningún texto en español cambia, ni una coma.
2. No se traduce nada que se guarde en datos, viaje por red o se compare: ids, `rawValue` que se persistan, `CodingKeys`, códigos de error (`code`), nombres que escribió la persona, valores por defecto que se guardan (por ejemplo el nombre de negocio "Mi cocina" en `Entities.swift`), claves de `UserDefaults`, ids de notificaciones.
3. La sección "Integridad de los datos" de `GEMINI.md` manda. `FrozenBackupTests` pasa sin tocar ninguna prueba existente.
4. El idioma no cambia la moneda.
5. Los textos de `#Preview`, de código solo DEBUG y de `DesignGallery.swift` no se traducen.

## Cómo hacer traducible un texto

1. Un literal directo en `Text`, `Button`, `Label`, `Section`, `Toggle`, `Picker`, `TextField`, `navigationTitle`, `alert`, `confirmationDialog` y `accessibilityLabel` ya es traducible: se deja como está.
2. Todo texto que viva en una variable, propiedad o función de tipo `String`, o que se pase a un parámetro de tipo `String` (por ejemplo `label` de `KitchenTextField` y `AddToolbarButton`, el texto de `Chip`, `message` de `ErrorStateView`), se envuelve con `String(localized:)`. En KitchenKit siempre con `bundle: .module`.
3. Un operador ternario o un `??` con texto dentro de una vista: cada literal se envuelve con `String(localized:)`.
4. Nunca se arma una frase juntando pedazos. Una frase completa, con interpolaciones para los datos.
5. Plurales: dos frases completas, una para cuando es exactamente 1 y otra para el resto. No se agrega "s" a mano.
6. Un `enum` cuyo `rawValue` se muestra en pantalla recibe una propiedad `title` traducible; el `rawValue` no cambia.
7. Fechas, números y dinero usan el locale central (`KitchenLocale`, bloque K17). Queda prohibido escribir `es_MX` de nuevo. La lectura de números con `en_US_POSIX` no se toca.
8. Unidades: para mostrar se usan las propiedades de presentación del bloque K17, nunca `baseUnit.rawValue`, `unit.name` ni `unit.abbreviation` directos.

## Glosario (español → inglés de Estados Unidos)

ingrediente → ingredient · marca → brand · receta → recipe · pedido → order · cliente → customer · abono → payment · anticipo → deposit · merma → waste · a granel → bulk · mayoreo → wholesale · paquete → package · pieza → piece (pc) · tienda → store · puesto → market stall · costeo → costing · te cuesta → it costs you · te sugerimos cobrar → suggested price · tu precio → your price · tanda → batch · porción → serving · rinde → yields · compré → I bought · contar / conteo → count · ajustes (de inventario) → adjustments · Ajustes (pantalla) → Settings · lista de compras → shopping list · respaldo → backup · ganancia → profit · gasto → expense · equivalencia → conversion · taza → cup · cucharada → tablespoon (tbsp) · cucharadita → teaspoon (tsp) · docena → dozen

Tono en inglés: cercano, en segunda persona, palabras de cocina, sin emojis. Igual que en español, nunca "cake" como ejemplo genérico del negocio.
