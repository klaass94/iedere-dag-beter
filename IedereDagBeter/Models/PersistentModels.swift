import Foundation
import SwiftData

// Alle persoonlijke gegevens worden lokaal opgeslagen met SwiftData.
// Enums worden als rawValue-string bewaard voor stabiele, migratievriendelijke opslag.

@Model
final class UserProfile {
    // Persoonlijk
    var firstName: String = ""
    var birthDate: Date = Date(timeIntervalSince1970: 315_532_800) // 1 jan 1980, wordt bij intake ingevuld
    var heightCm: Double = 175
    var startWeightKg: Double = 85
    var targetWeightKg: Double = 78
    var sexRaw: String = Sex.anders.rawValue
    var targetDate: Date?

    // Dagritme (minuten na middernacht)
    var hasWork: Bool = true
    var workdays: [Int] = [2, 3, 4, 5, 6] // Calendar-weekdagen, 1 = zondag
    var wakeMinutes: Int = 7 * 60
    var bedMinutes: Int = 22 * 60 + 30
    var weekendWakeMinutes: Int = 8 * 60
    var weekendBedMinutes: Int = 23 * 60
    var workStartMinutes: Int = 8 * 60 + 30
    var workEndMinutes: Int = 17 * 60
    var lunchStartMinutes: Int = 12 * 60 + 30
    var lunchDurationMinutes: Int = 30
    var workTypeRaw: String = WorkType.zittend.rawValue

    // Activiteit
    var activityLevelRaw: String = ActivityLevel.licht.rawValue
    var walksRegularly: Bool = false
    var cycles: Bool = false
    var sports: Bool = false
    var movementGoalMinutes: Int = 30

    // Voeding
    var likedFoods: String = ""
    var dislikedIngredientIDs: [String] = []
    var allergenRaws: [String] = []
    var dietRaws: [String] = []
    var maxCookMinutes: Int = 30
    var persons: Int = 1
    var weeklyBudget: Double?

    // Gezondheid
    var hasNutritionCondition: Bool = false
    var usesRelevantMedication: Bool = false
    var hasMovementLimitation: Bool = false
    var isPregnantOrBreastfeeding: Bool = false
    var hasEatingDisorderHistory: Bool = false
    var hasFluidRestriction: Bool = false
    var healthNotes: String = ""

    // Plan
    var calorieTarget: Int = 0
    var waterTargetMl: Int = 1500
    var waterTargetCustomized: Bool = false
    var planAccepted: Bool = false

    // Weekritme
    var weighWeekday: Int = 2 // maandag
    var prepWeekday: Int = 1  // zondag

    // Meldingen
    var notifyMeals: Bool = true
    var notifySnacks: Bool = true
    var notifyWater: Bool = true
    var notifyMovement: Bool = true
    var notifyMotivation: Bool = true
    var notifyReflection: Bool = true
    var notifyWeekPrep: Bool = true
    var notifyWeight: Bool = true
    var notifySleep: Bool = true
    var quietHoursEnabled: Bool = true
    var reflectionEnabled: Bool = true

    // App
    var appearanceRaw: String = AppearanceMode.systeem.rawValue
    var appLockEnabled: Bool = false
    var healthKitEnabled: Bool = false

    // Programma
    var phase: Int = 1
    var phaseStartDate: Date = Date()
    var programStartDate: Date = Date()
    var onboardingCompleted: Bool = false
    var createdAt: Date = Date()

    init() {}

    // MARK: Afgeleide eigenschappen

    var sex: Sex {
        get { Sex(rawValue: sexRaw) ?? .anders }
        set { sexRaw = newValue.rawValue }
    }
    var workType: WorkType {
        get { WorkType(rawValue: workTypeRaw) ?? .zittend }
        set { workTypeRaw = newValue.rawValue }
    }
    var activityLevel: ActivityLevel {
        get { ActivityLevel(rawValue: activityLevelRaw) ?? .licht }
        set { activityLevelRaw = newValue.rawValue }
    }
    var appearance: AppearanceMode {
        get { AppearanceMode(rawValue: appearanceRaw) ?? .systeem }
        set { appearanceRaw = newValue.rawValue }
    }
    var allergens: Set<Allergen> {
        get { Set(allergenRaws.compactMap(Allergen.init(rawValue:))) }
        set { allergenRaws = newValue.map(\.rawValue).sorted() }
    }
    var diets: Set<DietPreference> {
        get { Set(dietRaws.compactMap(DietPreference.init(rawValue:))) }
        set { dietRaws = newValue.map(\.rawValue).sorted() }
    }

    func age(on date: Date = Date()) -> Int {
        Calendar.app.dateComponents([.year], from: birthDate, to: date).year ?? 0
    }

    func isWorkday(_ date: Date) -> Bool {
        hasWork && workdays.contains(Calendar.app.component(.weekday, from: date))
    }

    func wakeMinutes(on date: Date) -> Int { isWorkday(date) ? wakeMinutes : weekendWakeMinutes }
    func bedMinutes(on date: Date) -> Int { isWorkday(date) ? bedMinutes : weekendBedMinutes }

    var foodPreferences: FoodPreferences {
        FoodPreferences(allergens: allergens,
                        diets: diets,
                        dislikedIngredientIDs: Set(dislikedIngredientIDs),
                        dislikedRecipeIDs: [],
                        maxCookMinutes: maxCookMinutes)
    }
}

@Model
final class WeekMenu {
    @Attribute(.unique) var weekKey: String
    var approved: Bool = false
    var createdAt: Date = Date()
    var calorieTarget: Int = 0
    var seed: Int = 0
    var warnings: [String] = []

    init(weekKey: String, calorieTarget: Int, seed: Int) {
        self.weekKey = weekKey
        self.calorieTarget = calorieTarget
        self.seed = seed
    }
}

@Model
final class PlannedMeal {
    @Attribute(.unique) var id: String
    var weekKey: String
    var dayKey: String
    var slotRaw: String
    var index: Int
    var recipeID: String
    var portion: Double
    var completed: Bool = false

    init(weekKey: String, dayKey: String, slot: MealSlot, index: Int, recipeID: String, portion: Double) {
        self.id = "\(dayKey)-\(slot.rawValue)-\(index)"
        self.weekKey = weekKey
        self.dayKey = dayKey
        self.slotRaw = slot.rawValue
        self.index = index
        self.recipeID = recipeID
        self.portion = portion
    }

    var slot: MealSlot { MealSlot(rawValue: slotRaw) ?? .tussendoor }
    var recipe: Recipe? { RecipeDatabase.recipe(id: recipeID) }
}

@Model
final class DayActivity {
    @Attribute(.unique) var id: String
    var dayKey: String
    var scheduledAt: Date
    var plannedAt: Date
    var title: String
    var detail: String
    var categoryRaw: String
    var statusRaw: String = ActivityStatus.gepland.rawValue
    var reminder: Bool = true
    var linkedMealID: String?
    var waterMl: Int = 0
    var movementMinutes: Int = 0
    var completedAt: Date?

    init(id: String, dayKey: String, scheduledAt: Date, title: String, detail: String,
         category: ActivityCategory, reminder: Bool, linkedMealID: String? = nil,
         waterMl: Int = 0, movementMinutes: Int = 0) {
        self.id = id
        self.dayKey = dayKey
        self.scheduledAt = scheduledAt
        self.plannedAt = scheduledAt
        self.title = title
        self.detail = detail
        self.categoryRaw = category.rawValue
        self.reminder = reminder
        self.linkedMealID = linkedMealID
        self.waterMl = waterMl
        self.movementMinutes = movementMinutes
    }

    var category: ActivityCategory { ActivityCategory(rawValue: categoryRaw) ?? .motivatie }
    var status: ActivityStatus {
        get { ActivityStatus(rawValue: statusRaw) ?? .gepland }
        set { statusRaw = newValue.rawValue }
    }
}

@Model
final class WaterEntry {
    var id: UUID = UUID()
    var date: Date
    var dayKey: String
    var ml: Int
    var isWater: Bool = true
    var sourceActivityID: String?

    init(date: Date, ml: Int, isWater: Bool = true, sourceActivityID: String? = nil) {
        self.date = date
        self.dayKey = DayKey.key(for: date)
        self.ml = ml
        self.isWater = isWater
        self.sourceActivityID = sourceActivityID
    }
}

@Model
final class MovementEntry {
    var id: UUID = UUID()
    var date: Date
    var dayKey: String
    var minutes: Int
    var typeRaw: String
    var steps: Int?
    var sourceActivityID: String?

    init(date: Date, minutes: Int, type: MovementType, sourceActivityID: String? = nil) {
        self.date = date
        self.dayKey = DayKey.key(for: date)
        self.minutes = minutes
        self.typeRaw = type.rawValue
        self.sourceActivityID = sourceActivityID
    }

    var type: MovementType { MovementType(rawValue: typeRaw) ?? .overig }
}

@Model
final class WeightEntry {
    var id: UUID = UUID()
    var date: Date
    var kg: Double
    var note: String = ""

    init(date: Date, kg: Double, note: String = "") {
        self.date = date
        self.kg = kg
        self.note = note
    }
}

@Model
final class SleepEntry {
    @Attribute(.unique) var dayKey: String // dag waarop je wakker werd
    var bedTime: Date
    var wakeTime: Date

    init(bedTime: Date, wakeTime: Date) {
        self.dayKey = DayKey.key(for: wakeTime)
        self.bedTime = bedTime
        self.wakeTime = wakeTime
    }

    var durationMinutes: Int { max(0, Int(wakeTime.timeIntervalSince(bedTime) / 60)) }
}

@Model
final class Reflection {
    @Attribute(.unique) var dayKey: String
    var dayRatingRaw: String
    var moodRaw: String
    var improvement: String
    var isWorkday: Bool
    var createdAt: Date = Date()

    init(dayKey: String, rating: DayRating, mood: Mood, improvement: String, isWorkday: Bool) {
        self.dayKey = dayKey
        self.dayRatingRaw = rating.rawValue
        self.moodRaw = mood.rawValue
        self.improvement = improvement
        self.isWorkday = isWorkday
    }

    var rating: DayRating { DayRating(rawValue: dayRatingRaw) ?? .goed }
    var mood: Mood { Mood(rawValue: moodRaw) ?? .anders }
}

@Model
final class ShoppingItem {
    @Attribute(.unique) var id: String
    var weekKey: String
    var ingredientID: String?
    var name: String
    var grams: Double
    var amountText: String
    var categoryRaw: String
    var checked: Bool = false
    var isManual: Bool = false
    var note: String = ""

    init(id: String, weekKey: String, ingredientID: String?, name: String, grams: Double,
         amountText: String, category: ShoppingCategory, isManual: Bool, note: String = "") {
        self.id = id
        self.weekKey = weekKey
        self.ingredientID = ingredientID
        self.name = name
        self.grams = grams
        self.amountText = amountText
        self.categoryRaw = category.rawValue
        self.isManual = isManual
        self.note = note
    }

    var category: ShoppingCategory { ShoppingCategory(rawValue: categoryRaw) ?? .overig }
}

@Model
final class PantryItem {
    @Attribute(.unique) var ingredientID: String
    var name: String
    /// Hoeveelheid in gram/ml. `nil` betekent: "heb ik in huis, hoeveelheid onbekend".
    var grams: Double?
    var updatedAt: Date = Date()

    init(ingredientID: String, name: String, grams: Double?) {
        self.ingredientID = ingredientID
        self.name = name
        self.grams = grams
    }
}

@Model
final class FactState {
    @Attribute(.unique) var factID: String
    var shownDayKey: String?
    var favorite: Bool = false

    init(factID: String) { self.factID = factID }
}

@Model
final class Milestone {
    @Attribute(.unique) var key: String
    var achievedAt: Date
    var seen: Bool = false

    init(key: String, achievedAt: Date) {
        self.key = key
        self.achievedAt = achievedAt
    }
}

@Model
final class RecipePreference {
    @Attribute(.unique) var recipeID: String
    var disliked: Bool = false
    var favorite: Bool = false

    init(recipeID: String) { self.recipeID = recipeID }
}

enum PersistenceSchema {
    static let models: [any PersistentModel.Type] = [
        UserProfile.self, WeekMenu.self, PlannedMeal.self, DayActivity.self, WaterEntry.self,
        MovementEntry.self, WeightEntry.self, SleepEntry.self, Reflection.self, ShoppingItem.self,
        PantryItem.self, FactState.self, Milestone.self, RecipePreference.self,
    ]

    static func makeContainer(inMemory: Bool = false) throws -> ModelContainer {
        let schema = Schema(models)
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory)
        return try ModelContainer(for: schema, configurations: [configuration])
    }
}
