import Foundation
import Observation
import SwiftData
import UserNotifications

enum AppError: LocalizedError, Equatable {
    case noReplacement
    case cannotPostpone
    case invalidWeight
    case invalidSleep
    case invalidAmount
    case missingProfile
    case exportFailed(String)

    var errorDescription: String? {
        switch self {
        case .noReplacement: "Er is geen ander passend recept gevonden met jouw voorkeuren en allergieën."
        case .cannotPostpone: "Uitstellen lukt niet meer: dit zou te dicht op je bedtijd komen. Je kunt de activiteit ook overslaan."
        case .invalidWeight: "Vul een gewicht tussen 35 en 300 kg in."
        case .invalidSleep: "Controleer je slaaptijden: de slaapduur moet tussen 2 en 16 uur liggen."
        case .invalidAmount: "Vul een hoeveelheid tussen 10 en 2000 ml in."
        case .missingProfile: "Je profiel ontbreekt. Doorloop eerst de intake."
        case .exportFailed(let detail): "Exporteren is niet gelukt: \(detail)"
        }
    }
}

/// Centrale coördinator: verbindt de lokale opslag met de (pure) services en de meldingen.
@MainActor
@Observable
final class AppStore {
    @ObservationIgnored let container: ModelContainer
    @ObservationIgnored private let notifications: NotificationService?
    @ObservationIgnored private let clock: () -> Date
    @ObservationIgnored private var refreshTask: Task<Void, Never>?

    private(set) var profile: UserProfile?
    /// Wordt opgehoogd na elke wijziging zodat afgeleide schermen opnieuw renderen.
    private(set) var revision = 0
    var errorMessage: String?
    var focusActivityID: String?
    var newMilestone: MilestoneKind?
    var notificationStatus: UNAuthorizationStatus = .notDetermined

    var context: ModelContext { container.mainContext }
    var now: Date { clock() }
    var calendar: Calendar { .app }
    var todayKey: String { DayKey.key(for: now) }

    init(container: ModelContainer, notifications: NotificationService? = .shared, clock: @escaping () -> Date = Date.init) {
        self.container = container
        self.notifications = notifications
        self.clock = clock
        reloadProfile()
        notifications?.actionHandler = { [weak self] activityID, action in
            self?.handleNotificationAction(activityID: activityID, action: action)
        }
    }

    // MARK: - Basis

    func reloadProfile() {
        profile = fetch(FetchDescriptor<UserProfile>()).first
    }

    func save() {
        do {
            try context.save()
        } catch {
            errorMessage = "Opslaan is niet gelukt: \(error.localizedDescription)"
        }
        revision += 1
    }

    func fetch<T: PersistentModel>(_ descriptor: FetchDescriptor<T>) -> [T] {
        (try? context.fetch(descriptor)) ?? []
    }

    private func date(on day: Date, minutes: Int) -> Date {
        if minutes >= 1440 { return calendar.date(on: calendar.addingDays(1, to: day), minutes: minutes - 1440) }
        return calendar.date(on: day, minutes: minutes)
    }

    // MARK: - Onboarding en plan

    func currentWeight() -> Double? {
        fetch(FetchDescriptor<WeightEntry>(sortBy: [SortDescriptor(\.date, order: .reverse)])).first?.kg
    }

    func currentPlan() -> LifestylePlan? {
        guard let profile else { return nil }
        return EnergyService.makePlan(for: PlanInput(profile: profile, currentWeight: currentWeight()), now: now)
    }

    func completeOnboarding(profile newProfile: UserProfile, plan: LifestylePlan) {
        newProfile.calorieTarget = plan.calorieTarget
        if !newProfile.waterTargetCustomized { newProfile.waterTargetMl = plan.waterTargetMl }
        newProfile.planAccepted = true
        newProfile.onboardingCompleted = true
        newProfile.programStartDate = now
        newProfile.phaseStartDate = now
        newProfile.phase = 1
        if newProfile.modelContext == nil { context.insert(newProfile) }
        context.insert(WeightEntry(date: now, kg: newProfile.startWeightKg, note: "Startgewicht"))
        save()
        reloadProfile()
        generateMenu(weekStart: calendar.startOfWeek(for: now), approved: true)
        ensureDayPlans()
        Task {
            await requestNotificationPermission()
            await refreshNotifications()
        }
    }

    /// Bij openen van de app, terugkeren naar de voorgrond of een tijdzonewijziging.
    func refreshForToday(timeZoneChanged: Bool = false) async {
        reloadProfile()
        guard let profile, profile.onboardingCompleted else { return }
        let weekStart = calendar.startOfWeek(for: now)
        if menu(weekKey: DayKey.key(for: weekStart)) == nil {
            generateMenu(weekStart: weekStart, approved: false)
        }
        if calendar.component(.weekday, from: now) == profile.prepWeekday {
            let nextWeek = calendar.addingDays(7, to: weekStart)
            if menu(weekKey: DayKey.key(for: nextWeek)) == nil {
                generateMenu(weekStart: nextWeek, approved: false)
            }
        }
        if timeZoneChanged {
            for offset in 0..<3 { rebuildDayPlan(for: calendar.addingDays(offset, to: now)) }
        }
        ensureDayPlans()
        evaluateMilestones()
        if let notifications { notificationStatus = await notifications.authorizationStatus() }
        await refreshNotifications()
    }

    // MARK: - Weekmenu

    var currentWeekKey: String { DayKey.weekKey(for: now) }
    var nextWeekKey: String { DayKey.weekKey(for: calendar.addingDays(7, to: now)) }

    func menu(weekKey: String) -> WeekMenu? {
        fetch(FetchDescriptor<WeekMenu>(predicate: #Predicate { $0.weekKey == weekKey })).first
    }

    func meals(weekKey: String) -> [PlannedMeal] {
        fetch(FetchDescriptor<PlannedMeal>(predicate: #Predicate { $0.weekKey == weekKey }))
            .sorted { ($0.dayKey, $0.slot.sortOrder, $0.index) < ($1.dayKey, $1.slot.sortOrder, $1.index) }
    }

    func meals(dayKey: String) -> [PlannedMeal] {
        fetch(FetchDescriptor<PlannedMeal>(predicate: #Predicate { $0.dayKey == dayKey }))
            .sorted { ($0.slot.sortOrder, $0.index) < ($1.slot.sortOrder, $1.index) }
    }

    func preferences() -> FoodPreferences {
        var prefs = profile?.foodPreferences ?? FoodPreferences()
        prefs.dislikedRecipeIDs = Set(fetch(FetchDescriptor<RecipePreference>()).filter(\.disliked).map(\.recipeID))
        return prefs
    }

    /// Genereert (of vernieuwt) een weekmenu. Dagen in het verleden en afgeronde maaltijden blijven staan.
    @discardableResult
    func generateMenu(weekStart: Date, approved: Bool) -> WeekMenu? {
        guard let profile else { return nil }
        let weekKey = DayKey.key(for: weekStart)
        let seed = UInt64.random(in: 1...UInt64.max)
        let generated = MenuGenerator.generateWeek(weekStart: weekStart, calorieTarget: profile.calorieTarget,
                                                   preferences: preferences(), seed: seed)
        let menu = self.menu(weekKey: weekKey) ?? {
            let new = WeekMenu(weekKey: weekKey, calorieTarget: profile.calorieTarget, seed: Int(truncatingIfNeeded: seed))
            context.insert(new)
            return new
        }()
        menu.calorieTarget = profile.calorieTarget
        menu.seed = Int(truncatingIfNeeded: seed)
        menu.approved = approved
        menu.createdAt = now
        menu.warnings = generated.warnings

        let today = todayKey
        let existing = Dictionary(meals(weekKey: weekKey).map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        var keep = Set<String>()
        for day in generated.days {
            let dayIsLocked = day.dayKey < today
            for meal in day.meals {
                let id = "\(day.dayKey)-\(meal.slot.rawValue)-\(meal.index)"
                keep.insert(id)
                if let current = existing[id] {
                    guard !dayIsLocked && !current.completed else { continue }
                    current.recipeID = meal.recipeID
                    current.portion = meal.portion
                } else if !dayIsLocked {
                    context.insert(PlannedMeal(weekKey: weekKey, dayKey: day.dayKey, slot: meal.slot, index: meal.index,
                                               recipeID: meal.recipeID, portion: meal.portion))
                }
            }
        }
        for (id, meal) in existing where !keep.contains(id) && meal.dayKey >= today && !meal.completed {
            context.delete(meal)
        }
        save()
        if approved { rebuildShoppingList(weekKey: weekKey) }
        for day in generated.days where day.dayKey >= today {
            if let date = DayKey.date(from: day.dayKey), activities(dayKey: day.dayKey).isEmpty == false {
                rebuildDayPlan(for: date)
            }
        }
        scheduleNotificationRefresh()
        return menu
    }

    func approveMenu(weekKey: String) {
        guard let menu = menu(weekKey: weekKey) else { return }
        menu.approved = true
        save()
        rebuildShoppingList(weekKey: weekKey)
    }

    func weekUsage(weekKey: String) -> [String: Int] {
        meals(weekKey: weekKey).reduce(into: [:]) { $0[$1.recipeID, default: 0] += 1 }
    }

    /// Vervangt een maaltijd. Bij "Dit lust ik niet" wordt het recept onthouden en overal in de komende dagen vervangen.
    @discardableResult
    func replaceMeal(_ meal: PlannedMeal, dislike: Bool) throws -> String {
        guard let current = meal.recipe else { throw AppError.noReplacement }
        if dislike {
            let id = current.id
            let pref = fetch(FetchDescriptor<RecipePreference>(predicate: #Predicate { $0.recipeID == id })).first ?? {
                let new = RecipePreference(recipeID: id)
                context.insert(new)
                return new
            }()
            pref.disliked = true
        }
        let prefs = preferences()
        let targets: [PlannedMeal]
        if dislike {
            let all = meals(weekKey: currentWeekKey) + meals(weekKey: nextWeekKey)
            targets = all.filter { $0.recipeID == current.id && $0.dayKey >= todayKey && !$0.completed }
        } else {
            targets = [meal]
        }
        let dayRecipes = Set(meals(dayKey: meal.dayKey).map(\.recipeID))
        guard let result = MenuGenerator.replacement(
            for: current, portion: meal.portion, preferences: prefs, excluding: dayRecipes,
            weekUsage: weekUsage(weekKey: meal.weekKey), seed: UInt64.random(in: 1...UInt64.max)) else {
            save()
            throw AppError.noReplacement
        }
        let (replacement, portion) = result
        var affectedWeeks = Set<String>()
        for target in targets {
            target.recipeID = replacement.id
            target.portion = portion
            affectedWeeks.insert(target.weekKey)
            for activity in activities(dayKey: target.dayKey) where activity.linkedMealID == target.id {
                activity.title = "\(target.slot.label): \(replacement.name)"
            }
        }
        save()
        for week in affectedWeeks where menu(weekKey: week)?.approved == true {
            rebuildShoppingList(weekKey: week)
        }
        scheduleNotificationRefresh()
        return replacement.name
    }

    func setMealCompleted(_ meal: PlannedMeal, _ completed: Bool) {
        if let activity = activities(dayKey: meal.dayKey).first(where: { $0.linkedMealID == meal.id }) {
            setStatus(activity, completed ? .afgerond : .gepland)
        } else {
            meal.completed = completed
            save()
        }
    }

    /// Past alleen de portiegroottes van komende dagen aan (recepten blijven gelijk).
    func rescalePortions(weekKey: String) {
        guard let profile else { return }
        let target = Double(profile.calorieTarget)
        let grouped = Dictionary(grouping: meals(weekKey: weekKey).filter { $0.dayKey >= todayKey && !$0.completed }, by: \.dayKey)
        for (_, dayMeals) in grouped {
            let main = dayMeals.filter { $0.slot != .tussendoor }
            let base = main.compactMap { $0.recipe?.nutrition.kcal }.reduce(0, +)
            guard base > 0 else { continue }
            let factor = MenuGenerator.roundPortion(target * MenuGenerator.mainMealShare / base)
            main.forEach { $0.portion = factor }
        }
        menu(weekKey: weekKey)?.calorieTarget = profile.calorieTarget
        save()
        if menu(weekKey: weekKey)?.approved == true { rebuildShoppingList(weekKey: weekKey) }
    }

    /// Maaltijden in de komende dagen die niet meer passen bij de (gewijzigde) voorkeuren.
    func conflictingMeals() -> [PlannedMeal] {
        let prefs = preferences()
        let upcoming = (meals(weekKey: currentWeekKey) + meals(weekKey: nextWeekKey))
            .filter { $0.dayKey >= todayKey && !$0.completed }
        let conflictIDs = Set(RecipeService.conflicts(recipeIDs: upcoming.map(\.recipeID), preferences: prefs))
        return upcoming.filter { conflictIDs.contains($0.recipeID) }
    }

    func replaceConflictingMeals() -> Int {
        var replaced = 0
        for meal in conflictingMeals() {
            if (try? replaceMeal(meal, dislike: false)) != nil { replaced += 1 }
        }
        return replaced
    }

    // MARK: - Boodschappen en voorraad

    func shoppingItems(weekKey: String) -> [ShoppingItem] {
        fetch(FetchDescriptor<ShoppingItem>(predicate: #Predicate { $0.weekKey == weekKey }))
            .sorted { ($0.categoryRaw, $0.name) < ($1.categoryRaw, $1.name) }
    }

    func pantryItems() -> [PantryItem] {
        fetch(FetchDescriptor<PantryItem>(sortBy: [SortDescriptor(\.name)]))
    }

    func rebuildShoppingList(weekKey: String) {
        guard let profile else { return }
        let today = todayKey
        let relevant = meals(weekKey: weekKey).filter { $0.dayKey >= today && !$0.completed }
        let totals = ShoppingListService.aggregate(meals: relevant.map { ($0.recipeID, $0.portion) }, persons: profile.persons)
        var pantry: [String: Double?] = [:]
        for item in pantryItems() { pantry[item.ingredientID] = .some(item.grams) }
        let lines = ShoppingListService.buildList(totals: totals, pantry: pantry)

        let existing = shoppingItems(weekKey: weekKey).filter { !$0.isManual }
        let byID = Dictionary(existing.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        var keep = Set<String>()
        for line in lines {
            let id = "\(weekKey)-\(line.ingredientID)"
            keep.insert(id)
            if let item = byID[id] {
                if line.grams > item.grams + 1 { item.checked = false } // er is meer nodig dan al afgevinkt
                item.grams = line.grams
                item.amountText = line.amountText
                item.note = line.note
                item.name = line.name
            } else {
                context.insert(ShoppingItem(id: id, weekKey: weekKey, ingredientID: line.ingredientID, name: line.name,
                                            grams: line.grams, amountText: line.amountText, category: line.category,
                                            isManual: false, note: line.note))
            }
        }
        for item in existing where !keep.contains(item.id) { context.delete(item) }
        save()
    }

    func addManualItem(name: String, amount: String, category: ShoppingCategory, weekKey: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        context.insert(ShoppingItem(id: "\(weekKey)-manual-\(UUID().uuidString)", weekKey: weekKey, ingredientID: nil,
                                    name: trimmed, grams: 0, amountText: amount, category: category, isManual: true))
        save()
    }

    func toggle(_ item: ShoppingItem) {
        item.checked.toggle()
        save()
    }

    func delete(_ item: ShoppingItem) {
        context.delete(item)
        save()
    }

    func setPantry(ingredientID: String, grams: Double?) {
        guard let ingredient = IngredientDatabase.ingredient(id: ingredientID) else { return }
        if let existing = fetch(FetchDescriptor<PantryItem>(predicate: #Predicate { $0.ingredientID == ingredientID })).first {
            existing.grams = grams
            existing.updatedAt = now
        } else {
            context.insert(PantryItem(ingredientID: ingredientID, name: ingredient.name, grams: grams))
        }
        save()
        refreshApprovedShoppingLists()
    }

    func removePantry(_ item: PantryItem) {
        context.delete(item)
        save()
        refreshApprovedShoppingLists()
    }

    private func refreshApprovedShoppingLists() {
        for week in [currentWeekKey, nextWeekKey] where menu(weekKey: week)?.approved == true {
            rebuildShoppingList(weekKey: week)
        }
    }

    // MARK: - Dagplanning

    func activities(dayKey: String) -> [DayActivity] {
        fetch(FetchDescriptor<DayActivity>(predicate: #Predicate { $0.dayKey == dayKey }, sortBy: [SortDescriptor(\.scheduledAt)]))
    }

    func movementTarget(on date: Date) -> Int {
        guard let profile else { return 0 }
        return MovementPlanner.dailyMinutes(level: profile.activityLevel, goal: profile.movementGoalMinutes, phase: profile.phase,
                                            programDays: max(0, calendar.daysBetween(profile.programStartDate, date)))
    }

    func ensureDayPlans(days: Int = 3) {
        for offset in 0..<days {
            let date = calendar.addingDays(offset, to: now)
            if activities(dayKey: DayKey.key(for: date)).isEmpty { rebuildDayPlan(for: date) }
        }
    }

    /// Bouwt (of actualiseert) de dagplanning. Afgeronde, overgeslagen en uitgestelde activiteiten blijven behouden.
    func rebuildDayPlan(for date: Date) {
        guard let profile, profile.onboardingCompleted else { return }
        let dayKey = DayKey.key(for: date)
        let weekday = calendar.component(.weekday, from: date)
        let mealRefs = meals(dayKey: dayKey).map { MealRef(id: $0.id, slot: $0.slot, index: $0.index, recipeName: $0.recipe?.name ?? "Maaltijd") }
        let options = DayPlanOptions(waterTargetMl: profile.waterTargetMl, movementMinutes: movementTarget(on: date),
                                     isWeighDay: weekday == profile.weighWeekday, isPrepDay: weekday == profile.prepWeekday,
                                     reflectionEnabled: profile.reflectionEnabled, hasMovementLimitation: profile.hasMovementLimitation)
        let planned = DayPlanner.plan(dayKey: dayKey, rhythm: RhythmSettings(profile: profile, date: date), meals: mealRefs, options: options)

        let existing = activities(dayKey: dayKey)
        let byID = Dictionary(existing.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        var keep = Set<String>()
        for item in planned {
            keep.insert(item.id)
            let time = self.date(on: date, minutes: item.minutes)
            if let activity = byID[item.id] {
                if activity.status == .gepland {
                    activity.scheduledAt = time
                    activity.plannedAt = time
                }
                activity.title = item.title
                activity.detail = item.detail
                activity.waterMl = item.waterMl
                activity.movementMinutes = item.movementMinutes
                activity.linkedMealID = item.linkedMealID
            } else {
                context.insert(DayActivity(id: item.id, dayKey: dayKey, scheduledAt: time, title: item.title, detail: item.detail,
                                           category: item.category, reminder: true, linkedMealID: item.linkedMealID,
                                           waterMl: item.waterMl, movementMinutes: item.movementMinutes))
            }
        }
        for activity in existing where !keep.contains(activity.id) && activity.status == .gepland {
            context.delete(activity)
        }
        save()
    }

    /// Na wijzigingen in profiel of instellingen: planning van vandaag en de komende dagen bijwerken.
    func profileDidChange() {
        save()
        for offset in 0..<3 { rebuildDayPlan(for: calendar.addingDays(offset, to: now)) }
        scheduleNotificationRefresh()
    }

    func setStatus(_ activity: DayActivity, _ status: ActivityStatus) {
        let wasCompleted = activity.status == .afgerond
        activity.status = status
        let isCompleted = status == .afgerond
        activity.completedAt = isCompleted ? now : nil

        if isCompleted && !wasCompleted {
            if let mealID = activity.linkedMealID, let meal = meals(dayKey: activity.dayKey).first(where: { $0.id == mealID }) {
                meal.completed = true
            }
            if activity.waterMl > 0 {
                context.insert(WaterEntry(date: now, ml: activity.waterMl, isWater: true, sourceActivityID: activity.id))
            }
            if activity.movementMinutes > 0 {
                let type: MovementType = activity.movementMinutes <= 5 ? .beweegpauze : .wandelen
                context.insert(MovementEntry(date: now, minutes: activity.movementMinutes, type: type, sourceActivityID: activity.id))
            }
        } else if wasCompleted && !isCompleted {
            if let mealID = activity.linkedMealID, let meal = meals(dayKey: activity.dayKey).first(where: { $0.id == mealID }) {
                meal.completed = false
            }
            let id: String? = activity.id
            fetch(FetchDescriptor<WaterEntry>(predicate: #Predicate { $0.sourceActivityID == id })).forEach { context.delete($0) }
            fetch(FetchDescriptor<MovementEntry>(predicate: #Predicate { $0.sourceActivityID == id })).forEach { context.delete($0) }
        }
        save()
        if isCompleted { evaluateMilestones() }
        scheduleNotificationRefresh()
    }

    func postpone(_ activity: DayActivity, minutes: Int) throws {
        let others = activities(dayKey: activity.dayKey).filter { $0.id != activity.id }
        let bed = others.first(where: { $0.category == .slapen })?.scheduledAt
            ?? calendar.date(on: activity.scheduledAt, minutes: 23 * 60 + 30)
        let base = max(activity.scheduledAt, now)
        guard let newTime = DayPlanner.postponedTime(from: base, by: minutes, otherTimes: others.map(\.scheduledAt), bedTime: bed) else {
            throw AppError.cannotPostpone
        }
        activity.scheduledAt = newTime
        activity.status = .uitgesteld
        save()
        scheduleNotificationRefresh()
    }

    /// Huidige activiteit (de meest recente openstaande, tot 90 minuten geleden) en de eerstvolgende.
    func currentAndNext(dayKey: String) -> (current: DayActivity?, next: DayActivity?) {
        let open = activities(dayKey: dayKey).filter { $0.status.isOpen }
        let reference = now
        let current = open.last { $0.scheduledAt <= reference && reference.timeIntervalSince($0.scheduledAt) <= 90 * 60 }
        let next = open.first { $0.scheduledAt > reference }
        return (current, next)
    }

    // MARK: - Water, beweging, gewicht, slaap

    func waterEntries(dayKey: String) -> [WaterEntry] {
        fetch(FetchDescriptor<WaterEntry>(predicate: #Predicate { $0.dayKey == dayKey }, sortBy: [SortDescriptor(\.date)]))
    }

    func waterTotal(dayKey: String, onlyWater: Bool = false) -> Int {
        waterEntries(dayKey: dayKey).filter { !onlyWater || $0.isWater }.reduce(0) { $0 + $1.ml }
    }

    func addWater(ml: Int, isWater: Bool = true) throws {
        guard (10...2000).contains(ml) else { throw AppError.invalidAmount }
        context.insert(WaterEntry(date: now, ml: ml, isWater: isWater))
        save()
        evaluateMilestones()
    }

    func deleteWater(_ entry: WaterEntry) {
        if let sourceID = entry.sourceActivityID,
           let activity = activities(dayKey: entry.dayKey).first(where: { $0.id == sourceID }) {
            activity.status = .gepland
            activity.completedAt = nil
        }
        context.delete(entry)
        save()
    }

    func movementEntries(dayKey: String) -> [MovementEntry] {
        fetch(FetchDescriptor<MovementEntry>(predicate: #Predicate { $0.dayKey == dayKey }, sortBy: [SortDescriptor(\.date)]))
    }

    func movementTotal(dayKey: String) -> Int { movementEntries(dayKey: dayKey).reduce(0) { $0 + $1.minutes } }

    func addMovement(minutes: Int, type: MovementType, date: Date? = nil) {
        guard minutes > 0 && minutes <= 600 else { errorMessage = "Vul een duur tussen 1 en 600 minuten in."; return }
        context.insert(MovementEntry(date: date ?? now, minutes: minutes, type: type))
        save()
        evaluateMilestones()
    }

    func deleteMovement(_ entry: MovementEntry) {
        if let sourceID = entry.sourceActivityID,
           let activity = activities(dayKey: entry.dayKey).first(where: { $0.id == sourceID }) {
            activity.status = .gepland
            activity.completedAt = nil
        }
        context.delete(entry)
        save()
    }

    func addWeight(kg: Double, date: Date? = nil) throws {
        guard (35...300).contains(kg) else { throw AppError.invalidWeight }
        let when = date ?? now
        context.insert(WeightEntry(date: when, kg: kg))
        if let activity = activities(dayKey: DayKey.key(for: when)).first(where: { $0.category == .wegen && $0.status.isOpen }) {
            activity.status = .afgerond
            activity.completedAt = now
        }
        save()
        evaluateMilestones()
        if profile?.healthKitEnabled == true {
            Task { try? await HealthService.shared.saveWeight(kg: kg, date: when) }
        }
    }

    func deleteWeight(_ entry: WeightEntry) {
        context.delete(entry)
        save()
    }

    func weightEntries() -> [WeightEntry] {
        fetch(FetchDescriptor<WeightEntry>(sortBy: [SortDescriptor(\.date)]))
    }

    func saveSleep(bedTime: Date, wakeTime: Date) throws {
        let hours = wakeTime.timeIntervalSince(bedTime) / 3600
        guard hours >= 2 && hours <= 16 else { throw AppError.invalidSleep }
        let key = DayKey.key(for: wakeTime)
        if let existing = fetch(FetchDescriptor<SleepEntry>(predicate: #Predicate { $0.dayKey == key })).first {
            existing.bedTime = bedTime
            existing.wakeTime = wakeTime
        } else {
            context.insert(SleepEntry(bedTime: bedTime, wakeTime: wakeTime))
        }
        save()
    }

    func sleepEntries() -> [SleepEntry] {
        fetch(FetchDescriptor<SleepEntry>(sortBy: [SortDescriptor(\.wakeTime)]))
    }

    // MARK: - Reflectie

    func reflection(dayKey: String) -> Reflection? {
        fetch(FetchDescriptor<Reflection>(predicate: #Predicate { $0.dayKey == dayKey })).first
    }

    func saveReflection(dayKey: String, rating: DayRating, mood: Mood, improvement: String) {
        let date = DayKey.date(from: dayKey) ?? now
        let workday = profile?.isWorkday(date) ?? false
        if let existing = reflection(dayKey: dayKey) {
            existing.dayRatingRaw = rating.rawValue
            existing.moodRaw = mood.rawValue
            existing.improvement = improvement
        } else {
            context.insert(Reflection(dayKey: dayKey, rating: rating, mood: mood, improvement: improvement, isWorkday: workday))
        }
        if let activity = activities(dayKey: dayKey).first(where: { $0.category == .reflectie && $0.status.isOpen }) {
            activity.status = .afgerond
            activity.completedAt = now
        }
        save()
        evaluateMilestones()
        scheduleNotificationRefresh()
    }

    func reflections() -> [Reflection] {
        fetch(FetchDescriptor<Reflection>(sortBy: [SortDescriptor(\.dayKey)]))
    }

    func reflectionInsights() -> [String] {
        let points = reflections().map { r in
            ReflectionPoint(isWorkday: r.isWorkday, mood: r.mood, rating: r.rating, movementMinutes: movementTotal(dayKey: r.dayKey))
        }
        return InsightService.insights(points)
    }

    // MARK: - Statistieken

    func dayStats(dayKey: String) -> DayStats {
        let acts = activities(dayKey: dayKey)
        let date = DayKey.date(from: dayKey) ?? now
        let relevant = acts.filter { $0.category != .slapen }
        return DayStats(
            dayKey: dayKey,
            plannedActivities: relevant.count,
            completedActivities: relevant.filter { $0.status == .afgerond }.count,
            mainMealsCompleted: meals(dayKey: dayKey).filter { $0.slot != .tussendoor && $0.completed }.count,
            waterMl: waterTotal(dayKey: dayKey),
            waterTargetMl: profile?.waterTargetMl ?? 1500,
            movementMinutes: movementTotal(dayKey: dayKey),
            movementTargetMinutes: movementTarget(on: date),
            reflectionDone: reflection(dayKey: dayKey) != nil,
            bedtimeKept: acts.contains { $0.category == .slapen && $0.status == .afgerond }
        )
    }

    /// Statistieken van de afgelopen `days` dagen (oudste eerst), exclusief vandaag.
    func previousDayStats(days: Int) -> [DayStats] {
        guard let start = profile?.programStartDate else { return [] }
        return (1...max(1, days)).reversed().compactMap { (offset: Int) -> DayStats? in
            let date = calendar.addingDays(-offset, to: now)
            guard calendar.startOfDay(for: date) >= calendar.startOfDay(for: start) else { return nil }
            return dayStats(dayKey: DayKey.key(for: date))
        }
    }

    func adherenceLast7Days() -> Double {
        let stats = previousDayStats(days: 7)
        let planned = stats.reduce(0) { $0 + $1.plannedActivities }
        guard planned > 0 else { return 0 }
        return Double(stats.reduce(0) { $0 + $1.completedActivities }) / Double(planned)
    }

    func motivationText() -> String {
        MotivationService.message(today: dayStats(dayKey: todayKey), previousDays: previousDayStats(days: 7),
                                  newMilestone: newMilestone?.title)
    }

    // MARK: - Weetjes

    func factStates() -> [FactState] { fetch(FetchDescriptor<FactState>()) }

    func factOfToday() -> HealthFact? {
        let states = factStates()
        var shown: [String: String] = [:]
        for state in states { if let day = state.shownDayKey { shown[state.factID] = day } }
        guard let fact = FactService.factOfTheDay(dayKey: todayKey, phase: profile?.phase ?? 1, shownOn: shown) else { return nil }
        if shown[fact.id] != todayKey {
            let state = states.first { $0.factID == fact.id } ?? {
                let new = FactState(factID: fact.id)
                context.insert(new)
                return new
            }()
            state.shownDayKey = todayKey
            try? context.save()
        }
        return fact
    }

    func isFavorite(factID: String) -> Bool {
        factStates().first { $0.factID == factID }?.favorite ?? false
    }

    func toggleFavorite(factID: String) {
        let state = factStates().first { $0.factID == factID } ?? {
            let new = FactState(factID: factID)
            context.insert(new)
            return new
        }()
        state.favorite.toggle()
        save()
    }

    // MARK: - Mijlpalen en fases

    func milestones() -> [Milestone] {
        fetch(FetchDescriptor<Milestone>(sortBy: [SortDescriptor(\.achievedAt)]))
    }

    func evaluateMilestones() {
        guard let profile else { return }
        let allActivities = fetch(FetchDescriptor<DayActivity>())
        var active = Set(allActivities.filter { $0.status == .afgerond }.map(\.dayKey))
        active.formUnion(fetch(FetchDescriptor<WaterEntry>()).map(\.dayKey))
        let waterByDay = Dictionary(grouping: fetch(FetchDescriptor<WaterEntry>()), by: \.dayKey).mapValues { $0.reduce(0) { $0 + $1.ml } }
        let weekly = ProgressAnalyzer.weeklyAverages(weightEntries().map { ($0.date, $0.kg) })
        let input = MilestoneInput(
            todayKey: todayKey,
            programDays: calendar.daysBetween(profile.programStartDate, now),
            activeDayKeys: active,
            completedMovementSessions: allActivities.filter { $0.category == .bewegen && $0.status == .afgerond && $0.movementMinutes >= 10 }.count
                + fetch(FetchDescriptor<MovementEntry>()).filter { $0.sourceActivityID == nil && $0.minutes >= 10 }.count,
            reflections: fetch(FetchDescriptor<Reflection>()).count,
            waterGoalDays: waterByDay.values.filter { $0 >= profile.waterTargetMl }.count,
            startWeight: profile.startWeightKg,
            latestWeeklyAverage: weekly.last?.average
        )
        let achieved = MilestoneService.achieved(input)
        let existing = Set(milestones().map(\.key))
        let new = achieved.filter { !existing.contains($0.rawValue) }.sorted { $0.rawValue < $1.rawValue }
        guard !new.isEmpty else { return }
        for kind in new { context.insert(Milestone(key: kind.rawValue, achievedAt: now)) }
        newMilestone = new.first
        save()
    }

    func phaseAdvanceSuggested() -> Bool {
        guard let profile else { return false }
        return PhaseService.readyForNextPhase(currentPhase: profile.phase,
                                              daysInPhase: calendar.daysBetween(profile.phaseStartDate, now),
                                              adherenceLast7Days: adherenceLast7Days())
    }

    func setPhase(_ phase: Int) {
        guard let profile else { return }
        profile.phase = max(1, min(phase, PhaseService.phases.count))
        profile.phaseStartDate = now
        profileDidChange()
    }

    // MARK: - Meldingen

    func requestNotificationPermission() async {
        guard let notifications else { return }
        _ = await notifications.requestAuthorization()
        notificationStatus = await notifications.authorizationStatus()
    }

    func scheduleNotificationRefresh() {
        refreshTask?.cancel()
        refreshTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 400_000_000)
            guard !Task.isCancelled else { return }
            await self?.refreshNotifications()
        }
    }

    /// Rolling scheduling: plant meldingen voor vandaag en de komende twee dagen opnieuw in.
    func refreshNotifications() async {
        guard let notifications, let profile, profile.onboardingCompleted else { return }
        ensureDayPlans()
        var snapshots: [ActivitySnapshot] = []
        var motivation: [(date: Date, text: String)] = []
        var quiet: [DateInterval] = []
        for offset in -1..<3 {
            let day = calendar.addingDays(offset, to: now)
            let key = DayKey.key(for: day)
            if offset >= 0 {
                let dayMeals = meals(dayKey: key)
                for activity in activities(dayKey: key) {
                    var mealName = activity.linkedMealID.flatMap { id in dayMeals.first { $0.id == id }?.recipe?.name }
                    if activity.category == .opstaan {
                        mealName = dayMeals.first { $0.slot == .ontbijt }?.recipe?.name
                    }
                    snapshots.append(ActivitySnapshot(id: activity.id, dayKey: key, date: activity.scheduledAt, title: activity.title,
                                                      category: activity.category, status: activity.status, reminder: activity.reminder,
                                                      waterMl: activity.waterMl, mealName: mealName))
                }
                let text = offset == 0 ? motivationText() : MotivationService.general[Int(key.stableHash % UInt64(MotivationService.general.count))]
                motivation.append((date(on: day, minutes: 15 * 60 + 45), text))
            }
            if profile.quietHoursEnabled {
                let start = date(on: day, minutes: profile.bedMinutes(on: day) - 30 + (profile.bedMinutes(on: day) < profile.wakeMinutes(on: day) ? 1440 : 0))
                let nextDay = calendar.addingDays(1, to: day)
                let end = date(on: nextDay, minutes: profile.wakeMinutes(on: nextDay))
                if end > start { quiet.append(DateInterval(start: start, end: end)) }
            }
        }
        let fallbackDay = calendar.addingDays(3, to: now)
        let fallback = date(on: fallbackDay, minutes: profile.wakeMinutes(on: fallbackDay) + 30)
        let specs = NotificationPlanner.specs(activities: snapshots, now: now, settings: NotificationSettings(profile: profile),
                                              firstName: profile.firstName, quietWindows: quiet, motivation: motivation,
                                              fallbackDate: fallback)
        await notifications.apply(specs)
        notificationStatus = await notifications.authorizationStatus()
    }

    func handleNotificationAction(activityID: String, action: String) {
        guard let activity = fetch(FetchDescriptor<DayActivity>(predicate: #Predicate { $0.id == activityID })).first else { return }
        switch action {
        case NotificationActionID.done:
            setStatus(activity, .afgerond)
        case NotificationActionID.later:
            do { try postpone(activity, minutes: 15) } catch { errorMessage = error.localizedDescription }
        default:
            focusActivityID = activityID
        }
    }

    // MARK: - Export en verwijderen

    func exportData() throws -> URL {
        let iso = ISO8601DateFormatter()
        func d(_ date: Date?) -> Any { date.map { iso.string(from: $0) } ?? NSNull() }
        var root: [String: Any] = ["app": "iedere dag beter", "exportedAt": iso.string(from: now), "version": 1]
        if let p = profile {
            root["profile"] = [
                "firstName": p.firstName, "birthDate": d(p.birthDate), "heightCm": p.heightCm, "startWeightKg": p.startWeightKg,
                "targetWeightKg": p.targetWeightKg, "sex": p.sexRaw, "targetDate": d(p.targetDate), "workdays": p.workdays,
                "wakeMinutes": p.wakeMinutes, "bedMinutes": p.bedMinutes, "weekendWakeMinutes": p.weekendWakeMinutes,
                "weekendBedMinutes": p.weekendBedMinutes, "workStartMinutes": p.workStartMinutes, "workEndMinutes": p.workEndMinutes,
                "lunchStartMinutes": p.lunchStartMinutes, "activityLevel": p.activityLevelRaw, "workType": p.workTypeRaw,
                "allergens": p.allergenRaws, "diets": p.dietRaws, "dislikedIngredients": p.dislikedIngredientIDs,
                "likedFoods": p.likedFoods, "persons": p.persons, "calorieTarget": p.calorieTarget, "waterTargetMl": p.waterTargetMl,
                "phase": p.phase, "programStartDate": d(p.programStartDate),
                "health": ["nutritionCondition": p.hasNutritionCondition, "relevantMedication": p.usesRelevantMedication,
                           "movementLimitation": p.hasMovementLimitation, "pregnantOrBreastfeeding": p.isPregnantOrBreastfeeding,
                           "eatingDisorderHistory": p.hasEatingDisorderHistory, "fluidRestriction": p.hasFluidRestriction,
                           "notes": p.healthNotes] as [String: Any],
            ] as [String: Any]
        }
        root["weights"] = weightEntries().map { e -> [String: Any] in ["date": d(e.date), "kg": e.kg, "note": e.note] }
        root["water"] = fetch(FetchDescriptor<WaterEntry>(sortBy: [SortDescriptor(\.date)])).map { e -> [String: Any] in
            ["date": d(e.date), "ml": e.ml, "isWater": e.isWater]
        }
        root["movement"] = fetch(FetchDescriptor<MovementEntry>(sortBy: [SortDescriptor(\.date)])).map { e -> [String: Any] in
            ["date": d(e.date), "minutes": e.minutes, "type": e.typeRaw]
        }
        root["sleep"] = sleepEntries().map { e -> [String: Any] in ["bedTime": d(e.bedTime), "wakeTime": d(e.wakeTime)] }
        root["reflections"] = reflections().map { e -> [String: Any] in
            ["day": e.dayKey, "rating": e.dayRatingRaw, "mood": e.moodRaw, "improvement": e.improvement]
        }
        root["meals"] = fetch(FetchDescriptor<PlannedMeal>()).sorted { $0.id < $1.id }.map { e -> [String: Any] in
            ["day": e.dayKey, "slot": e.slotRaw, "recipe": e.recipe?.name ?? e.recipeID, "portion": e.portion, "completed": e.completed]
        }
        root["activities"] = fetch(FetchDescriptor<DayActivity>(sortBy: [SortDescriptor(\.scheduledAt)])).map { e -> [String: Any] in
            ["id": e.id, "time": d(e.scheduledAt), "title": e.title, "category": e.categoryRaw, "status": e.statusRaw]
        }
        root["pantry"] = pantryItems().map { e -> [String: Any] in
            ["ingredient": e.name, "grams": e.grams.map { $0 as Any } ?? NSNull()]
        }
        root["milestones"] = milestones().map { e -> [String: Any] in ["key": e.key, "achievedAt": d(e.achievedAt)] }
        root["dislikedRecipes"] = fetch(FetchDescriptor<RecipePreference>()).filter(\.disliked).map(\.recipeID)

        do {
            let data = try JSONSerialization.data(withJSONObject: root, options: [.prettyPrinted, .sortedKeys])
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("iedere-dag-beter-export-\(todayKey).json")
            try data.write(to: url, options: [.atomic, .completeFileProtection])
            return url
        } catch {
            throw AppError.exportFailed(error.localizedDescription)
        }
    }

    func deleteAllData() {
        do {
            try context.delete(model: DayActivity.self)
            try context.delete(model: PlannedMeal.self)
            try context.delete(model: WeekMenu.self)
            try context.delete(model: WaterEntry.self)
            try context.delete(model: MovementEntry.self)
            try context.delete(model: WeightEntry.self)
            try context.delete(model: SleepEntry.self)
            try context.delete(model: Reflection.self)
            try context.delete(model: ShoppingItem.self)
            try context.delete(model: PantryItem.self)
            try context.delete(model: FactState.self)
            try context.delete(model: Milestone.self)
            try context.delete(model: RecipePreference.self)
            try context.delete(model: UserProfile.self)
            try context.save()
        } catch {
            errorMessage = "Verwijderen is niet volledig gelukt: \(error.localizedDescription)"
        }
        notifications?.removeAll()
        newMilestone = nil
        focusActivityID = nil
        profile = nil
        revision += 1
    }
}
