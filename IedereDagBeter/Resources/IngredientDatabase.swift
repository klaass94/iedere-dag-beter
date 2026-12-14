import Foundation

struct Nutrients: Hashable, Codable {
    var kcal: Double = 0
    var protein: Double = 0
    var carbs: Double = 0
    var fat: Double = 0
    var fiber: Double = 0

    static let zero = Nutrients()

    static func + (lhs: Nutrients, rhs: Nutrients) -> Nutrients {
        Nutrients(kcal: lhs.kcal + rhs.kcal, protein: lhs.protein + rhs.protein,
                  carbs: lhs.carbs + rhs.carbs, fat: lhs.fat + rhs.fat, fiber: lhs.fiber + rhs.fiber)
    }

    static func * (lhs: Nutrients, factor: Double) -> Nutrients {
        Nutrients(kcal: lhs.kcal * factor, protein: lhs.protein * factor,
                  carbs: lhs.carbs * factor, fat: lhs.fat * factor, fiber: lhs.fiber * factor)
    }
}

struct Ingredient: Identifiable, Hashable {
    let id: String
    let name: String
    let category: ShoppingCategory
    let kind: FoodKind
    let allergens: Set<Allergen>
    /// Indicatieve voedingswaarde per 100 g (of 100 ml bij vloeistoffen).
    let per100: Nutrients
    let isLiquid: Bool
    /// Gewicht van één stuk/snee/teentje, als het product per stuk gekocht of gebruikt wordt.
    let pieceGrams: Double?
    let pieceName: String?
    /// Gangbare verpakkingsgrootte (g of ml), om de boodschappenlijst praktisch te maken.
    let packageGrams: Double?
    /// Voorraadkastproduct (olie, kruiden) dat je meestal al in huis hebt.
    let isStaple: Bool

    var unit: String { isLiquid ? "ml" : "g" }
}

/// Lokale voedingsmiddelentabel.
///
/// BRON EN BETROUWBAARHEID: de waarden zijn afgeronde, indicatieve gemiddelden per 100 g voor
/// gangbare (onbereide) producten, gebaseerd op algemeen gepubliceerde waarden zoals die in de
/// Nederlandse NEVO-tabel (RIVM) en op productetiketten voorkomen. Merken verschillen; de app toont
/// alle hiervan afgeleide receptwaarden daarom expliciet als *schatting*. Controleer of verfijn een
/// waarde via https://nevo-online.rivm.nl wanneer exactheid belangrijk is. Waarden aanpassen kan hier
/// centraal; alle recepten herberekenen automatisch.
enum IngredientDatabase {
    static let sourceNote = "Voedingswaarden zijn schattingen, berekend uit indicatieve gemiddelde productwaarden per 100 g (afgerond, gebaseerd op NEVO-/etiketwaarden). Merken kunnen afwijken."

    // swiftlint:disable function_parameter_count
    private static func i(_ id: String, _ name: String, _ category: ShoppingCategory, _ kind: FoodKind,
                          _ allergens: Set<Allergen>, _ kcal: Double, _ protein: Double, _ carbs: Double,
                          _ fat: Double, _ fiber: Double, liquid: Bool = false, piece: Double? = nil,
                          pieceName: String? = nil, pack: Double? = nil, staple: Bool = false) -> Ingredient {
        Ingredient(id: id, name: name, category: category, kind: kind, allergens: allergens,
                   per100: Nutrients(kcal: kcal, protein: protein, carbs: carbs, fat: fat, fiber: fiber),
                   isLiquid: liquid, pieceGrams: piece, pieceName: pieceName, packageGrams: pack, isStaple: staple)
    }

    static let all: [Ingredient] = [
        // Brood, granen, rijst en pasta
        i("havermout", "Havermout", .rijstPasta, .plantaardig, [.gluten], 370, 13, 59, 7, 10, pack: 500),
        i("muesli", "Muesli zonder toegevoegde suiker", .rijstPasta, .plantaardig, [.gluten, .noten], 360, 10, 60, 6, 9, pack: 750),
        i("volkorenbrood", "Volkorenbrood", .brood, .plantaardig, [.gluten], 220, 10, 37, 3, 7, piece: 35, pieceName: "snee", pack: 800),
        i("roggebrood", "Roggebrood", .brood, .plantaardig, [.gluten], 200, 6, 37, 1.2, 8, piece: 50, pieceName: "snee", pack: 400),
        i("knackebrod", "Volkoren knäckebröd", .brood, .plantaardig, [.gluten], 350, 9, 65, 2, 15, piece: 10, pieceName: "stuk", pack: 250),
        i("volkorenwrap", "Volkoren wraps", .brood, .plantaardig, [.gluten], 300, 9, 48, 7, 6, piece: 60, pieceName: "wrap", pack: 360),
        i("pitabroodje", "Volkoren pitabroodjes", .brood, .plantaardig, [.gluten], 250, 9, 48, 1.5, 6, piece: 70, pieceName: "broodje", pack: 420),
        i("volkorenpasta", "Volkoren pasta", .rijstPasta, .plantaardig, [.gluten], 350, 13, 65, 2.5, 8, pack: 500),
        i("lasagnebladen", "Volkoren lasagnebladen", .rijstPasta, .plantaardig, [.gluten], 350, 13, 65, 2.5, 8, pack: 500),
        i("volkorennoedels", "Volkoren noedels", .rijstPasta, .plantaardig, [.gluten], 350, 12, 66, 2, 7, pack: 250),
        i("zilvervliesrijst", "Zilvervliesrijst", .rijstPasta, .plantaardig, [], 355, 8, 74, 2.8, 3.5, pack: 1000),
        i("couscous", "Volkoren couscous", .rijstPasta, .plantaardig, [.gluten], 350, 12, 67, 2, 7, pack: 500),
        i("quinoa", "Quinoa", .rijstPasta, .plantaardig, [], 370, 14, 64, 6, 7, pack: 400),
        i("aardappel", "Aardappelen (vastkokend)", .groente, .plantaardig, [], 83, 2, 17.5, 0.1, 1.5, pack: 1500),
        i("zoeteaardappel", "Zoete aardappel", .groente, .plantaardig, [], 86, 1.6, 20, 0.1, 3, piece: 300, pieceName: "stuk"),

        // Zuivel en eieren
        i("kwark", "Magere kwark", .zuivel, .zuivel, [.melk, .lactose], 57, 9.4, 3.9, 0.2, 0, pack: 500),
        i("yoghurt", "Magere yoghurt", .zuivel, .zuivel, [.melk, .lactose], 38, 4.2, 4.5, 0.1, 0, liquid: true, pack: 1000),
        i("skyr", "Skyr naturel", .zuivel, .zuivel, [.melk, .lactose], 63, 11, 4, 0.2, 0, pack: 450),
        i("melk", "Halfvolle melk", .zuivel, .zuivel, [.melk, .lactose], 46, 3.5, 4.7, 1.5, 0, liquid: true, pack: 1000),
        i("kaas30", "Kaas 30+ (geraspt of plakken)", .zuivel, .zuivel, [.melk], 275, 30, 0, 17, 0, pack: 200),
        i("huttenkase", "Hüttenkäse", .zuivel, .zuivel, [.melk, .lactose], 98, 11, 3.4, 4.3, 0, pack: 200),
        i("feta", "Feta", .zuivel, .zuivel, [.melk], 265, 14, 1, 22, 0, pack: 200),
        i("mozzarella", "Mozzarella light", .zuivel, .zuivel, [.melk, .lactose], 165, 19, 1, 9, 0, pack: 125),
        i("parmezaan", "Parmezaanse kaas", .zuivel, .zuivel, [.melk], 390, 33, 0, 28, 0, pack: 100),
        i("sojadrink", "Sojadrink ongezoet", .zuivel, .plantaardig, [.soja], 33, 3, 0.2, 1.8, 0.5, liquid: true, pack: 1000),
        i("sojayoghurt", "Sojayoghurt naturel ongezoet", .zuivel, .plantaardig, [.soja], 45, 4, 2, 2.3, 1, pack: 500),
        i("ei", "Eieren", .zuivel, .ei, [.ei], 140, 12.5, 0.5, 10, 0, piece: 55, pieceName: "ei", pack: 330),

        // Vlees en vis
        i("kipfilet", "Kipfilet", .vleesVis, .kip, [], 108, 23, 0, 1.5, 0),
        i("kipdij", "Kipdijfilet", .vleesVis, .kip, [], 150, 18, 0, 8.5, 0),
        i("kipbeleg", "Kipfilet (vleeswaren)", .vleesVis, .kip, [], 105, 21, 1.5, 1.5, 0, pack: 100),
        i("kalkoenfilet", "Kalkoenfilet", .vleesVis, .kip, [], 105, 24, 0, 1, 0),
        i("rundergehakt", "Mager rundergehakt", .vleesVis, .rund, [], 170, 20, 0, 10, 0),
        i("biefstuk", "Biefstuk", .vleesVis, .rund, [], 125, 22, 0, 4, 0),
        i("zalm", "Zalmfilet", .vleesVis, .vis, [.vis], 200, 20, 0, 13, 0),
        i("kabeljauw", "Kabeljauwfilet", .vleesVis, .vis, [.vis], 77, 17.8, 0, 0.7, 0),
        i("tonijn", "Tonijn in water (uitgelekt)", .vleesVis, .vis, [.vis], 110, 25, 0, 1, 0, pack: 112),
        i("garnalen", "Gepelde garnalen", .vleesVis, .schaaldier, [.schaaldieren], 80, 18, 0, 1, 0),
        i("makreel", "Gerookte makreel", .vleesVis, .vis, [.vis], 300, 19, 0, 25, 0),
        i("gerooktezalm", "Gerookte zalm", .vleesVis, .vis, [.vis], 185, 22, 0, 11, 0, pack: 100),

        // Vegetarische eiwitbronnen
        i("tofu", "Tofu naturel", .vegetarisch, .plantaardig, [.soja], 120, 13, 1, 7, 1, pack: 375),
        i("tempeh", "Tempeh", .vegetarisch, .plantaardig, [.soja], 195, 19, 9, 11, 5, pack: 200),
        i("kikkererwten", "Kikkererwten (blik, uitgelekt)", .vegetarisch, .plantaardig, [], 120, 7, 16, 2.6, 6, pack: 240),
        i("zwartebonen", "Zwarte bonen (blik, uitgelekt)", .vegetarisch, .plantaardig, [], 105, 7, 14, 0.5, 7, pack: 240),
        i("kidneybonen", "Kidneybonen (blik, uitgelekt)", .vegetarisch, .plantaardig, [], 100, 7, 13, 0.5, 6.5, pack: 240),
        i("linzen", "Linzen (blik, uitgelekt)", .vegetarisch, .plantaardig, [], 100, 8, 13, 0.5, 5, pack: 240),
        i("rodelinzen", "Rode linzen (gedroogd)", .vegetarisch, .plantaardig, [], 340, 24, 50, 1.5, 11, pack: 400),
        i("edamame", "Edamame boontjes", .diepvries, .plantaardig, [.soja], 120, 11, 7, 5, 5, pack: 400),

        // Groente
        i("broccoli", "Broccoli", .groente, .plantaardig, [], 33, 3, 3, 0.4, 3, pack: 500),
        i("sperziebonen", "Sperziebonen", .groente, .plantaardig, [], 30, 2, 4.5, 0.2, 3, pack: 400),
        i("spinazie", "Spinazie", .groente, .plantaardig, [], 23, 2.9, 1.4, 0.4, 2.2, pack: 300),
        i("paprika", "Paprika", .groente, .plantaardig, [], 31, 1, 6, 0.3, 2, piece: 150, pieceName: "paprika"),
        i("tomaat", "Tomaten", .groente, .plantaardig, [], 20, 0.9, 3, 0.2, 1.2, piece: 100, pieceName: "tomaat"),
        i("cherrytomaat", "Cherrytomaten", .groente, .plantaardig, [], 25, 1, 4, 0.3, 1.5, pack: 250),
        i("komkommer", "Komkommer", .groente, .plantaardig, [], 13, 0.6, 2, 0.1, 0.6, piece: 350, pieceName: "komkommer"),
        i("wortel", "Winterpeen / wortelen", .groente, .plantaardig, [], 35, 0.7, 7, 0.2, 2.8, pack: 1000),
        i("ui", "Uien", .groente, .plantaardig, [], 35, 1.2, 7, 0.1, 1.7, piece: 100, pieceName: "ui"),
        i("rodeui", "Rode uien", .groente, .plantaardig, [], 35, 1.2, 7, 0.1, 1.7, piece: 100, pieceName: "ui"),
        i("knoflook", "Knoflook", .groente, .plantaardig, [], 140, 6, 28, 0.5, 2, piece: 4, pieceName: "teentje", staple: true),
        i("courgette", "Courgette", .groente, .plantaardig, [], 17, 1.2, 2.2, 0.3, 1.1, piece: 300, pieceName: "courgette"),
        i("champignons", "Champignons", .groente, .plantaardig, [], 22, 3, 0.5, 0.3, 1.5, pack: 250),
        i("bloemkool", "Bloemkool", .groente, .plantaardig, [], 25, 2, 3, 0.3, 2.4, piece: 600, pieceName: "bloemkool"),
        i("prei", "Prei", .groente, .plantaardig, [], 30, 1.5, 5, 0.3, 2, piece: 200, pieceName: "stuk"),
        i("andijvie", "Andijvie (gesneden)", .groente, .plantaardig, [], 15, 1.4, 1, 0.2, 2, pack: 400),
        i("boerenkool", "Boerenkool (gesneden)", .groente, .plantaardig, [], 37, 3.5, 3, 0.6, 3.5, pack: 400),
        i("zuurkool", "Zuurkool", .groente, .plantaardig, [], 20, 1.1, 1.5, 0.3, 2.5, pack: 520),
        i("sla", "Sla (ijsberg/gemengd)", .groente, .plantaardig, [], 14, 0.9, 2, 0.2, 1.2, pack: 200),
        i("rucola", "Rucola", .groente, .plantaardig, [], 25, 2.6, 2, 0.7, 1.6, pack: 75),
        i("spitskool", "Spitskool", .groente, .plantaardig, [], 25, 1.3, 4, 0.2, 2.5, piece: 500, pieceName: "spitskool"),
        i("mais", "Maïs (blik, uitgelekt)", .groente, .plantaardig, [], 85, 2.6, 15, 1.2, 2.5, pack: 285),
        i("wokgroenten", "Wokgroenten (mix)", .groente, .plantaardig, [], 30, 1.8, 4, 0.3, 2.2, pack: 400),
        i("rodebiet", "Rode bieten (gekookt)", .groente, .plantaardig, [], 45, 1.5, 8, 0.1, 2.5, pack: 500),
        i("avocado", "Avocado", .groente, .plantaardig, [], 200, 2, 2, 20, 6.7, piece: 140, pieceName: "avocado"),
        i("pompoen", "Pompoen (blokjes)", .groente, .plantaardig, [], 26, 1, 5, 0.1, 1.5, pack: 400),
        i("tomatenblokjes", "Tomatenblokjes (blik/pak)", .groente, .plantaardig, [], 22, 1.2, 3.5, 0.2, 1, pack: 400),
        i("bouillon", "Groentebouillon (bereid)", .overig, .plantaardig, [.selderij], 5, 0.2, 0.5, 0.2, 0, liquid: true, staple: true),
        i("citroen", "Citroen", .fruit, .plantaardig, [], 29, 1.1, 3, 0.3, 2.8, piece: 100, pieceName: "citroen"),

        // Fruit
        i("banaan", "Bananen", .fruit, .plantaardig, [], 92, 1.1, 20, 0.3, 2.4, piece: 100, pieceName: "banaan"),
        i("appel", "Appels", .fruit, .plantaardig, [], 54, 0.3, 12, 0.2, 2.2, piece: 150, pieceName: "appel"),
        i("peer", "Peren", .fruit, .plantaardig, [], 55, 0.4, 12, 0.1, 3, piece: 160, pieceName: "peer"),
        i("mandarijn", "Mandarijnen", .fruit, .plantaardig, [], 45, 0.8, 9.5, 0.2, 1.6, piece: 60, pieceName: "mandarijn"),
        i("aardbeien", "Aardbeien", .fruit, .plantaardig, [], 32, 0.7, 6, 0.3, 1.8, pack: 400),
        i("blauwebessen", "Blauwe bessen", .fruit, .plantaardig, [], 57, 0.7, 12, 0.3, 2.4, pack: 125),
        i("frambozen", "Frambozen", .fruit, .plantaardig, [], 45, 1.2, 6, 0.6, 6, pack: 125),
        i("bosvruchten", "Bosvruchten (diepvries)", .diepvries, .plantaardig, [], 45, 0.8, 8, 0.4, 4, pack: 300),
        i("kiwi", "Kiwi's", .fruit, .plantaardig, [], 61, 1.1, 12, 0.5, 2.5, piece: 75, pieceName: "kiwi"),
        i("mango", "Mango", .fruit, .plantaardig, [], 60, 0.8, 14, 0.4, 1.6, piece: 300, pieceName: "mango"),
        i("druiven", "Druiven", .fruit, .plantaardig, [], 70, 0.7, 16, 0.2, 0.9, pack: 500),

        // Overig
        i("olijfolie", "Olijfolie", .overig, .plantaardig, [], 884, 0, 0, 100, 0, staple: true),
        i("kokosmelk", "Kokosmelk light", .overig, .plantaardig, [], 70, 0.7, 2, 7, 0, liquid: true, pack: 400),
        i("sojasaus", "Sojasaus (minder zout)", .overig, .plantaardig, [.soja, .gluten], 60, 8, 6, 0, 0, liquid: true, staple: true),
        i("pesto", "Groene pesto", .overig, .zuivel, [.melk, .noten], 470, 5, 5, 47, 2, pack: 190),
        i("hummus", "Hummus", .overig, .plantaardig, [.sesam], 290, 7, 12, 23, 5, pack: 200),
        i("pindakaas", "Pindakaas (100% pinda)", .overig, .plantaardig, [.pinda], 615, 25, 12, 50, 8, pack: 350, staple: true),
        i("noten", "Ongezouten notenmix", .overig, .plantaardig, [.noten], 610, 20, 10, 53, 8, pack: 200),
        i("amandelen", "Ongezouten amandelen", .overig, .plantaardig, [.noten], 600, 21, 7, 51, 12, pack: 200),
        i("walnoten", "Walnoten", .overig, .plantaardig, [.noten], 690, 15, 7, 65, 6, pack: 150),
        i("chiazaad", "Chiazaad", .overig, .plantaardig, [], 490, 17, 8, 31, 34, pack: 200, staple: true),
        i("lijnzaad", "Lijnzaad (gebroken)", .overig, .plantaardig, [], 520, 18, 2, 42, 27, pack: 250, staple: true),
        i("mosterd", "Mosterd", .overig, .plantaardig, [.mosterd], 70, 4, 4, 4, 3, staple: true),

        // Kruiden
        i("kaneel", "Kaneel", .kruiden, .plantaardig, [], 250, 4, 80, 1.2, 53, staple: true),
        i("kerrie", "Kerriepoeder", .kruiden, .plantaardig, [], 325, 14, 55, 14, 33, staple: true),
        i("paprikapoeder", "Paprikapoeder", .kruiden, .plantaardig, [], 290, 14, 54, 13, 35, staple: true),
        i("italiaansekruiden", "Italiaanse kruiden", .kruiden, .plantaardig, [], 270, 10, 40, 5, 35, staple: true),
    ]
    // swiftlint:enable function_parameter_count

    private static let byID: [String: Ingredient] = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })

    static func ingredient(id: String) -> Ingredient? { byID[id] }

    /// Ingrediënten die je als "lust ik niet" kunt kiezen (zonder voorraadkastproducten).
    static var selectableForDislikes: [Ingredient] {
        all.filter { !$0.isStaple }.sorted { $0.name < $1.name }
    }
}
