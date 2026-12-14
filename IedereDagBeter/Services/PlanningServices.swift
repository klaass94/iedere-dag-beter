import Foundation

struct RhythmSettings: Equatable {
    var wakeMinutes: Int
    var bedMinutes: Int
    var isWorkday: Bool
    var workStartMinutes: Int
    var workEndMinutes: Int
    var lunchStartMinutes: Int
    var lunchDurationMinutes: Int
    var workType: WorkType

    init(wakeMinutes: Int, bedMinutes: Int, isWorkday: Bool, workStartMinutes: Int = 510, workEndMinutes: Int = 1020,
         lunchStartMinutes: Int = 750, lunchDurationMinutes: Int = 30, workType: WorkType = .zittend) {
        self.wakeMinutes = wakeMinutes
        self.bedMinutes = bedMinutes
        self.isWorkday = isWorkday
        self.workStartMinutes = workStartMinutes
        self.workEndMinutes = workEndMinutes
        self.lunchStartMinutes = lunchStartMinutes
        self.lunchDurationMinutes = lunchDurationMinutes
        self.workType = workType
    }

    init(profile: UserProfile, date: Date) {
        let workday = profile.isWorkday(date)
        self.init(wakeMinutes: profile.wakeMinutes(on: date), bedMinutes: profile.bedMinutes(on: date),
                  isWorkday: workday, workStartMinutes: profile.workStartMinutes, workEndMinutes: profile.workEndMinutes,
                  lunchStartMinutes: profile.lunchStartMinutes, lunchDurationMinutes: profile.lunchDurationMinutes,
                  workType: profile.workType)
    }

    /// Bedtijd als minuten vanaf middernacht van dezelfde dag (bedtijd na middernacht telt door).
    var effectiveBed: Int { bedMinutes <= wakeMinutes ? bedMinutes + 1440 : bedMinutes }
}

struct MealRef: Equatable {
    var id: String
    var slot: MealSlot
    var index: Int
    var recipeName: String
}

struct PlannedActivity: Equatable {
    var id: String
    var minutes: Int
    var title: String
    var detail: String
    var category: ActivityCategory
    var waterMl: Int = 0
    var movementMinutes: Int = 0
    var linkedMealID: String?
}

struct DayPlanOptions: Equatable {
    var waterTargetMl: Int
    var movementMinutes: Int
    var isWeighDay: Bool
    var isPrepDay: Bool
    var reflectionEnabled: Bool
    var hasMovementLimitation: Bool = false
}

// MARK: - Dagplanning

enum DayPlanner {
    static let minimumGap = 10

    static func mealTimes(for r: RhythmSettings) -> (breakfast: Int, lunch: Int, dinner: Int) {
        let bed = r.effectiveBed
        let breakfast = r.wakeMinutes + 30
        let lunch = r.isWorkday ? max(r.lunchStartMinutes, breakfast + 150) : max(12 * 60 + 30, breakfast + 180)
        var dinner = r.isWorkday ? max(r.workEndMinutes + 60, 17 * 60 + 30) : 18 * 60
        dinner = min(dinner, bed - 180)
        dinner = max(dinner, lunch + 180)
        return (round5(breakfast), round5(lunch), round5(dinner))
    }

    static func plan(dayKey: String, rhythm r: RhythmSettings, meals: [MealRef], options o: DayPlanOptions) -> [PlannedActivity] {
        var items: [PlannedActivity] = []
        let bed = r.effectiveBed
        let times = mealTimes(for: r)

        items.append(PlannedActivity(id: "\(dayKey)-opstaan", minutes: r.wakeMinutes, title: "Opstaan en een glas water",
                                     detail: "Begin de dag rustig met een glas water.", category: .opstaan, waterMl: 250))

        if o.isWeighDay {
            items.append(PlannedActivity(id: "\(dayKey)-wegen", minutes: r.wakeMinutes + 10, title: "Weegmoment",
                                         detail: "Weeg jezelf na het opstaan, na toiletbezoek en vóór het ontbijt. Zo meet je steeds op dezelfde manier.",
                                         category: .wegen))
        }

        func mealActivity(_ slot: MealSlot, _ minutes: Int, _ category: ActivityCategory) {
            for meal in meals where meal.slot == slot {
                items.append(PlannedActivity(id: "\(dayKey)-\(category.rawValue)-\(meal.index)", minutes: minutes,
                                             title: "\(slot.label): \(meal.recipeName)", detail: "Neem rustig de tijd om te eten.",
                                             category: category, linkedMealID: meal.id))
            }
        }
        mealActivity(.ontbijt, times.breakfast, .ontbijt)
        mealActivity(.lunch, times.lunch, .lunch)
        mealActivity(.avondeten, times.dinner, .avondeten)

        let snacks = meals.filter { $0.slot == .tussendoor }.sorted { $0.index < $1.index }
        let morningSnack = round5((times.breakfast + times.lunch) / 2)
        let afternoonSnack = round5((times.lunch + times.dinner) / 2)
        let snackTimes = snacks.count >= 2 ? [morningSnack, afternoonSnack] : [afternoonSnack]
        for (snack, time) in zip(snacks, snackTimes) {
            items.append(PlannedActivity(id: "\(dayKey)-tussendoor-\(snack.index)", minutes: time,
                                         title: "Tussendoortje: \(snack.recipeName)", detail: "Een klein, gezond tussendoortje.",
                                         category: .tussendoor, linkedMealID: snack.id))
        }

        for session in MovementPlanner.sessions(totalMinutes: o.movementMinutes, rhythm: r,
                                                lunchTime: times.lunch, dinnerTime: times.dinner,
                                                limitation: o.hasMovementLimitation) {
            items.append(PlannedActivity(id: "\(dayKey)-bewegen-\(session.index)", minutes: session.minutesOfDay,
                                         title: session.title, detail: session.detail, category: .bewegen,
                                         movementMinutes: session.duration))
        }

        if o.isPrepDay {
            items.append(PlannedActivity(id: "\(dayKey)-weekvoorbereiding", minutes: round5(max(r.wakeMinutes + 150, 10 * 60)),
                                         title: "Weekvoorbereiding", detail: "Bekijk je week, keur het nieuwe weekmenu goed en controleer je boodschappenlijst.",
                                         category: .weekvoorbereiding))
        }

        if o.reflectionEnabled {
            items.append(PlannedActivity(id: "\(dayKey)-reflectie", minutes: bed - 90, title: "Avondreflectie",
                                         detail: "Drie korte vragen over je dag. Kost ongeveer een minuut.", category: .reflectie))
        }
        items.append(PlannedActivity(id: "\(dayKey)-ontspannen", minutes: bed - 60, title: "Rustiger aan doen",
                                     detail: "Schermen weg, licht dimmen en ontspannen.", category: .ontspannen))
        items.append(PlannedActivity(id: "\(dayKey)-slapen", minutes: bed, title: "Naar bed",
                                     detail: "Een vast slaapritme helpt je lichaam en je energie.", category: .slapen))

        // Drinkmomenten: verdeeld over de dag, niet vlak bij maaltijden en niet laat op de avond.
        let busy = items.map(\.minutes)
        var waterTimes: [Int] = []
        var t = times.breakfast + 90
        let lastWater = bed - 120
        while t <= lastWater {
            // Probeer het moment iets te verschuiven als het te dicht op een andere activiteit valt.
            for offset in [0, 30, -30, 45, -45] {
                let candidate = round5(t + offset)
                let free = busy.allSatisfy { abs($0 - candidate) >= 30 } && waterTimes.allSatisfy { abs($0 - candidate) >= 60 }
                if free && candidate <= lastWater {
                    waterTimes.append(candidate)
                    break
                }
            }
            t += 120
        }
        if !waterTimes.isEmpty {
            let remaining = max(0, o.waterTargetMl - 250)
            let per = min(500, max(150, Int((Double(remaining) / Double(waterTimes.count) / 50).rounded()) * 50))
            for (index, time) in waterTimes.enumerated() {
                items.append(PlannedActivity(id: "\(dayKey)-water-\(index)", minutes: time, title: "Drinkmoment",
                                             detail: "Drink ongeveer \(per) ml water, thee of ander vocht zonder suiker.",
                                             category: .water, waterMl: per))
            }
        }

        return resolveConflicts(items.sorted { $0.minutes < $1.minutes }, bed: bed)
    }

    /// Zorgt dat activiteiten niet te dicht op elkaar liggen; vaste momenten (opstaan, slapen, maaltijden) blijven staan.
    static func resolveConflicts(_ sorted: [PlannedActivity], bed: Int) -> [PlannedActivity] {
        let fixed: Set<ActivityCategory> = [.opstaan, .slapen, .ontbijt, .lunch, .avondeten]
        // Vaste momenten eerst plaatsen, daarna de flexibele activiteiten eromheen.
        var result = sorted.filter { fixed.contains($0.category) }
        for var item in sorted where !fixed.contains(item.category) {
            while result.contains(where: { abs($0.minutes - item.minutes) < minimumGap }) {
                item.minutes += 5
            }
            if item.minutes >= bed { continue }
            result.append(item)
        }
        return result.sorted { $0.minutes < $1.minutes }
    }

    /// Nieuw tijdstip bij uitstellen. Geeft nil als het niet meer vóór bedtijd past.
    static func postponedTime(from current: Date, by minutes: Int, otherTimes: [Date], bedTime: Date) -> Date? {
        var candidate = current.addingTimeInterval(TimeInterval(minutes * 60))
        var guardCount = 0
        while otherTimes.contains(where: { abs($0.timeIntervalSince(candidate)) < Double(minimumGap * 60) }) && guardCount < 48 {
            candidate = candidate.addingTimeInterval(5 * 60)
            guardCount += 1
        }
        return candidate <= bedTime.addingTimeInterval(-15 * 60) ? candidate : nil
    }

    static func round5(_ minutes: Int) -> Int { Int((Double(minutes) / 5).rounded()) * 5 }
}

// MARK: - Beweging

struct MovementSession: Equatable {
    var index: Int
    var minutesOfDay: Int
    var duration: Int
    var title: String
    var detail: String
}

enum MovementPlanner {
    /// Dagelijks beweegdoel dat geleidelijk opbouwt vanaf het huidige niveau.
    static func dailyMinutes(level: ActivityLevel, goal: Int, phase: Int, programDays: Int) -> Int {
        let start = level.startMinutes
        let weeks = max(0, programDays / 7)
        var minutes = start + 5 * weeks
        if phase <= 1 { minutes = min(minutes, start + 5) }
        let ceiling = max(goal, start)
        return min(max(minutes, 10), ceiling)
    }

    static func sessions(totalMinutes: Int, rhythm r: RhythmSettings, lunchTime: Int, dinnerTime: Int,
                         limitation: Bool) -> [MovementSession] {
        guard totalMinutes > 0 else { return [] }
        let gentle = limitation ? " Beweeg rustig en binnen je eigen mogelijkheden." : ""
        var result: [MovementSession] = []
        var remaining = totalMinutes

        if r.isWorkday {
            let lunchWalk = min(remaining, max(0, min(20, r.lunchDurationMinutes - 15)))
            if lunchWalk >= 10 {
                result.append(MovementSession(index: result.count, minutesOfDay: lunchTime + 15, duration: lunchWalk,
                                              title: "Lunchwandeling (\(lunchWalk) min)",
                                              detail: "Een korte wandeling in je lunchpauze geeft energie voor de middag.\(gentle)"))
                remaining -= lunchWalk
            }
            if r.workType == .zittend {
                for start in [r.workStartMinutes + 105, r.workEndMinutes - 75]
                where start > r.workStartMinutes && start < r.workEndMinutes && abs(start - lunchTime) > 45 {
                    result.append(MovementSession(index: result.count, minutesOfDay: DayPlanner.round5(start), duration: 3,
                                                  title: "Beweegpauze",
                                                  detail: "Sta op, loop even rond of haal water. Kort onderbreken van zitten helpt.\(gentle)"))
                }
            }
        } else {
            let main = min(remaining, max(15, remaining * 2 / 3))
            let time = max(r.wakeMinutes + 150, 10 * 60 + 30)
            result.append(MovementSession(index: result.count, minutesOfDay: DayPlanner.round5(time), duration: main,
                                          title: "Wandelen of fietsen (\(main) min)",
                                          detail: "Ga lekker naar buiten. Een rustig tempo is prima.\(gentle)"))
            remaining -= main
        }

        if remaining >= 10 {
            result.append(MovementSession(index: result.count, minutesOfDay: dinnerTime + 45, duration: remaining,
                                          title: "Wandeling na het eten (\(remaining) min)",
                                          detail: "Een ommetje na het avondeten is een fijne gewoonte.\(gentle)"))
        } else if remaining > 0, let last = result.indices.last(where: { result[$0].duration >= 10 }) {
            result[last].duration += remaining
        }
        return result
    }
}

// MARK: - Leefstijlfases

struct LifestylePhase: Identifiable {
    let id: Int
    let name: String
    let focus: [String]
    let description: String
    let factCategories: [FactCategory]
    let minimumDays: Int
}

enum PhaseService {
    static let phases: [LifestylePhase] = [
        LifestylePhase(id: 1, name: "Fundament",
                       focus: ["Regelmatig eten", "Voldoende drinken", "Dagstructuur ontwikkelen", "Kennismaken met de app"],
                       description: "Je legt de basis: drie maaltijden op vaste tijden, genoeg drinken en een herkenbaar dagritme.",
                       factCategories: [.voeding, .hydratatie, .gewoontes], minimumDays: 10),
        LifestylePhase(id: 2, name: "In beweging",
                       focus: ["Dagelijkse beweging", "Wandelen", "Minder lang stilzitten", "Kleine beweeggewoontes"],
                       description: "Beweging wordt een vast onderdeel van je dag, in kleine en haalbare stappen.",
                       factCategories: [.beweging, .gewoontes, .motivatie], minimumDays: 14),
        LifestylePhase(id: 3, name: "Gezonde keuzes",
                       focus: ["Bewustere voedingskeuzes", "Variatie", "Portiegroottes", "Gezonde routines"],
                       description: "Je kijkt bewuster naar wat en hoeveel je eet, zonder streng te worden.",
                       factCategories: [.voeding, .afvallen, .keuzes], minimumDays: 14),
        LifestylePhase(id: 4, name: "Volhouden",
                       focus: ["Consistentie", "Omgaan met moeilijke dagen", "Gezonde gewoontes versterken"],
                       description: "Je bouwt aan consistentie en leert omgaan met dagen die anders lopen.",
                       factCategories: [.motivatie, .gewoontes, .slaap], minimumDays: 21),
        LifestylePhase(id: 5, name: "Duurzame leefstijl",
                       focus: ["Langdurig volhouden", "Gezond gewicht", "Zelfstandigheid", "Gezonde routines behouden"],
                       description: "Je gezonde routines worden vanzelfsprekend. De app ondersteunt, jij bepaalt.",
                       factCategories: FactCategory.allCases, minimumDays: 0),
    ]

    static func phase(_ id: Int) -> LifestylePhase { phases[max(0, min(id - 1, phases.count - 1))] }

    /// Flexibel: een volgende fase wordt alleen voorgesteld na voldoende dagen én goede uitvoering.
    static func readyForNextPhase(currentPhase: Int, daysInPhase: Int, adherenceLast7Days: Double) -> Bool {
        guard currentPhase < phases.count else { return false }
        return daysInPhase >= phase(currentPhase).minimumDays && adherenceLast7Days >= 0.7
    }
}
