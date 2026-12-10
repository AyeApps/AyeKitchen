import Foundation

// MARK: - Sugerencias de ingredientes en inglés (K18)
//
// Solo cambian los nombres con que se reconoce cada ingrediente y el nombre del grupo. La forma de medir y las
// equivalencias salen de la entrada en español, así que un valor se corrige en un solo lugar.
// Igual que la tabla en español, nada de esto se guarda en el archivo ni en el respaldo.

extension IngredientSuggestions {
    /// La tabla en inglés de Estados Unidos, en el mismo orden que `all`. El primer texto de cada entrada es el
    /// nombre principal en español de la entrada de `all` de la que toma los valores. Para agregar un
    /// ingrediente a `all`, agrégalo también aquí.
    static let english: [IngredientSuggestion] = [
        // Harinas y granos
        english("harina de trigo", group: "Flours",
                ["flour", "all-purpose flour", "all purpose flour", "ap flour", "wheat flour", "white flour",
                 "plain flour", "bread flour", "cake flour", "unbleached flour"]),
        english("harina integral", group: "Flours",
                ["whole wheat flour", "whole-wheat flour", "wholemeal flour", "whole grain flour"]),
        english("harina de almendra", group: "Flours",
                ["almond flour", "almond meal", "ground almonds"]),
        english("harina de maíz", group: "Flours",
                ["corn flour", "masa harina", "maseca", "masa flour"]),
        english("fécula de maíz", group: "Flours",
                ["cornstarch", "corn starch", "maizena"]),
        english("avena", group: "Flours",
                ["oats", "oat", "rolled oats", "old-fashioned oats", "old fashioned oats", "quick oats", "oatmeal"]),
        english("pan molido", group: "Flours",
                ["breadcrumbs", "breadcrumb", "bread crumbs", "bread crumb", "panko"]),
        english("arroz", group: "Flours",
                ["rice", "white rice", "long grain rice", "brown rice"]),

        // Azúcares
        english("azúcar", group: "Sugars",
                ["sugar", "white sugar", "granulated sugar", "cane sugar", "caster sugar"]),
        english("azúcar morena", group: "Sugars",
                ["brown sugar", "light brown sugar", "dark brown sugar", "muscovado sugar", "muscovado"]),
        english("azúcar glass", group: "Sugars",
                ["powdered sugar", "confectioners sugar", "confectioners' sugar", "confectioner's sugar",
                 "icing sugar"]),
        english("miel", group: "Sugars",
                ["honey"]),
        english("leche condensada", group: "Sugars",
                ["condensed milk", "sweetened condensed milk", "la lechera"]),
        english("mermelada", group: "Sugars",
                ["jam", "jelly", "preserves", "marmalade", "strawberry jam"]),
        english("cajeta", group: "Sugars",
                ["dulce de leche", "cajeta"]),

        // Lácteos
        english("mantequilla", group: "Dairy",
                ["butter", "unsalted butter", "salted butter", "margarine"]),
        english("queso crema", group: "Dairy",
                ["cream cheese"]),
        english("yogur", group: "Dairy",
                ["yogurt", "yoghurt", "plain yogurt", "greek yogurt"]),
        english("leche evaporada", group: "Dairy",
                ["evaporated milk"]),
        english("queso parmesano", group: "Dairy",
                ["parmesan", "parmesan cheese", "grated parmesan"]),
        english("queso rallado", group: "Dairy",
                ["shredded cheese", "grated cheese", "cheddar", "cheddar cheese", "mozzarella", "mozzarella cheese",
                 "monterey jack", "pepper jack", "chihuahua cheese", "manchego", "manchego cheese", "oaxaca cheese"]),
        english("leche", group: "Dairy",
                ["milk", "whole milk", "skim milk", "2% milk", "low-fat milk", "lowfat milk", "lactose-free milk",
                 "buttermilk"]),
        english("crema", group: "Dairy",
                ["cream", "sour cream", "heavy cream", "heavy whipping cream", "whipping cream", "half and half",
                 "half-and-half", "table cream"]),

        // Huevo
        english("huevo", group: "Eggs",
                ["egg", "large egg", "white egg", "brown egg"]),
        english("clara de huevo", group: "Eggs",
                ["egg white"]),
        english("yema de huevo", group: "Eggs",
                ["egg yolk", "yolk"]),

        // Grasas y aceites
        english("aceite", group: "Oils & fats",
                ["oil", "vegetable oil", "olive oil", "extra virgin olive oil", "canola oil", "sunflower oil",
                 "coconut oil", "corn oil"]),
        english("manteca vegetal", group: "Oils & fats",
                ["shortening", "vegetable shortening", "lard"]),

        // Repostería
        english("cacao en polvo", group: "Baking",
                ["cocoa powder", "cocoa", "unsweetened cocoa", "unsweetened cocoa powder", "cacao", "cacao powder"]),
        english("polvo para hornear", group: "Baking",
                ["baking powder"]),
        english("bicarbonato", group: "Baking",
                ["baking soda", "bicarbonate of soda", "sodium bicarbonate"]),
        english("levadura", group: "Baking",
                ["yeast", "dry yeast", "active dry yeast", "instant yeast"]),
        english("grenetina", group: "Baking",
                ["gelatin", "unflavored gelatin", "powdered gelatin", "gelatin powder"]),
        english("chispas de chocolate", group: "Baking",
                ["chocolate chips", "chocolate chip", "semisweet chocolate chips", "semi-sweet chocolate chips",
                 "milk chocolate chips"]),
        english("coco rallado", group: "Baking",
                ["shredded coconut", "flaked coconut", "coconut flakes", "grated coconut"]),
        english("crema de cacahuate", group: "Baking",
                ["peanut butter", "creamy peanut butter"]),
        english("nutella", group: "Baking",
                ["nutella", "hazelnut spread", "chocolate hazelnut spread"]),
        english("extracto de vainilla", group: "Baking",
                ["vanilla extract", "vanilla", "pure vanilla extract", "vanilla essence"]),

        // Semillas y frutos secos
        english("nuez", group: "Nuts & seeds",
                ["walnut", "pecan", "chopped walnuts", "chopped pecans"]),
        english("pasas", group: "Nuts & seeds",
                ["raisins", "raisin", "golden raisins"]),

        // Especias
        english("sal", group: "Spices",
                ["salt", "table salt", "fine salt", "sea salt", "kosher salt"]),
        english("canela", group: "Spices",
                ["cinnamon", "ground cinnamon"]),
        english("pimienta", group: "Spices",
                ["pepper", "black pepper", "ground pepper", "ground black pepper"]),

        // Frutas y verduras
        english("plátano", group: "Fruits",
                ["banana"]),
        english("manzana", group: "Fruits",
                ["apple", "green apple"]),
        english("limón", group: "Fruits",
                ["lime", "lemon", "key lime"]),
        english("fresa", group: "Fruits",
                ["strawberry", "strawberries"]),
        english("cebolla", group: "Vegetables",
                ["onion", "white onion", "red onion", "yellow onion"]),
        english("jitomate", group: "Vegetables",
                ["tomato", "roma tomato", "plum tomato"]),
        english("papa", group: "Vegetables",
                ["potato", "russet potato"]),
        english("zanahoria", group: "Vegetables",
                ["carrot"]),
        english("ajo", group: "Vegetables",
                ["garlic", "garlic clove", "clove of garlic"]),

        // Carnes
        english("pollo", group: "Meats",
                ["chicken", "chicken breast", "beef", "ground beef", "pork", "ground pork", "ground meat", "ham",
                 "bacon", "sausage"]),
    ].compactMap { $0 }

    /// Entrada en inglés con la forma de medir y las equivalencias de la entrada de `all` cuyo nombre principal
    /// es `spanishName`. Nulo si ya no existe (la prueba de cobertura lo detecta).
    private static func english(_ spanishName: String, group: String, _ names: [String]) -> IngredientSuggestion? {
        guard let base = all.first(where: { $0.names.first == spanishName }) else { return nil }
        return IngredientSuggestion(names, group: group, baseUnit: base.baseUnit, conversions: base.conversions)
    }

    /// El nombre tal cual y con cada palabra en singular según las reglas del inglés
    /// ("eggs", "potatoes", "strawberries", "peaches").
    static func englishPluralVariants(for key: String) -> [String] {
        let words = key.components(separatedBy: " ").filter { !$0.isEmpty }
        guard !words.isEmpty else { return [] }

        // Solo quitar la "s" ("apples", "limes")
        let withoutS = words.map { word -> String in
            guard word.count >= 4, word.hasSuffix("s"), !word.hasSuffix("ss") else { return word }
            return String(word.dropLast())
        }.joined(separator: " ")

        // Terminaciones que cambian más que la "s"
        let withoutEnding = words.map { word -> String in
            guard word.count >= 5 else { return word }
            if word.hasSuffix("ies") {
                return String(word.dropLast(3)) + "y"
            }
            if ["oes", "ches", "shes", "sses", "xes"].contains(where: { word.hasSuffix($0) }) {
                return String(word.dropLast(2))
            }
            return word
        }.joined(separator: " ")

        var variants = [key]
        for variant in [withoutS, withoutEnding] where !variants.contains(variant) {
            variants.append(variant)
        }
        return variants
    }
}
