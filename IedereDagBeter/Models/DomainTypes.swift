import Foundation

enum Sex: String, CaseIterable, Codable, Identifiable {
    case man, vrouw, anders
    var id: String { rawValue }
    var label: String {
        switch self {
        case .man: "Man"
        case .vrouw: "Vrouw"
        case .anders: "Anders / zeg ik liever niet"
        }
    }
}

enum WorkType: String, CaseIterable, Codable, Identifiable {
    case zittend, staand, lichamelijk
    var id: String { rawValue }
    var label: String {
        switch self {
        case .zittend: "Vooral zittend"
        case .staand: "Veel staan en lopen"
        case .lichamelijk: "Lichamelijk zwaar"
        }
    }
}

enum ActivityLevel: String, CaseIterable, Codable, Identifiable {
    case weinig, licht, gemiddeld, actief
    var id: String { rawValue }
    var label: String {
        switch self {
        case .weinig: "Weinig beweging"
        case .licht: "Licht actief"
        case .gemiddeld: "Gemiddeld actief"
        case .actief: "Actief"
        }
    }
    var explanation: String {
        switch self {
        case .weinig: "Vooral zitten, minder dan 15 minuten per dag bewegen"
        case .licht: "Dagelijks wat wandelen of fietsen, 15–30 minuten"
        case .gemiddeld: "Dagelijks 30–60 minuten bewegen of 2–3× per week sporten"
        case .actief: "Dagelijks meer dan een uur bewegen of vaak sporten"
        }
    }
    /// Physical Activity Level-factor voor de totale energiebehoefte.
    var pal: Double {
        switch self {
        case .weinig: 1.4
        case .licht: 1.5
        case .gemiddeld: 1.6
        case .actief: 1.75
        }
    }
    /// Haalbaar startniveau voor dagelijkse beweging (minuten).
    var startMinutes: Int {
        switch self {
        case .weinig: 10
        case .licht: 20
        case .gemiddeld: 30
        case .actief: 40
        }
    }
}

enum MealSlot: String, CaseIterable, Codable, Identifiable {
    case ontbijt, lunch, avondeten, tussendoor
    var id: String { rawValue }
    var label: String {
        switch self {
        case .ontbijt: "Ontbijt"
        case .lunch: "Lunch"
        case .avondeten: "Avondeten"
        case .tussendoor: "Tussendoortje"
        }
    }
    var systemImage: String {
        switch self {
        case .ontbijt: "sunrise"
        case .lunch: "takeoutbag.and.cup.and.straw"
        case .avondeten: "fork.knife"
        case .tussendoor: "carrot"
        }
    }
    /// Aandeel van de dagelijkse energie (hoofdmaaltijden; tussendoortjes vullen aan).
    var energyShare: Double {
        switch self {
        case .ontbijt: 0.25
        case .lunch: 0.30
        case .avondeten: 0.35
        case .tussendoor: 0.10
        }
    }
    var sortOrder: Int {
        switch self {
        case .ontbijt: 0
        case .lunch: 2
        case .avondeten: 4
        case .tussendoor: 1
        }
    }
}

enum Allergen: String, CaseIterable, Codable, Identifiable {
    case gluten, melk, lactose, ei, vis, schaaldieren, pinda, noten, soja, selderij, mosterd, sesam
    var id: String { rawValue }
    var label: String {
        switch self {
        case .gluten: "Gluten"
        case .melk: "Melk (koemelkeiwit)"
        case .lactose: "Lactose"
        case .ei: "Ei"
        case .vis: "Vis"
        case .schaaldieren: "Schaaldieren"
        case .pinda: "Pinda"
        case .noten: "Noten"
        case .soja: "Soja"
        case .selderij: "Selderij"
        case .mosterd: "Mosterd"
        case .sesam: "Sesam"
        }
    }
}

enum FoodKind: String, Codable {
    case kip, rund, varken, vis, schaaldier, zuivel, ei, plantaardig
}

enum DietPreference: String, CaseIterable, Codable, Identifiable {
    case vegetarisch, veganistisch, pescotarisch, geenVarkensvlees, geenRundvlees
    var id: String { rawValue }
    var label: String {
        switch self {
        case .vegetarisch: "Vegetarisch"
        case .veganistisch: "Veganistisch"
        case .pescotarisch: "Pescotarisch (wel vis, geen vlees)"
        case .geenVarkensvlees: "Geen varkensvlees"
        case .geenRundvlees: "Geen rundvlees"
        }
    }
    var excludedKinds: Set<FoodKind> {
        switch self {
        case .vegetarisch: [.kip, .rund, .varken, .vis, .schaaldier]
        case .veganistisch: [.kip, .rund, .varken, .vis, .schaaldier, .zuivel, .ei]
        case .pescotarisch: [.kip, .rund, .varken]
        case .geenVarkensvlees: [.varken]
        case .geenRundvlees: [.rund]
        }
    }
}

enum ShoppingCategory: String, CaseIterable, Codable, Identifiable {
    case groente, fruit, brood, zuivel, vleesVis, vegetarisch, rijstPasta, kruiden, diepvries, overig
    var id: String { rawValue }
    var label: String {
        switch self {
        case .groente: "Groente"
        case .fruit: "Fruit"
        case .brood: "Brood"
        case .zuivel: "Zuivel en eieren"
        case .vleesVis: "Vlees en vis"
        case .vegetarisch: "Vegetarische producten"
        case .rijstPasta: "Rijst, pasta en granen"
        case .kruiden: "Kruiden"
        case .diepvries: "Diepvries"
        case .overig: "Overig"
        }
    }
    var systemImage: String {
        switch self {
        case .groente: "leaf"
        case .fruit: "apple.logo"
        case .brood: "birthday.cake"
        case .zuivel: "cup.and.saucer"
        case .vleesVis: "fish"
        case .vegetarisch: "leaf.circle"
        case .rijstPasta: "takeoutbag.and.cup.and.straw"
        case .kruiden: "sparkles"
        case .diepvries: "snowflake"
        case .overig: "basket"
        }
    }
}

enum ActivityCategory: String, CaseIterable, Codable, Identifiable {
    case opstaan, ontbijt, lunch, avondeten, tussendoor, water, bewegen, motivatie, reflectie, ontspannen, slapen, wegen, weekvoorbereiding
    var id: String { rawValue }
    var label: String {
        switch self {
        case .opstaan: "Opstaan"
        case .ontbijt: "Ontbijt"
        case .lunch: "Lunch"
        case .avondeten: "Avondeten"
        case .tussendoor: "Tussendoortje"
        case .water: "Water drinken"
        case .bewegen: "Bewegen"
        case .motivatie: "Motivatie"
        case .reflectie: "Avondreflectie"
        case .ontspannen: "Ontspannen"
        case .slapen: "Slapen"
        case .wegen: "Wegen"
        case .weekvoorbereiding: "Weekvoorbereiding"
        }
    }
    var systemImage: String {
        switch self {
        case .opstaan: "sun.max"
        case .ontbijt: "sunrise"
        case .lunch: "takeoutbag.and.cup.and.straw"
        case .avondeten: "fork.knife"
        case .tussendoor: "carrot"
        case .water: "drop.fill"
        case .bewegen: "figure.walk"
        case .motivatie: "heart"
        case .reflectie: "moon.stars"
        case .ontspannen: "leaf"
        case .slapen: "bed.double"
        case .wegen: "scalemass"
        case .weekvoorbereiding: "calendar.badge.checkmark"
        }
    }
    var mealSlot: MealSlot? {
        switch self {
        case .ontbijt: .ontbijt
        case .lunch: .lunch
        case .avondeten: .avondeten
        case .tussendoor: .tussendoor
        default: nil
        }
    }
}

enum ActivityStatus: String, CaseIterable, Codable {
    case gepland, afgerond, uitgesteld, overgeslagen
    var label: String {
        switch self {
        case .gepland: "Gepland"
        case .afgerond: "Afgerond"
        case .uitgesteld: "Uitgesteld"
        case .overgeslagen: "Overgeslagen"
        }
    }
    var isOpen: Bool { self == .gepland || self == .uitgesteld }
}

enum MovementType: String, CaseIterable, Codable, Identifiable {
    case wandelen, fietsen, sport, beweegpauze, overig
    var id: String { rawValue }
    var label: String {
        switch self {
        case .wandelen: "Wandelen"
        case .fietsen: "Fietsen"
        case .sport: "Sporten"
        case .beweegpauze: "Beweegpauze"
        case .overig: "Overig"
        }
    }
    var systemImage: String {
        switch self {
        case .wandelen: "figure.walk"
        case .fietsen: "bicycle"
        case .sport: "figure.strengthtraining.functional"
        case .beweegpauze: "figure.stand"
        case .overig: "figure.mixed.cardio"
        }
    }
}

enum DayRating: String, CaseIterable, Codable, Identifiable {
    case heelGoed, goed, redelijk, moeilijk
    var id: String { rawValue }
    var label: String {
        switch self {
        case .heelGoed: "Heel goed"
        case .goed: "Goed"
        case .redelijk: "Redelijk"
        case .moeilijk: "Moeilijk"
        }
    }
    var systemImage: String {
        switch self {
        case .heelGoed: "sun.max.fill"
        case .goed: "cloud.sun.fill"
        case .redelijk: "cloud.fill"
        case .moeilijk: "cloud.rain.fill"
        }
    }
}

enum Mood: String, CaseIterable, Codable, Identifiable {
    case energiek, goed, vermoeid, gestrest, anders
    var id: String { rawValue }
    var label: String {
        switch self {
        case .energiek: "Energiek"
        case .goed: "Goed"
        case .vermoeid: "Vermoeid"
        case .gestrest: "Gestrest"
        case .anders: "Anders"
        }
    }
}

enum AppearanceMode: String, CaseIterable, Codable, Identifiable {
    case systeem, licht, donker
    var id: String { rawValue }
    var label: String {
        switch self {
        case .systeem: "Volg iPhone"
        case .licht: "Licht"
        case .donker: "Donker"
        }
    }
}
