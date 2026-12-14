import Foundation
import SwiftData
import Testing
@testable import IedereDagBeter

// MARK: 8. Dagplanning

@Suite("Dagplanning")
struct DayPlannerTests {
    let workday = RhythmSettings(wakeMinutes: 7 * 60, bedMinutes: 22 * 60 + 30, isWorkday: true, workStartMinutes: 8 * 60 + 30,
                                 workEndMinutes: 17 * 60, lunchStartMinutes: 12 * 60 + 30, lunchDurationMinutes: 45, workType: .zittend)
    let meals = [
        MealRef(id: "m1", slot: .ontbijt, index: 0, recipeName: "Havermout met banaan"),
        MealRef(id: "m2", slot: .lunch, index: 0, recipeName: "Salade met kip"),
        MealRef(id: "m3", slot: .avondeten, index: 0, recipeName: "Zalm met rijst"),
        MealRef(id: "m4", slot: .tussendoor, index: 0, recipeName: "Een appel"),
    ]
    let options = DayPlanOptions(waterTargetMl: 2000, movementMinutes: 30, isWeighDay: true, isPrepDay: false, reflectionEnabled: true)

    @Test func planIsChronologicalWithUniqueIDs() {
        let plan = DayPlanner.plan(dayKey: "2026-12-14", rhythm: workday, meals: meals, options: options)
        #expect(plan.map(\.minutes) == plan.map(\.minutes).sorted())
        #expect(Set(plan.map(\.id)).count == plan.count)
        #expect(plan.first?.category == .opstaan)
        #expect(plan.last?.category == .slapen)
    }

    @Test func mealsAtLogicalTimes() {
        let plan = DayPlanner.plan(dayKey: "2026-12-14", rhythm: workday, meals: meals, options: options)
        #expect(plan.first { $0.category == .ontbijt }?.minutes == 7 * 60 + 30)
        #expect(plan.first { $0.category == .lunch }?.minutes == 12 * 60 + 30)
        #expect(plan.first { $0.category == .avondeten }?.minutes == 18 * 60)
        #expect(plan.first { $0.category == .wegen } != nil)
    }

    @Test func noWaterRemindersLateInTheEvening() {
        let plan = DayPlanner.plan(dayKey: "2026-12-14", rhythm: workday, meals: meals, options: options)
        let water = plan.filter { $0.category == .water }
        #expect(!water.isEmpty)
        #expect(water.allSatisfy { $0.minutes <= 22 * 60 + 30 - 120 + 10 })
        let total = plan.reduce(0) { $0 + $1.waterMl }
        #expect(total >= 1500 && total <= 2600)
    }

    @Test func activitiesDoNotCollide() {
        let plan = DayPlanner.plan(dayKey: "2026-12-14", rhythm: workday, meals: meals, options: options)
        let flexible = plan.filter { ![.opstaan, .slapen, .ontbijt, .lunch, .avondeten].contains($0.category) }
        for item in flexible {
            let others = plan.filter { $0.id != item.id }
            #expect(others.allSatisfy { abs($0.minutes - item.minutes) >= DayPlanner.minimumGap }, "\(item.title) botst")
        }
    }

    @Test func movementPlannedAroundWork() {
        let plan = DayPlanner.plan(dayKey: "2026-12-14", rhythm: workday, meals: meals, options: options)
        let movement = plan.filter { $0.category == .bewegen }
        #expect(movement.contains { $0.title.hasPrefix("Lunchwandeling") })
        #expect(movement.contains { $0.title == "Beweegpauze" })
        #expect(movement.filter { $0.title != "Beweegpauze" }.reduce(0) { $0 + $1.movementMinutes } == 30)
    }

    @Test func freeDayUsesWeekendRhythm() {
        let free = RhythmSettings(wakeMinutes: 8 * 60 + 30, bedMinutes: 23 * 60, isWorkday: false)
        let plan = DayPlanner.plan(dayKey: "2026-12-19", rhythm: free, meals: meals, options: options)
        #expect(plan.first { $0.category == .ontbijt }?.minutes == 9 * 60)
        #expect(!plan.contains { $0.title == "Beweegpauze" })
    }

    @Test func postponeAvoidsConflictsAndBedtime() {
        let base = Calendar.app.date(on: Date(), minutes: 15 * 60)
        let other = base.addingTimeInterval(15 * 60)
        let bed = Calendar.app.date(on: Date(), minutes: 22 * 60)
        let moved = DayPlanner.postponedTime(from: base, by: 15, otherTimes: [other], bedTime: bed)
        #expect(moved.map { abs($0.timeIntervalSince(other)) >= 600 } == true)
        let late = Calendar.app.date(on: Date(), minutes: 21 * 60 + 40)
        #expect(DayPlanner.postponedTime(from: late, by: 30, otherTimes: [], bedTime: bed) == nil)
    }

    @Test func movementBuildsUpGradually() {
        #expect(MovementPlanner.dailyMinutes(level: .weinig, goal: 30, phase: 1, programDays: 0) == 10)
        #expect(MovementPlanner.dailyMinutes(level: .weinig, goal: 30, phase: 1, programDays: 60) == 15)
        #expect(MovementPlanner.dailyMinutes(level: .weinig, goal: 30, phase: 2, programDays: 21) == 25)
        #expect(MovementPlanner.dailyMinutes(level: .weinig, goal: 30, phase: 3, programDays: 120) == 30)
    }
}

// MARK: 9. Notificatieplanning

@Suite("Notificaties")
struct NotificationPlannerTests {
    let now = Calendar.app.date(on: DayKey.date(from: "2026-12-14")!, minutes: 10 * 60)

    private func activity(_ id: String, minutesFromNow: Int, category: ActivityCategory = .water, status: ActivityStatus = .gepland) -> ActivitySnapshot {
        ActivitySnapshot(id: id, dayKey: "2026-12-14", date: now.addingTimeInterval(TimeInterval(minutesFromNow * 60)), title: id,
                         category: category, status: status, reminder: true, waterMl: 250, mealName: nil)
    }

    @Test func skipsPastCompletedAndDisabled() {
        var settings = NotificationSettings()
        settings.snacks = false
        let specs = NotificationPlanner.specs(
            activities: [activity("verleden", minutesFromNow: -10), activity("af", minutesFromNow: 30, status: .afgerond),
                         activity("snack", minutesFromNow: 40, category: .tussendoor), activity("ok", minutesFromNow: 50)],
            now: now, settings: settings, firstName: "Klaas", quietWindows: [], motivation: [], fallbackDate: nil)
        #expect(specs.map(\.identifier) == ["act-ok"])
        #expect(specs.first?.categoryIdentifier == NotificationCategoryID.water)
    }

    @Test func respectsQuietHours() {
        let quiet = DateInterval(start: now.addingTimeInterval(3600), end: now.addingTimeInterval(5 * 3600))
        let specs = NotificationPlanner.specs(activities: [activity("in-stilte", minutesFromNow: 120), activity("ervoor", minutesFromNow: 30)],
                                              now: now, settings: NotificationSettings(), firstName: "", quietWindows: [quiet],
                                              motivation: [], fallbackDate: nil)
        #expect(specs.map(\.identifier) == ["act-ervoor"])
    }

    @Test func respectsIOSLimitAndAvoidsDuplicates() {
        var many = (0..<100).map { activity("a\($0)", minutesFromNow: 20 + $0 * 15) }
        many.append(activity("a1", minutesFromNow: 35))
        let fallback = now.addingTimeInterval(4 * 86400)
        let specs = NotificationPlanner.specs(activities: many, now: now, settings: NotificationSettings(), firstName: "",
                                              quietWindows: [], motivation: [], fallbackDate: fallback)
        #expect(specs.count == NotificationPlanner.maxPending)
        #expect(Set(specs.map(\.identifier)).count == specs.count)
        #expect(specs.last?.identifier == "fallback-open")
        #expect(specs.dropLast().map(\.date) == specs.dropLast().map(\.date).sorted())
    }

    @Test func personalTexts() {
        var wake = activity("wake", minutesFromNow: 10, category: .opstaan)
        wake.mealName = "Havermout met banaan"
        let text = NotificationPlanner.text(for: wake, firstName: "Klaas")
        #expect(text.title == "Goedemorgen Klaas! ☀️")
        #expect(text.body == "Vandaag staat havermout met banaan op het ontbijtmenu.")
        #expect(NotificationPlanner.text(for: activity("w", minutesFromNow: 5), firstName: "").title.contains("water"))
    }

    @Test func sleepActivityNeverNotifies() {
        #expect(!NotificationSettings().allows(.slapen))
    }
}

// MARK: 10. Gewichtsregistratie en 11. Voortgangsanalyse

@Suite("Gewicht en voortgang")
struct ProgressTests {
    private func entries(_ weekly: [Double]) -> [(date: Date, kg: Double)] {
        let start = DayKey.date(from: "2026-10-05")! // maandag
        return weekly.enumerated().flatMap { index, kg in
            [0, 3].map { offset in (Calendar.app.addingDays(index * 7 + offset, to: start), kg + (offset == 3 ? 0.4 : -0.4)) }
        }
    }

    @Test func weeklyAveragesSmoothDailyFluctuations() {
        let weekly = ProgressAnalyzer.weeklyAverages(entries([90, 89.5, 89]))
        #expect(weekly.count == 3)
        #expect(abs(weekly[0].average - 90) < 0.001)
        #expect(weekly.allSatisfy { $0.count == 2 })
    }

    @Test func trendNeedsThreeWeeks() {
        #expect(ProgressAnalyzer.trend(ProgressAnalyzer.weeklyAverages(entries([90, 89]))) == .insufficientData)
    }

    @Test func detectsLossAndPlateau() {
        if case .losing(let rate) = ProgressAnalyzer.trend(ProgressAnalyzer.weeklyAverages(entries([90, 89.5, 89, 88.5]))) {
            #expect(abs(rate - 0.5) < 0.01)
        } else {
            Issue.record("Verwacht een dalende trend")
        }
        #expect(ProgressAnalyzer.trend(ProgressAnalyzer.weeklyAverages(entries([90, 90.05, 89.95, 90]))) == .stable)
    }

    @Test func plateauMessageIsSupportive() {
        let text = ProgressAnalyzer.message(for: .stable)
        #expect(text.contains("normaal"))
    }

    @Test func adjustmentOnlyAfterFourWeeksAndAboveFloor() {
        let three = ProgressAnalyzer.weeklyAverages(entries([90, 90, 90]))
        #expect(ProgressAnalyzer.adjustmentSuggestion(weekly: three, currentTarget: 2000, floor: 1700, mode: .gradualLoss) == nil)
        let four = ProgressAnalyzer.weeklyAverages(entries([90, 90, 90, 90]))
        #expect(ProgressAnalyzer.adjustmentSuggestion(weekly: four, currentTarget: 2000, floor: 1700, mode: .gradualLoss)?.newCalorieTarget == 1900)
        #expect(ProgressAnalyzer.adjustmentSuggestion(weekly: four, currentTarget: 1750, floor: 1700, mode: .gradualLoss) == nil)
        #expect(ProgressAnalyzer.adjustmentSuggestion(weekly: four, currentTarget: 2000, floor: 1700, mode: .referral) == nil)
        let fast = ProgressAnalyzer.weeklyAverages(entries([95, 93.5, 92, 90.5]))
        #expect(ProgressAnalyzer.adjustmentSuggestion(weekly: fast, currentTarget: 1800, floor: 1500, mode: .gradualLoss)?.newCalorieTarget == 1950)
    }

    @Test func motivationRestartAndStreak() {
        let active = DayStats(dayKey: "a", completedActivities: 3)
        let inactive = DayStats(dayKey: "b")
        let today = DayStats(dayKey: "2026-12-14")
        #expect(MotivationService.restart.contains(MotivationService.message(today: today, previousDays: [active, active, inactive])))
        #expect(MotivationService.message(today: today, previousDays: [active, active, active]).contains("3 dagen"))
        #expect(MotivationService.message(today: today, previousDays: [], newMilestone: "Eerste week bezig").contains("Eerste week bezig"))
    }

    @Test func insightsRequireEnoughData() {
        let few = Array(repeating: ReflectionPoint(isWorkday: true, mood: .vermoeid, rating: .goed, movementMinutes: 0), count: 5)
        #expect(InsightService.insights(few).isEmpty)

        var points = Array(repeating: ReflectionPoint(isWorkday: true, mood: .vermoeid, rating: .redelijk, movementMinutes: 0), count: 6)
        points += Array(repeating: ReflectionPoint(isWorkday: false, mood: .energiek, rating: .goed, movementMinutes: 0), count: 4)
        let insights = InsightService.insights(points)
        #expect(insights.contains { $0.contains("op werkdagen vaker vermoeid") })
        #expect(insights.last?.contains("geen bewezen oorzaak") == true)
    }

    @Test func milestones() {
        var input = MilestoneInput(todayKey: "2026-12-14", programDays: 0, activeDayKeys: [], completedMovementSessions: 0,
                                   reflections: 0, waterGoalDays: 0, startWeight: 90, latestWeeklyAverage: nil)
        #expect(MilestoneService.achieved(input).isEmpty)
        input.activeDayKeys = ["2026-12-13", "2026-12-10", "2026-12-11", "2026-12-12"]
        input.programDays = 7
        input.latestWeeklyAverage = 85.4
        let result = MilestoneService.achieved(input)
        #expect(result.contains(.eersteDag))
        #expect(result.contains(.eersteWeek))
        #expect(result.contains(.eersteKilo))
        #expect(result.contains(.vijfProcent))
        #expect(!result.contains(.vierWeken))
    }

    @Test func factOfTheDayIsStableAndDoesNotRepeat() {
        let first = FactService.factOfTheDay(dayKey: "2026-12-14", phase: 1, shownOn: [:])
        #expect(first != nil)
        let shown = [first!.id: "2026-12-14"]
        #expect(FactService.factOfTheDay(dayKey: "2026-12-14", phase: 1, shownOn: shown) == first)
        #expect(FactService.factOfTheDay(dayKey: "2026-12-15", phase: 1, shownOn: shown)?.id != first?.id)
        #expect(Set(FactDatabase.all.map(\.id)).count == FactDatabase.all.count)
    }
}

// MARK: 12. Datapersistentie (en integratie van de AppStore)

@Suite("Persistentie", .serialized)
@MainActor
struct PersistenceTests {
    let fixedNow = Calendar.app.date(on: DayKey.date(from: "2026-12-14")!, minutes: 9 * 60)

    private func makeProfile() -> UserProfile {
        let profile = UserProfile()
        profile.firstName = "Klaas"
        profile.birthDate = DayKey.date(from: "1980-05-01")!
        profile.heightCm = 182
        profile.startWeightKg = 96
        profile.targetWeightKg = 85
        profile.sex = .man
        return profile
    }

    @Test func onboardingCreatesMenuPlanAndShoppingList() throws {
        let container = try PersistenceSchema.makeContainer(inMemory: true)
        let now = fixedNow
        let store = AppStore(container: container, notifications: nil, clock: { now })
        let profile = makeProfile()
        let plan = EnergyService.makePlan(for: PlanInput(profile: profile), now: now)
        store.completeOnboarding(profile: profile, plan: plan)

        #expect(store.profile?.onboardingCompleted == true)
        #expect(store.menu(weekKey: "2026-12-14")?.approved == true)
        #expect(store.meals(weekKey: "2026-12-14").count >= 21)
        #expect(!store.activities(dayKey: "2026-12-14").isEmpty)
        #expect(!store.activities(dayKey: "2026-12-16").isEmpty)
        #expect(!store.shoppingItems(weekKey: "2026-12-14").isEmpty)
        #expect(store.weightEntries().count == 1)
    }

    @Test func completingActivitiesUpdatesRegistrations() throws {
        let container = try PersistenceSchema.makeContainer(inMemory: true)
        let now = fixedNow
        let store = AppStore(container: container, notifications: nil, clock: { now })
        let profile = makeProfile()
        store.completeOnboarding(profile: profile, plan: EnergyService.makePlan(for: PlanInput(profile: profile), now: now))

        let activities = store.activities(dayKey: "2026-12-14")
        let water = try #require(activities.first { $0.category == .water })
        store.setStatus(water, .afgerond)
        #expect(store.waterTotal(dayKey: "2026-12-14") == water.waterMl)
        store.setStatus(water, .gepland)
        #expect(store.waterTotal(dayKey: "2026-12-14") == 0)

        let breakfast = try #require(activities.first { $0.category == .ontbijt })
        store.setStatus(breakfast, .afgerond)
        #expect(store.meals(dayKey: "2026-12-14").first { $0.slot == .ontbijt }?.completed == true)

        let lunch = try #require(activities.first { $0.category == .lunch })
        let before = lunch.scheduledAt
        try store.postpone(lunch, minutes: 30)
        #expect(lunch.status == .uitgesteld)
        #expect(lunch.scheduledAt.timeIntervalSince(before) >= 30 * 60)
    }

    @Test func replacingMealUpdatesActivityAndShoppingList() throws {
        let container = try PersistenceSchema.makeContainer(inMemory: true)
        let now = fixedNow
        let store = AppStore(container: container, notifications: nil, clock: { now })
        let profile = makeProfile()
        store.completeOnboarding(profile: profile, plan: EnergyService.makePlan(for: PlanInput(profile: profile), now: now))

        let dinner = try #require(store.meals(dayKey: "2026-12-15").first { $0.slot == .avondeten })
        let oldRecipe = dinner.recipeID
        let newName = try store.replaceMeal(dinner, dislike: true)
        #expect(dinner.recipeID != oldRecipe)
        #expect(store.preferences().dislikedRecipeIDs.contains(oldRecipe))
        #expect(store.activities(dayKey: "2026-12-15").contains { $0.title.contains(newName) })
        #expect(!store.meals(weekKey: "2026-12-14").contains { $0.recipeID == oldRecipe && $0.dayKey >= "2026-12-14" })
    }

    @Test func dataSurvivesReopeningTheStore() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("idb-test-\(UUID().uuidString).store")
        defer { try? FileManager.default.removeItem(at: url) }
        let schema = Schema(PersistenceSchema.models)
        do {
            let container = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, url: url)])
            let store = AppStore(container: container, notifications: nil, clock: { Date() })
            let profile = makeProfile()
            profile.onboardingCompleted = true
            container.mainContext.insert(profile)
            store.save()
            try store.addWeight(kg: 95.2)
            try store.addWater(ml: 250)
            store.saveReflection(dayKey: DayKey.today, rating: .goed, mood: .energiek, improvement: "Eerder naar bed")
        }
        let reopened = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, url: url)])
        let store = AppStore(container: reopened, notifications: nil, clock: { Date() })
        #expect(store.profile?.firstName == "Klaas")
        #expect(store.weightEntries().contains { $0.kg == 95.2 })
        #expect(store.waterTotal(dayKey: DayKey.today) == 250)
        #expect(store.reflection(dayKey: DayKey.today)?.improvement == "Eerder naar bed")
    }

    @Test func invalidInputIsRejected() throws {
        let store = AppStore(container: try PersistenceSchema.makeContainer(inMemory: true), notifications: nil)
        #expect(throws: AppError.invalidWeight) { try store.addWeight(kg: 12) }
        #expect(throws: AppError.invalidAmount) { try store.addWater(ml: 0) }
        let now = Date()
        #expect(throws: AppError.invalidSleep) { try store.saveSleep(bedTime: now, wakeTime: now.addingTimeInterval(1800)) }
    }

    @Test func deleteAllDataRemovesEverything() throws {
        let container = try PersistenceSchema.makeContainer(inMemory: true)
        let now = fixedNow
        let store = AppStore(container: container, notifications: nil, clock: { now })
        let profile = makeProfile()
        store.completeOnboarding(profile: profile, plan: EnergyService.makePlan(for: PlanInput(profile: profile), now: now))
        let exported = try store.exportData()
        #expect(FileManager.default.fileExists(atPath: exported.path))
        store.deleteAllData()
        #expect(store.profile == nil)
        #expect(store.fetch(FetchDescriptor<PlannedMeal>()).isEmpty)
        #expect(store.fetch(FetchDescriptor<DayActivity>()).isEmpty)
    }
}
