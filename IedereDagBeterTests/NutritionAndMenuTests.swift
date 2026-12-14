import Foundation
import Testing
@testable import IedereDagBeter

// MARK: 1. Energiebehoefteberekening

@Suite("Energiebehoefte")
struct EnergyTests {
    @Test func mifflinStJeorMan() {
        // 10 × 80 + 6,25 × 180 − 5 × 30 + 5 = 1780
        #expect(EnergyService.bmr(weightKg: 80, heightCm: 180, age: 30, sex: .man) == 1780)
    }

    @Test func mifflinStJeorVrouw() {
        // 10 × 65 + 6,25 × 165 − 5 × 40 − 161 = 1320,25
        #expect(abs(EnergyService.bmr(weightKg: 65, heightCm: 165, age: 40, sex: .vrouw) - 1320.25) < 0.001)
    }

    @Test func tdeeUsesActivityFactor() {
        let input = PlanInput(age: 30, sex: .man, heightCm: 180, weightKg: 80, targetWeightKg: 80, activityLevel: .gemiddeld, workType: .zittend)
        let plan = EnergyService.makePlan(for: input)
        #expect(plan.bmr == 1780)
        #expect(plan.tdee == Int((1780 * 1.6).rounded()))
        #expect(plan.mode == .maintenance)
        #expect(plan.deficit == 0)
    }

    @Test func bmi() {
        #expect(abs(EnergyService.bmi(weightKg: 81, heightCm: 180) - 25) < 0.001)
    }

    @Test func waterTargetIsPersonal() {
        #expect(EnergyService.waterTarget(activity: .weinig, workType: .zittend, hasFluidRestriction: false) == 1500)
        #expect(EnergyService.waterTarget(activity: .actief, workType: .lichamelijk, hasFluidRestriction: false) == 2000)
        #expect(EnergyService.waterTarget(activity: .actief, workType: .lichamelijk, hasFluidRestriction: true) == 1500)
    }
}

// MARK: 2. Veiligheidscontroles bij afvalplannen

@Suite("Veiligheid afvalplan")
struct SafetyTests {
    private func input(weight: Double = 95, target: Double = 80, sex: Sex = .man) -> PlanInput {
        PlanInput(age: 45, sex: sex, heightCm: 178, weightKg: weight, targetWeightKg: target, activityLevel: .licht, workType: .zittend)
    }

    @Test func deficitIsModerate() {
        let plan = EnergyService.makePlan(for: input())
        #expect(plan.mode == .gradualLoss)
        #expect(plan.deficit <= 500)
        #expect(Double(plan.deficit) <= Double(plan.tdee) * 0.2 + 1)
        #expect(plan.calorieTarget >= EnergyService.minimumIntakeMen)
        #expect(plan.calorieTarget >= plan.bmr - 10)
        #expect(plan.expectedKgPerWeek <= EnergyService.maxSafeKgPerWeek)
    }

    @Test(arguments: ["zwanger", "eetprobleem", "aandoening", "medicatie"])
    func riskFactorsGiveReferralWithoutDeficit(_ factor: String) {
        var i = input()
        switch factor {
        case "zwanger": i.isPregnantOrBreastfeeding = true
        case "eetprobleem": i.hasEatingDisorderHistory = true
        case "aandoening": i.hasNutritionCondition = true
        default: i.usesRelevantMedication = true
        }
        let plan = EnergyService.makePlan(for: i)
        #expect(plan.mode == .referral)
        #expect(plan.deficit == 0)
        #expect(!plan.referralReasons.isEmpty)
        #expect(plan.calorieTarget >= plan.tdee - 10)
    }

    @Test func underweightGetsNoDeficit() {
        let plan = EnergyService.makePlan(for: input(weight: 55, target: 50))
        #expect(plan.mode == .referral)
        #expect(plan.deficit == 0)
    }

    @Test func minorGetsReferral() {
        var i = input()
        i.age = 16
        #expect(EnergyService.makePlan(for: i).mode == .referral)
    }

    @Test func unrealisticTargetDateIsFlagged() {
        var i = input(weight: 100, target: 80)
        let now = Date()
        i.targetDate = Calendar.app.date(byAdding: .month, value: 2, to: now)
        let plan = EnergyService.makePlan(for: i, now: now)
        #expect(plan.targetDateWarning != nil)
        #expect(plan.realisticTargetDate != nil)
    }

    @Test func realisticTargetDateIsAccepted() {
        var i = input(weight: 90, target: 87)
        let now = Date()
        i.targetDate = Calendar.app.date(byAdding: .month, value: 6, to: now)
        #expect(EnergyService.makePlan(for: i, now: now).targetDateWarning == nil)
    }

    @Test func invalidInputIsRejected() {
        let i = PlanInput(age: 5, sex: .man, heightCm: 50, weightKg: 20, targetWeightKg: 500, activityLevel: .licht, workType: .zittend)
        #expect(EnergyService.validate(i).count == 4)
    }
}

// MARK: 3. Receptenselectie

@Suite("Receptenselectie")
struct RecipeSelectionTests {
    @Test func databaseHasEnoughRecipes() {
        #expect(RecipeDatabase.all.count >= 100)
        for slot in MealSlot.allCases { #expect(RecipeDatabase.recipes(for: slot).count >= 15) }
    }

    @Test func recipeIDsAreUnique() {
        #expect(Set(RecipeDatabase.all.map(\.id)).count == RecipeDatabase.all.count)
        #expect(Set(IngredientDatabase.all.map(\.id)).count == IngredientDatabase.all.count)
    }

    @Test func allIngredientsExistAndHaveSteps() {
        for recipe in RecipeDatabase.all {
            #expect(!recipe.steps.isEmpty, "\(recipe.id) heeft geen bereiding")
            for item in recipe.ingredients {
                #expect(item.ingredient != nil, "\(recipe.id) gebruikt onbekend ingrediënt \(item.ingredientID)")
                #expect(item.grams > 0)
            }
        }
    }

    @Test func nutritionIsCalculatedFromIngredients() throws {
        let recipe = try #require(RecipeDatabase.recipe(id: "ontbijt-havermout-banaan"))
        // 50 g havermout (370) + 200 ml melk (46) + 100 g banaan (92) + 1 g kaneel (250)
        let expected = 0.5 * 370 + 2 * 46 + 92 + 0.01 * 250
        #expect(abs(recipe.nutrition.kcal - expected) < 0.01)
    }

    @Test func cookTimeIsRespected() {
        let prefs = FoodPreferences(maxCookMinutes: 15)
        for recipe in RecipeService.candidates(for: .avondeten, preferences: prefs) {
            #expect(recipe.prepMinutes <= 15)
        }
    }

    @Test func dislikedIngredientIsExcluded() {
        let prefs = FoodPreferences(dislikedIngredientIDs: ["zalm", "kwark"])
        for slot in MealSlot.allCases {
            for recipe in RecipeService.candidates(for: slot, preferences: prefs) {
                #expect(!recipe.ingredients.contains { $0.ingredientID == "zalm" || $0.ingredientID == "kwark" })
            }
        }
    }
}

// MARK: 4. Allergenenfilters

@Suite("Allergenen en dieet")
struct AllergenTests {
    @Test(arguments: Allergen.allCases)
    func allergenNeverSelected(_ allergen: Allergen) {
        let prefs = FoodPreferences(allergens: [allergen])
        for slot in MealSlot.allCases {
            for recipe in RecipeService.candidates(for: slot, preferences: prefs) {
                #expect(!recipe.allergens.contains(allergen))
            }
        }
    }

    @Test func veganMenuHasNoAnimalProducts() throws {
        let prefs = FoodPreferences(diets: [.veganistisch])
        let menu = MenuGenerator.generateWeek(weekStart: Date(), calorieTarget: 2000, preferences: prefs, seed: 42)
        for day in menu.days {
            for meal in day.meals {
                let recipe = try #require(RecipeDatabase.recipe(id: meal.recipeID))
                #expect(recipe.isVegan, "\(recipe.name) is niet veganistisch")
            }
        }
    }

    @Test func conflictsAreDetected() {
        let conflicts = RecipeService.conflicts(recipeIDs: ["diner-zalm-rijst-broccoli", "snack-appel"], preferences: FoodPreferences(allergens: [.vis]))
        #expect(conflicts == ["diner-zalm-rijst-broccoli"])
    }
}

// MARK: 5. Weekmenu-generatie en 6. Portieberekeningen

@Suite("Weekmenu en porties")
struct MenuGeneratorTests {
    let monday = DayKey.date(from: "2026-12-14")!

    @Test func generatesSevenCompleteDays() {
        let menu = MenuGenerator.generateWeek(weekStart: monday, calorieTarget: 2000, preferences: FoodPreferences(), seed: 7)
        #expect(menu.days.count == 7)
        #expect(menu.warnings.isEmpty)
        for day in menu.days {
            for slot in [MealSlot.ontbijt, .lunch, .avondeten] {
                #expect(day.meals.filter { $0.slot == slot }.count == 1)
            }
            #expect(day.meals.filter { $0.slot == .tussendoor }.count <= MenuGenerator.maxSnacksPerDay)
        }
        #expect(menu.days.first?.dayKey == "2026-12-14")
    }

    @Test func isDeterministicForSameSeed() {
        let a = MenuGenerator.generateWeek(weekStart: monday, calorieTarget: 1900, preferences: FoodPreferences(), seed: 99)
        let b = MenuGenerator.generateWeek(weekStart: monday, calorieTarget: 1900, preferences: FoodPreferences(), seed: 99)
        #expect(a == b)
    }

    @Test func noRepeatWithinThreeDays() {
        let menu = MenuGenerator.generateWeek(weekStart: monday, calorieTarget: 2000, preferences: FoodPreferences(), seed: 3)
        for slot in [MealSlot.ontbijt, .lunch, .avondeten] {
            let ids = menu.days.compactMap { $0.meals.first { $0.slot == slot }?.recipeID }
            for i in ids.indices {
                for j in (i + 1)..<min(i + 3, ids.count) { #expect(ids[i] != ids[j]) }
            }
        }
    }

    @Test(arguments: [1500, 1800, 2200, 2600])
    func energyMatchesTarget(_ target: Int) {
        let menu = MenuGenerator.generateWeek(weekStart: monday, calorieTarget: target, preferences: FoodPreferences(), seed: 11)
        for day in menu.days {
            let kcal = day.nutrition.kcal
            #expect(kcal > Double(target) * 0.75 && kcal < Double(target) * 1.2, "dag \(day.dayKey): \(Int(kcal)) kcal bij doel \(target)")
        }
    }

    @Test func fishAtLeastOncePerWeekWhenAllowed() {
        let menu = MenuGenerator.generateWeek(weekStart: monday, calorieTarget: 2000, preferences: FoodPreferences(), seed: 5)
        let dinners = menu.days.compactMap { $0.meals.first { $0.slot == .avondeten } }.compactMap { RecipeDatabase.recipe(id: $0.recipeID) }
        #expect(dinners.contains { $0.containsFish })
        #expect(dinners.filter(\.containsRedMeat).count <= 3)
    }

    @Test func portionRounding() {
        #expect(MenuGenerator.roundPortion(1.1) == 1.0)
        #expect(MenuGenerator.roundPortion(1.2) == 1.25)
        #expect(MenuGenerator.roundPortion(0.3) == MenuGenerator.minPortion)
        #expect(MenuGenerator.roundPortion(3) == MenuGenerator.maxPortion)
    }

    @Test func replacementRespectsSlotAndPreferences() throws {
        let current = try #require(RecipeDatabase.recipe(id: "diner-kip-sperziebonen"))
        let prefs = FoodPreferences(allergens: [.gluten])
        let result = try #require(MenuGenerator.replacement(for: current, portion: 1, preferences: prefs, excluding: [], weekUsage: [:], seed: 1))
        #expect(result.0.slot == .avondeten)
        #expect(result.0.id != current.id)
        #expect(!result.0.allergens.contains(.gluten))
        #expect(result.1 >= MenuGenerator.minPortion && result.1 <= MenuGenerator.maxPortion)
    }

    @Test func noReplacementWhenNothingFits() throws {
        let current = try #require(RecipeDatabase.recipe(id: "diner-kip-sperziebonen"))
        let everything = Set(RecipeDatabase.all.map(\.id))
        #expect(MenuGenerator.replacement(for: current, portion: 1, preferences: FoodPreferences(), excluding: everything, weekUsage: [:], seed: 1) == nil)
    }
}

// MARK: 7. Boodschappenlijstberekening

@Suite("Boodschappenlijst")
struct ShoppingListTests {
    @Test func aggregatesAndMultipliesByPersons() {
        let totals = ShoppingListService.aggregate(meals: [("ontbijt-havermout-banaan", 1), ("ontbijt-havermout-banaan", 1.5)], persons: 2)
        #expect(totals["havermout"] == 50 * 2.5 * 2)
        #expect(totals["banaan"] == 100 * 2.5 * 2)
    }

    @Test func mergesSharedIngredients() {
        let totals = ShoppingListService.aggregate(meals: [("ontbijt-havermout-banaan", 1), ("snack-banaan", 1)], persons: 1)
        #expect(totals["banaan"] == 200)
        let lines = ShoppingListService.buildList(totals: totals, pantry: [:])
        #expect(lines.filter { $0.ingredientID == "banaan" }.count == 1)
    }

    @Test func pantryWithAmountIsSubtracted() {
        let lines = ShoppingListService.buildList(totals: ["havermout": 300, "melk": 400], pantry: ["havermout": 500, "melk": 100])
        #expect(!lines.contains { $0.ingredientID == "havermout" })
        #expect(lines.first { $0.ingredientID == "melk" }?.grams == 300)
    }

    @Test func pantryWithoutAmountOnlyAddsNote() throws {
        let pantry: [String: Double?] = ["havermout": nil]
        let lines = ShoppingListService.buildList(totals: ["havermout": 300], pantry: pantry)
        let line = try #require(lines.first)
        #expect(line.grams == 300)
        #expect(line.note.contains("hoeveelheid onbekend"))
    }

    @Test func piecesAreRoundedUp() throws {
        let banaan = try #require(IngredientDatabase.ingredient(id: "banaan"))
        #expect(ShoppingListService.amountText(for: banaan, grams: 250).hasPrefix("3 × banaan"))
        let kwark = try #require(IngredientDatabase.ingredient(id: "kwark"))
        #expect(ShoppingListService.amountText(for: kwark, grams: 650).contains("2 × verpakking van 500"))
    }

    @Test func linesAreSortedByCategory() {
        let lines = ShoppingListService.buildList(totals: ["zalm": 100, "broccoli": 200, "banaan": 100], pantry: [:])
        #expect(lines.map(\.category) == [.groente, .fruit, .vleesVis])
    }
}
