import Foundation

/// Samenvatting van één dag, opgebouwd uit echte registraties.
struct DayStats: Equatable {
    var dayKey: String
    var plannedActivities: Int = 0
    var completedActivities: Int = 0
    var mainMealsCompleted: Int = 0
    var waterMl: Int = 0
    var waterTargetMl: Int = 1500
    var movementMinutes: Int = 0
    var movementTargetMinutes: Int = 0
    var reflectionDone: Bool = false
    var bedtimeKept: Bool = false

    var isActive: Bool { completedActivities > 0 || waterMl > 0 || movementMinutes > 0 || reflectionDone }
    var adherence: Double { plannedActivities == 0 ? 0 : Double(completedActivities) / Double(plannedActivities) }
    var waterGoalReached: Bool { waterTargetMl > 0 && waterMl >= waterTargetMl }
}

// MARK: - Gewoontes

enum HabitKind: String, CaseIterable, Identifiable {
    case maaltijden, drinken, bewegen, planning, reflectie, slaap
    var id: String { rawValue }
    var title: String {
        switch self {
        case .maaltijden: "Drie maaltijden op vaste tijden"
        case .drinken: "Drinkdoel gehaald"
        case .bewegen: "Dagelijks bewegen"
        case .planning: "Dagplanning grotendeels gevolgd"
        case .reflectie: "Avondreflectie ingevuld"
        case .slaap: "Op tijd naar bed"
        }
    }
    var systemImage: String {
        switch self {
        case .maaltijden: "fork.knife"
        case .drinken: "drop.fill"
        case .bewegen: "figure.walk"
        case .planning: "list.bullet.clipboard"
        case .reflectie: "moon.stars"
        case .slaap: "bed.double"
        }
    }

    func isDone(_ s: DayStats) -> Bool {
        switch self {
        case .maaltijden: s.mainMealsCompleted >= 3
        case .drinken: s.waterGoalReached
        case .bewegen: s.movementTargetMinutes > 0 ? s.movementMinutes >= s.movementTargetMinutes : s.movementMinutes >= 10
        case .planning: s.adherence >= 0.7
        case .reflectie: s.reflectionDone
        case .slaap: s.bedtimeKept
        }
    }
}

enum HabitService {
    static func habits(forPhase phase: Int) -> [HabitKind] {
        switch phase {
        case 1: [.maaltijden, .drinken, .planning]
        case 2: [.bewegen, .maaltijden, .drinken, .planning]
        case 3: [.maaltijden, .bewegen, .drinken, .planning]
        default: [.maaltijden, .drinken, .bewegen, .planning, .reflectie, .slaap]
        }
    }

    /// De gewoonte die vandaag extra aandacht krijgt: roteert over de focusgewoontes van de fase.
    static func focusHabit(phase: Int, dayKey: String) -> HabitKind {
        let list = habits(forPhase: phase)
        return list[Int(dayKey.stableHash % UInt64(list.count))]
    }
}

// MARK: - Motivatie

enum MotivationService {
    static let general = [
        "Je hoeft niet perfect te zijn. Blijf gewoon doorgaan.",
        "Een kleine gezonde keuze is ook een stap vooruit.",
        "Je bouwt aan iets wat je langdurig wilt volhouden.",
        "Iedere dag een beetje beter. Dat is genoeg.",
        "Structuur geeft rust. Volg vandaag gewoon je planning.",
        "Elke maaltijd is een nieuwe kans voor een goede keuze.",
        "Rustig aan is ook vooruit.",
    ]

    static let restart = [
        "Vandaag liep anders dan gepland. Morgen is er weer een nieuwe kans.",
        "Fijn dat je er weer bent. Pak gewoon het volgende moment in je planning op.",
        "Een dag overslaan is geen probleem. Het gaat om wat je meestal doet.",
    ]

    /// Regelgebaseerde motivatietekst.
    /// - Parameters:
    ///   - today: statistieken van vandaag (tot nu toe)
    ///   - previousDays: voorgaande dagen, oudste eerst, zonder vandaag
    static func message(today: DayStats, previousDays: [DayStats], newMilestone: String? = nil) -> String {
        if let newMilestone {
            return "Mooi bereikt: \(newMilestone). Wees daar gerust trots op."
        }
        let streak = activeStreak(previousDays)
        if let yesterday = previousDays.last, !yesterday.isActive, previousDays.dropLast().contains(where: \.isActive) {
            return pick(restart, key: today.dayKey)
        }
        if today.completedActivities >= 4 {
            return "Je hebt vandaag al \(today.completedActivities) onderdelen van je planning afgerond. Goed bezig!"
        }
        if streak >= 3 {
            return "Je bent al \(streak) dagen op rij actief met je gezonde routines. Dat is echte vooruitgang."
        }
        return pick(general, key: today.dayKey)
    }

    static func activeStreak(_ days: [DayStats]) -> Int {
        var count = 0
        for day in days.reversed() {
            guard day.isActive else { break }
            count += 1
        }
        return count
    }

    private static func pick(_ list: [String], key: String) -> String {
        list[Int(key.stableHash % UInt64(list.count))]
    }
}

// MARK: - Weetjes

enum FactService {
    /// Kiest het weetje van de dag: stabiel voor een dag, niet herhalen zolang er ongelezen weetjes zijn,
    /// en bij voorkeur passend bij de categorieën van de huidige fase.
    static func factOfTheDay(dayKey: String, phase: Int, shownOn: [String: String]) -> HealthFact? {
        if let existing = shownOn.first(where: { $0.value == dayKey }), let fact = FactDatabase.fact(id: existing.key) {
            return fact
        }
        let unseen = FactDatabase.all.filter { shownOn[$0.id] == nil }
        let preferred = Set(PhaseService.phase(phase).factCategories)
        let pool: [HealthFact]
        if !unseen.isEmpty {
            let matching = unseen.filter { preferred.contains($0.category) }
            pool = matching.isEmpty ? unseen : matching
        } else {
            // Alles gezien: kies uit het langst geleden getoonde kwart.
            let sorted = FactDatabase.all.sorted { (shownOn[$0.id] ?? "") < (shownOn[$1.id] ?? "") }
            pool = Array(sorted.prefix(max(1, sorted.count / 4)))
        }
        guard !pool.isEmpty else { return nil }
        return pool[Int(dayKey.stableHash % UInt64(pool.count))]
    }
}

// MARK: - Gewicht en voortgang

struct WeeklyAverage: Identifiable, Equatable {
    var weekStart: Date
    var average: Double
    var count: Int
    var id: Date { weekStart }
}

enum WeightTrend: Equatable {
    case insufficientData
    case losing(kgPerWeek: Double)
    case stable
    case gaining(kgPerWeek: Double)
}

struct AdjustmentSuggestion: Equatable {
    var newCalorieTarget: Int
    var reason: String
}

enum ProgressAnalyzer {
    static func weeklyAverages(_ entries: [(date: Date, kg: Double)], calendar: Calendar = .app) -> [WeeklyAverage] {
        let grouped = Dictionary(grouping: entries) { calendar.startOfWeek(for: $0.date) }
        return grouped.map { week, items in
            WeeklyAverage(weekStart: week, average: items.map(\.kg).reduce(0, +) / Double(items.count), count: items.count)
        }
        .sorted { $0.weekStart < $1.weekStart }
    }

    /// Trend via lineaire regressie over de laatste (maximaal) 6 weekgemiddelden.
    static func trend(_ weekly: [WeeklyAverage]) -> WeightTrend {
        let recent = Array(weekly.suffix(6))
        guard recent.count >= 3 else { return .insufficientData }
        let slope = regressionSlope(recent.enumerated().map { (Double($0.offset), $0.element.average) })
        if abs(slope) < 0.1 { return .stable }
        return slope < 0 ? .losing(kgPerWeek: -slope) : .gaining(kgPerWeek: slope)
    }

    static func regressionSlope(_ points: [(Double, Double)]) -> Double {
        let n = Double(points.count)
        guard n >= 2 else { return 0 }
        let meanX = points.map(\.0).reduce(0, +) / n
        let meanY = points.map(\.1).reduce(0, +) / n
        let numerator = points.reduce(0) { $0 + ($1.0 - meanX) * ($1.1 - meanY) }
        let denominator = points.reduce(0) { $0 + pow($1.0 - meanX, 2) }
        return denominator == 0 ? 0 : numerator / denominator
    }

    /// Neutrale, ondersteunende uitleg. Nooit ontmoedigend.
    static func message(for trend: WeightTrend) -> String {
        switch trend {
        case .insufficientData:
            "Na een paar weken wegen laat de app hier je trend zien. Je gewicht schommelt van dag tot dag; weekgemiddelden geven een eerlijker beeld."
        case .losing(let rate):
            rate > 1.0
                ? "Je gewicht daalt de afgelopen weken snel (ongeveer \(DutchFormat.decimal(rate)) kg per week). Langzamer afvallen is vaak beter vol te houden; let erop dat je genoeg eet."
                : "Je weekgemiddelde daalt rustig, ongeveer \(DutchFormat.decimal(rate)) kg per week. Precies het tempo waarmee je het lang volhoudt."
        case .stable:
            "Je gewicht is de afgelopen weken stabiel. Dat is heel normaal: gewicht verloopt niet in een rechte lijn. Je gezonde gewoontes tellen ook, kijk ook naar je andere voortgang."
        case .gaining:
            "Je weekgemiddelde is iets gestegen. Schommelingen door vocht, zout en ritme zijn normaal. Blijf gewoon je planning volgen; de trend over meerdere weken telt."
        }
    }

    /// Voorzichtig voorstel na minimaal 4 weken. Wordt nooit automatisch toegepast.
    static func adjustmentSuggestion(weekly: [WeeklyAverage], currentTarget: Int, floor: Int, mode: PlanMode) -> AdjustmentSuggestion? {
        guard mode == .gradualLoss, weekly.count >= 4 else { return nil }
        let recent = Array(weekly.suffix(4))
        let slope = regressionSlope(recent.enumerated().map { (Double($0.offset), $0.element.average) })
        if slope > -0.1 && currentTarget - 100 >= floor {
            return AdjustmentSuggestion(newCalorieTarget: currentTarget - 100,
                                        reason: "Je gewicht is al 4 weken ongeveer gelijk. Als je wilt, kun je je dagrichtlijn voorzichtig met 100 kcal verlagen. Meer bewegen is ook een goede optie.")
        }
        if slope < -1.0 {
            return AdjustmentSuggestion(newCalorieTarget: currentTarget + 150,
                                        reason: "Je valt sneller af dan verantwoord (meer dan 1 kg per week). Het is verstandig om je dagrichtlijn met 150 kcal te verhogen.")
        }
        return nil
    }
}

// MARK: - Reflectie-inzichten

struct ReflectionPoint: Equatable {
    var isWorkday: Bool
    var mood: Mood
    var rating: DayRating
    var movementMinutes: Int
}

enum InsightService {
    static let minimumReflections = 10

    /// Alleen conclusies bij voldoende gegevens en een duidelijk verschil. Geen oorzaak-gevolg claims.
    static func insights(_ points: [ReflectionPoint]) -> [String] {
        guard points.count >= minimumReflections else { return [] }
        var result: [String] = []

        let work = points.filter(\.isWorkday)
        let free = points.filter { !$0.isWorkday }
        if work.count >= 5 && free.count >= 3 {
            let workTired = work.filter { $0.mood == .vermoeid }.count
            let freeTired = free.filter { $0.mood == .vermoeid }.count
            let diff = Double(workTired) / Double(work.count) - Double(freeTired) / Double(free.count)
            if diff >= 0.25 {
                result.append("Je geeft aan dat je op werkdagen vaker vermoeid bent (\(workTired) van \(work.count) werkdagen) dan op vrije dagen (\(freeTired) van \(free.count)).")
            } else if diff <= -0.25 {
                result.append("Je geeft aan dat je op vrije dagen vaker vermoeid bent (\(freeTired) van \(free.count)) dan op werkdagen (\(workTired) van \(work.count)).")
            }
        }

        let moved = points.filter { $0.movementMinutes >= 15 }
        let notMoved = points.filter { $0.movementMinutes < 15 }
        if moved.count >= 4 && notMoved.count >= 4 {
            func goodRate(_ list: [ReflectionPoint]) -> Double {
                Double(list.filter { $0.rating == .heelGoed || $0.rating == .goed }.count) / Double(list.count)
            }
            let diff = goodRate(moved) - goodRate(notMoved)
            if diff >= 0.25 {
                result.append("Op dagen waarop je minstens 15 minuten beweegt, beoordeel je je dag vaker als (heel) goed (\(Int(goodRate(moved) * 100))% tegenover \(Int(goodRate(notMoved) * 100))%).")
            }
        }

        let recent = Array(points.suffix(14))
        let stressed = recent.filter { $0.mood == .gestrest }.count
        if recent.count >= 7 && Double(stressed) / Double(recent.count) >= 0.4 {
            result.append("Je gaf de afgelopen \(recent.count) reflecties \(stressed) keer aan gestrest te zijn. Neem dat serieus; praten met iemand of je huisarts kan helpen.")
        }

        if !result.isEmpty {
            result.append("Dit zijn patronen in je eigen antwoorden, geen bewezen oorzaak en gevolg.")
        }
        return result
    }
}

// MARK: - Mijlpalen

enum MilestoneKind: String, CaseIterable, Identifiable {
    case eersteDag, eersteReflectie, eersteWeek, tienWandelingen, drinkdoelZevenDagen, vierWeken, gewoonteGevormd, eersteKilo, vijfProcent
    var id: String { rawValue }
    var title: String {
        switch self {
        case .eersteDag: "Eerste dag afgerond"
        case .eersteReflectie: "Eerste avondreflectie"
        case .eersteWeek: "Eerste week bezig"
        case .tienWandelingen: "Tien keer bewogen"
        case .drinkdoelZevenDagen: "Zeven dagen je drinkdoel gehaald"
        case .vierWeken: "Vier weken bezig"
        case .gewoonteGevormd: "Nieuwe gezonde gewoonte ontwikkeld"
        case .eersteKilo: "Eerste kilo eraf"
        case .vijfProcent: "5% van je startgewicht"
        }
    }
    var detail: String {
        switch self {
        case .eersteDag: "Je hebt je eerste dag met de app afgerond."
        case .eersteReflectie: "Je hebt voor het eerst stilgestaan bij je dag."
        case .eersteWeek: "Een week lang gewerkt aan je gezonde routines."
        case .tienWandelingen: "Tien geplande beweegmomenten afgerond."
        case .drinkdoelZevenDagen: "Zeven dagen je persoonlijke drinkdoel gehaald."
        case .vierWeken: "Vier weken bezig. Gewoontes beginnen te ontstaan."
        case .gewoonteGevormd: "21 dagen je drinkdoel gehaald: dit is een echte gewoonte."
        case .eersteKilo: "Je weekgemiddelde ligt een kilo onder je startgewicht."
        case .vijfProcent: "5% gewichtsverlies heeft al gezondheidsvoordelen."
        }
    }
    var systemImage: String {
        switch self {
        case .eersteDag: "sunrise.fill"
        case .eersteReflectie: "moon.stars.fill"
        case .eersteWeek: "7.circle.fill"
        case .tienWandelingen: "figure.walk.circle.fill"
        case .drinkdoelZevenDagen: "drop.circle.fill"
        case .vierWeken: "calendar.circle.fill"
        case .gewoonteGevormd: "repeat.circle.fill"
        case .eersteKilo: "scalemass.fill"
        case .vijfProcent: "star.circle.fill"
        }
    }
}

struct MilestoneInput: Equatable {
    var todayKey: String
    var programDays: Int
    var activeDayKeys: Set<String>
    var completedMovementSessions: Int
    var reflections: Int
    var waterGoalDays: Int
    var startWeight: Double
    var latestWeeklyAverage: Double?
}

enum MilestoneService {
    static func achieved(_ i: MilestoneInput) -> Set<MilestoneKind> {
        var result = Set<MilestoneKind>()
        if i.activeDayKeys.contains(where: { $0 < i.todayKey }) { result.insert(.eersteDag) }
        if i.reflections >= 1 { result.insert(.eersteReflectie) }
        if i.programDays >= 6 && i.activeDayKeys.count >= 4 { result.insert(.eersteWeek) }
        if i.completedMovementSessions >= 10 { result.insert(.tienWandelingen) }
        if i.waterGoalDays >= 7 { result.insert(.drinkdoelZevenDagen) }
        if i.programDays >= 27 && i.activeDayKeys.count >= 14 { result.insert(.vierWeken) }
        if i.waterGoalDays >= 21 { result.insert(.gewoonteGevormd) }
        if let avg = i.latestWeeklyAverage, i.startWeight > 0 {
            if i.startWeight - avg >= 1 { result.insert(.eersteKilo) }
            if (i.startWeight - avg) / i.startWeight >= 0.05 { result.insert(.vijfProcent) }
        }
        return result
    }
}
