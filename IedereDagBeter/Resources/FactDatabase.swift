import Foundation

enum FactCategory: String, CaseIterable, Codable, Identifiable {
    case voeding, afvallen, beweging, slaap, hydratatie, motivatie, gewoontes, keuzes
    var id: String { rawValue }
    var label: String {
        switch self {
        case .voeding: "Gezonde voeding"
        case .afvallen: "Verantwoord afvallen"
        case .beweging: "Beweging"
        case .slaap: "Slaap"
        case .hydratatie: "Hydratatie"
        case .motivatie: "Motivatie"
        case .gewoontes: "Gewoontevorming"
        case .keuzes: "Gezonde keuzes"
        }
    }
    var systemImage: String {
        switch self {
        case .voeding: "leaf"
        case .afvallen: "scalemass"
        case .beweging: "figure.walk"
        case .slaap: "moon.zzz"
        case .hydratatie: "drop"
        case .motivatie: "heart"
        case .gewoontes: "repeat"
        case .keuzes: "checkmark.seal"
        }
    }
}

struct HealthFact: Identifiable, Hashable {
    let id: String
    let title: String
    let explanation: String
    let tip: String
    let category: FactCategory
    let source: String
    let sourceURL: String
    /// Datum waarop de bron online is gecontroleerd. `nil` = nog niet handmatig gecontroleerd.
    let verifiedOn: String?
}

/// Lokale bibliotheek met weetjes. Alleen breed gepubliceerde adviezen van Nederlandse en
/// internationale gezondheidsinstanties. Er zijn bewust (nog) geen 365 weetjes: liever minder en betrouwbaar.
/// Uitbreiden: voeg een `HealthFact` toe met een unieke id; de app pakt hem automatisch op.
/// `verifiedOn` staat op nil zolang de bronpagina niet handmatig is nagekeken; de app toont dat eerlijk.
enum FactDatabase {
    private static let vc = ("Voedingscentrum", "https://www.voedingscentrum.nl")
    private static let gr = ("Gezondheidsraad – Richtlijnen goede voeding 2015", "https://www.gezondheidsraad.nl")
    private static let br = ("Gezondheidsraad – Beweegrichtlijnen 2017", "https://www.gezondheidsraad.nl")
    private static let ta = ("Thuisarts.nl (NHG)", "https://www.thuisarts.nl")
    private static let who = ("World Health Organization", "https://www.who.int")

    private static func f(_ id: String, _ category: FactCategory, _ source: (String, String),
                          _ title: String, _ explanation: String, _ tip: String) -> HealthFact {
        HealthFact(id: id, title: title, explanation: explanation, tip: tip, category: category,
                   source: source.0, sourceURL: source.1, verifiedOn: nil)
    }

    static let all: [HealthFact] = [
        f("vezels-volkoren", .voeding, gr, "Waarom zijn vezels belangrijk?",
          "Vezelrijke voedingsmiddelen zoals volkorenproducten, groente, fruit en peulvruchten helpen bij een goede darmwerking en geven een verzadigd gevoel. Het advies voor volwassenen is 30 tot 40 gram vezels per dag.",
          "Kies vandaag bijvoorbeeld volkorenbrood in plaats van witbrood."),
        f("groente-250", .voeding, vc, "250 gram groente per dag",
          "Volgens de Schijf van Vijf hebben volwassenen ongeveer 250 gram groente per dag nodig. Groente levert vezels, vitamines en mineralen bij weinig energie.",
          "Vul de helft van je bord bij het avondeten met groente."),
        f("fruit-2", .voeding, vc, "Twee porties fruit",
          "Het advies is 2 porties fruit per dag, bijvoorbeeld een appel en een mandarijn. Fruit is een goede bron van vezels en vitamine C.",
          "Leg een stuk fruit zichtbaar klaar voor je tussendoortje."),
        f("peulvruchten", .voeding, gr, "Eet wekelijks peulvruchten",
          "Peulvruchten zoals bonen, linzen en kikkererwten bevatten eiwit en veel vezels. De Gezondheidsraad adviseert om wekelijks peulvruchten te eten.",
          "Probeer deze week een maaltijd met linzen of kikkererwten."),
        f("vis-wekelijks", .voeding, gr, "Eén keer per week vis",
          "Het advies is om één keer per week vis te eten, bij voorkeur vette vis zoals zalm of makreel.",
          "Kijk in je weekmenu op welke dag er vis op het menu staat."),
        f("noten-handje", .voeding, gr, "Een handje ongezouten noten",
          "Dagelijks een kleine handjevol ongezouten noten (ongeveer 15 gram) past in een gezond voedingspatroon.",
          "Kies ongezouten noten als tussendoortje in plaats van chips."),
        f("rood-vlees", .keuzes, gr, "Minder vlees, vooral minder rood en bewerkt vlees",
          "Het advies is om minder vlees te eten, met name minder rood en bewerkt vlees. Afwisselen met vis, peulvruchten, ei of tofu is een goed alternatief.",
          "Plan deze week minimaal één vegetarische avondmaaltijd."),
        f("volkoren-vervangen", .keuzes, gr, "Volkoren in plaats van geraffineerd",
          "Vervang geraffineerde graanproducten zoals witbrood en witte pasta door volkorenvarianten. Die bevatten meer vezels.",
          "Kies bij de boodschappen volkorenpasta en zilvervliesrijst."),
        f("zuivel", .voeding, gr, "Enkele porties zuivel per dag",
          "Een paar porties zuivel per dag, waaronder melk of yoghurt, past in een gezond voedingspatroon. Magere en halfvolle varianten staan in de Schijf van Vijf.",
          "Kies magere kwark of yoghurt zonder toegevoegde suiker."),
        f("zout-6", .keuzes, gr, "Maximaal 6 gram zout per dag",
          "Het advies is om niet meer dan 6 gram zout per dag te eten. Veel zout zit 'verborgen' in brood, kaas, vleeswaren, soepen en sauzen.",
          "Gebruik kruiden en citroen om je eten op smaak te brengen in plaats van extra zout."),
        f("suikerdranken", .keuzes, gr, "Beperk suikerhoudende dranken",
          "Het advies is om zo min mogelijk suikerhoudende dranken te drinken, zoals frisdrank en sap met suiker.",
          "Kies water, thee of koffie zonder suiker als dorstlesser."),
        f("vloeibare-vetten", .voeding, gr, "Zachte en vloeibare vetten",
          "Vervang harde vetten (zoals roomboter en harde margarine) door zachte margarine, vloeibare bak- en braadproducten en plantaardige oliën.",
          "Bak je groente vandaag in een beetje olijfolie."),
        f("thee", .hydratatie, gr, "Thee telt mee",
          "Het drinken van groene of zwarte thee past binnen de richtlijnen. Thee zonder suiker telt mee voor je vochtinname.",
          "Zet in de middag een kopje thee in plaats van iets zoets."),
        f("koffie-filter", .keuzes, gr, "Gefilterde koffie",
          "Het advies is om ongefilterde koffie (zoals kookkoffie of koffie uit een cafetière) te vervangen door gefilterde koffie.",
          "Drink je koffie bij voorkeur zonder suiker."),
        f("alcohol", .keuzes, gr, "Liever geen alcohol",
          "Het advies is geen alcohol te drinken, of in ieder geval niet meer dan één glas per dag. Alcohol bevat ook veel energie.",
          "Kies op een sociale avond eens voor water met een schijfje citroen."),
        f("sap-schijf", .keuzes, vc, "Vruchtensap telt niet als fruit",
          "Vruchtensap staat niet in de Schijf van Vijf. Het bevat van nature veel suiker en minder vezels dan heel fruit.",
          "Eet het fruit liever heel in plaats van het als sap te drinken."),
        f("diepvriesgroente", .voeding, vc, "Diepvriesgroente is ook gezond",
          "Diepvriesgroente wordt snel na de oogst ingevroren en is een prima en praktische keuze, net als verse groente.",
          "Houd een zak diepvriesgroente in huis voor drukke dagen."),

        f("vocht-1-5", .hydratatie, vc, "Hoeveel moet je drinken?",
          "Volwassenen hebben ongeveer 1,5 tot 2 liter vocht per dag nodig, naast het vocht uit voeding. De precieze behoefte verschilt per persoon en situatie.",
          "Drink bij elke maaltijd een glas water."),
        f("vocht-dranken", .hydratatie, vc, "Wat telt mee als vocht?",
          "Water, thee en koffie zonder suiker tellen mee voor je vochtinname. Water is de beste dorstlesser omdat het geen energie bevat.",
          "Zet een fles water op je werkplek."),
        f("vocht-warm", .hydratatie, vc, "Meer drinken bij warmte en inspanning",
          "Bij warm weer en bij lichamelijke inspanning verlies je meer vocht door zweten en heb je meer drinken nodig.",
          "Neem een flesje water mee als je gaat wandelen of fietsen."),

        f("beweeg-150", .beweging, br, "150 minuten per week",
          "Volwassenen wordt aangeraden minstens 150 minuten per week matig intensief te bewegen, verspreid over meerdere dagen. Denk aan stevig wandelen of fietsen.",
          "Een dagelijkse wandeling van ruim 20 minuten brengt je al bij dit doel."),
        f("beweeg-meer-beter", .beweging, br, "Bewegen is goed, meer bewegen is beter",
          "Elke minuut beweging telt. Ook als je de richtlijn (nog) niet haalt, is iets meer bewegen al beter dan niets.",
          "Begin klein: neem vandaag de trap in plaats van de lift."),
        f("spierversterkend", .beweging, br, "Spier- en botversterkende activiteiten",
          "Het advies is om minstens twee keer per week spier- en botversterkende activiteiten te doen, zoals traplopen, krachtoefeningen of tuinieren.",
          "Doe vandaag tien keer rustig opstaan uit een stoel en weer gaan zitten."),
        f("stilzitten", .beweging, br, "Voorkom veel stilzitten",
          "De beweegrichtlijnen adviseren om veel stilzitten te voorkomen. Onderbreek lange periodes van zitten regelmatig.",
          "Sta elk uur even op: loop naar het raam of haal een glas water."),
        f("who-beweging", .beweging, who, "Beweging en gezondheid",
          "Volgens de WHO verlaagt regelmatig bewegen de kans op onder andere hart- en vaatziekten en diabetes type 2, en het draagt bij aan mentaal welzijn.",
          "Plan je wandeling op een vast moment, zodat het een gewoonte wordt."),

        f("slaap-vast", .slaap, ta, "Vaste tijden helpen",
          "Elke dag rond dezelfde tijd opstaan helpt je slaapritme, ook in het weekend.",
          "Houd je opstaantijd in het weekend binnen een uur van je doordeweekse tijd."),
        f("slaap-cafeine", .slaap, ta, "Cafeïne later op de dag",
          "Koffie, cola en energiedrank bevatten cafeïne. Dat kan het inslapen moeilijker maken als je het later op de dag drinkt.",
          "Kies na de middag voor cafeïnevrije thee of water."),
        f("slaap-alcohol", .slaap, ta, "Alcohol en slaap",
          "Alcohol kan het inslapen makkelijker laten lijken, maar maakt de slaap later in de nacht onrustiger.",
          "Laat alcohol staan op avonden dat je goed wilt slapen."),
        f("slaap-bewegen", .slaap, ta, "Overdag bewegen",
          "Overdag bewegen en daglicht helpen om 's avonds makkelijker in slaap te vallen.",
          "Ga vandaag even naar buiten, bijvoorbeeld tijdens je lunchpauze."),
        f("slaap-scherm", .slaap, ta, "Rustig afbouwen voor het slapen",
          "Een rustige avondroutine helpt je lichaam om te schakelen naar slaap. Inspannende activiteiten en schermgebruik vlak voor bedtijd kunnen dat lastiger maken.",
          "Leg je telefoon vanavond een half uur voor bedtijd weg."),

        f("afvallen-5-10", .afvallen, ta, "5 tot 10 procent maakt al verschil",
          "Bij overgewicht heeft 5 tot 10 procent gewichtsverlies al gezondheidsvoordelen, bijvoorbeeld voor bloeddruk en bloedsuiker.",
          "Kijk niet alleen naar je einddoel; elke stap telt."),
        f("buikomvang", .afvallen, vc, "Buikomvang zegt ook iets",
          "Naast je gewicht zegt je buikomvang iets over je gezondheidsrisico. Een buikomvang boven 80 cm (vrouwen) of 94 cm (mannen) geeft een verhoogd risico.",
          "Meet je buikomvang eens per maand op dezelfde manier."),
        f("afvallen-volhouden", .afvallen, vc, "Duurzaam afvallen",
          "Wie afvalt met een eetpatroon dat langdurig vol te houden is, heeft meer kans om het gewicht ook op de lange termijn te behouden dan met een streng dieet.",
          "Kies veranderingen die je ook over een jaar nog wilt volhouden."),
        f("afvallen-eten-bewegen", .afvallen, ta, "Eten en bewegen samen",
          "Afvallen lukt het best met een combinatie van gezonder eten en meer bewegen. Bewegen helpt ook om op gewicht te blijven.",
          "Combineer vandaag je avondeten met een kort ommetje."),

        f("gewoonte-klein", .gewoontes, vc, "Klein beginnen",
          "Kleine, concrete veranderingen zijn makkelijker vol te houden dan veel dingen tegelijk veranderen.",
          "Kies vandaag één gewoonte waar je extra op let."),
        f("gewoonte-plannen", .gewoontes, vc, "Plannen helpt",
          "Wie vooraf plant wat hij eet en boodschappen doet met een lijst, maakt makkelijker gezonde keuzes.",
          "Gebruik je boodschappenlijst en koop alleen wat erop staat."),
        f("motivatie-terugval", .motivatie, vc, "Een mindere dag hoort erbij",
          "Een dag die anders loopt dan gepland is normaal en maakt je voortgang niet ongedaan. Het gaat om wat je meestal doet.",
          "Pak bij de volgende maaltijd gewoon je planning weer op."),
        f("motivatie-waarom", .motivatie, ta, "Weet waarom je het doet",
          "Het helpt om voor jezelf helder te hebben waarom je gezonder wilt leven. Dat maakt het makkelijker om vol te houden.",
          "Schrijf in je reflectie één reden op waarom je dit voor jezelf doet."),
    ]

    static func fact(id: String) -> HealthFact? { all.first { $0.id == id } }
}
