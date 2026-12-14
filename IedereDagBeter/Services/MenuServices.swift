import Foundation

struct FoodPreferences: Equatable {
    var allergens: Set<Allergen> = []
    var diets: Set<DietPreference> = []
    var dislikedIngredientIDs: Set<String> = []
    var dislikedRecipeIDs: Set<String> = []
    var maxCookMinutes: Int = 30
}

// MARK: - Receptenselectie

enum RecipeService {
    /// Harde filters: allergenen, dieetwensen en producten/recepten die je niet lust.
    static func isAllowed(_ recipe: Recipe, preferences p: FoodPreferences) -> Bool {
        if !recipe.allergens.isDisjoint(with: p.allergens) { return false }
        let excludedKinds = p.diets.reduce(into: Set<FoodKind>()) { $0.formUnion($1.excludedKinds) }
        if !recipe.kinds.isDisjoint(with: excludedKinds) { return false }
        if recipe.ingredients.contains(where: { p.dislikedIngredientIDs.contains($0.ingredientID) }) { return false }
        if p.dislikedRecipeIDs.contains(recipe.id) { return false }
        return true
    }

    /// Kandidaten voor een maaltijdmoment. Bereidingstijd is een zachte eis:
    /// als er niets binnen de tijd past, vallen we terug op alle toegestane recepten.
    static func candidates(for slot: MealSlot, preferences p: FoodPreferences, extraMinutes: Int = 0) -> [Recipe] {
        let allowed = RecipeDatabase.recipes(for: slot).filter { isAllowed($0, preferences: p) }
        let inTime = allowed.filter { $0.prepMinutes <= p.maxCookMinutes + extraMinutes }
        return inTime.isEmpty ? allowed : inTime
    }

    /// Recepten in het menu die niet (meer) passen bij gewijzigde voorkeuren.
    static func conflicts(recipeIDs: [String], preferences p: FoodPreferences) -> [String] {
        recipeIDs.filter { id in
            guard let recipe = RecipeDatabase.recipe(id: id) else { return true }
            return !isAllowed(recipe, preferences: p)
        }
    }
}

// MARK: - Weekmenu-generator

struct GeneratedMeal: Equatable {
    var slot: MealSlot
    var index: Int
    var recipeID: String
    var portion: Double
}

struct GeneratedDay: Equatable {
    var date: Date
    var dayKey: String
    var meals: [GeneratedMeal]

    var nutrition: Nutrients {
        meals.reduce(Nutrients.zero) { total, meal in
            guard let recipe = RecipeDatabase.recipe(id: meal.recipeID) else { return total }
            return total + recipe.nutrition * meal.portion
        }
    }
}

struct GeneratedMenu: Equatable {
    var days: [GeneratedDay]
    var warnings: [String]
}

enum MenuGenerator {
    static let portionStep = 0.25
    static let minPortion = 0.75
    static let maxPortion = 2.0
    static let mainMealShare = 0.9
    static let maxSnacksPerDay = 2

    static func roundPortion(_ value: Double) -> Double {
        let rounded = (value / portionStep).rounded() * portionStep
        return min(max(rounded, minPortion), maxPortion)
    }

    static func generateWeek(weekStart: Date, calorieTarget: Int, preferences: FoodPreferences,
                             seed: UInt64, calendar: Calendar = .app) -> GeneratedMenu {
        var rng = SeededGenerator(seed: seed)
        var days: [GeneratedDay] = []
        var warnings = Set<String>()
        var usage: [String: Int] = [:]
        var lastUsedDay: [String: Int] = [:]
        var weekIngredients = Set<String>()
        var fishCount = 0
        var redMeatCount = 0
        let target = Double(max(calorieTarget, 1200))

        for dayIndex in 0..<7 {
            let date = calendar.addingDays(dayIndex, to: calendar.startOfDay(for: weekStart))
            let weekday = calendar.component(.weekday, from: date)
            let isWeekend = weekday == 1 || weekday == 7
            var meals: [GeneratedMeal] = []
            var chosen: [Recipe] = []

            for slot in [MealSlot.ontbijt, .lunch, .avondeten] {
                let pool = RecipeService.candidates(for: slot, preferences: preferences, extraMinutes: isWeekend ? 30 : 0)
                guard !pool.isEmpty else {
                    warnings.insert("Er is geen passend recept voor \(slot.label.lowercased()) gevonden met jouw voorkeuren en allergieën.")
                    continue
                }
                let pick = bestRecipe(in: pool, rng: &rng) { recipe in
                    var score = 0.0
                    let count = usage[recipe.id, default: 0]
                    score -= Double(count) * 1.5
                    if let last = lastUsedDay[recipe.id], dayIndex - last < 3 { score -= 6 }
                    let relevant = recipe.ingredients.compactMap(\.ingredient).filter { !$0.isStaple }
                    if !relevant.isEmpty {
                        let overlap = Double(relevant.filter { weekIngredients.contains($0.id) }.count) / Double(relevant.count)
                        score += overlap * 0.8 // hergebruik van ingrediënten → minder verspilling
                    }
                    if slot == .avondeten {
                        if recipe.containsFish && fishCount == 0 && dayIndex >= 2 { score += 3 } // Schijf van Vijf: 1× per week vis
                        if recipe.containsFish && fishCount >= 2 { score -= 1.5 }
                        if recipe.containsRedMeat && redMeatCount >= 2 { score -= 4 }
                        score += min(recipe.vegetableGrams / 200, 1) * 0.6
                    }
                    return score
                }
                chosen.append(pick)
                meals.append(GeneratedMeal(slot: slot, index: 0, recipeID: pick.id, portion: 1))
                usage[pick.id, default: 0] += 1
                lastUsedDay[pick.id] = dayIndex
                weekIngredients.formUnion(pick.ingredients.map(\.ingredientID))
                if slot == .avondeten {
                    if pick.containsFish { fishCount += 1 }
                    if pick.containsRedMeat { redMeatCount += 1 }
                }
            }

            // Portiegrootte afstemmen op de persoonlijke energiebehoefte.
            let base = chosen.reduce(0) { $0 + $1.nutrition.kcal }
            let factor = base > 0 ? roundPortion(target * mainMealShare / base) : 1
            for i in meals.indices { meals[i].portion = factor }

            // Tussendoortjes vullen het resterende deel aan.
            var remaining = target - base * factor
            let snackPool = RecipeService.candidates(for: .tussendoor, preferences: preferences)
            var snackIndex = 0
            while remaining >= 80 && snackIndex < maxSnacksPerDay && !snackPool.isEmpty {
                let fitting = snackPool.filter { $0.nutrition.kcal <= remaining + 60 && !meals.map(\.recipeID).contains($0.id) }
                guard !fitting.isEmpty else { break }
                let snack = bestRecipe(in: fitting, rng: &rng) { recipe in
                    -Double(usage[recipe.id, default: 0]) * 0.8 + (recipe.slot == .tussendoor && recipe.kinds.contains(.plantaardig) ? 0.2 : 0)
                }
                meals.append(GeneratedMeal(slot: .tussendoor, index: snackIndex, recipeID: snack.id, portion: 1))
                usage[snack.id, default: 0] += 1
                weekIngredients.formUnion(snack.ingredients.map(\.ingredientID))
                remaining -= snack.nutrition.kcal
                snackIndex += 1
            }

            days.append(GeneratedDay(date: date, dayKey: DayKey.key(for: date, calendar: calendar), meals: meals))
        }

        return GeneratedMenu(days: days, warnings: warnings.sorted())
    }

    /// Kiest een vervangend recept met ongeveer dezelfde energie, rekening houdend met voorkeuren en variatie.
    static func replacement(for current: Recipe, portion: Double, preferences: FoodPreferences,
                            excluding: Set<String>, weekUsage: [String: Int], seed: UInt64) -> (Recipe, Double)? {
        var rng = SeededGenerator(seed: seed)
        let pool = RecipeService.candidates(for: current.slot, preferences: preferences, extraMinutes: 15)
            .filter { $0.id != current.id && !excluding.contains($0.id) }
        guard !pool.isEmpty else { return nil }
        let currentKcal = current.nutrition.kcal * portion
        let pick = bestRecipe(in: pool, rng: &rng) { recipe in
            -abs(recipe.nutrition.kcal - current.nutrition.kcal) / 150 - Double(weekUsage[recipe.id, default: 0]) * 1.2
        }
        let newPortion: Double
        if current.slot == .tussendoor {
            newPortion = 1
        } else {
            newPortion = pick.nutrition.kcal > 0 ? roundPortion(currentKcal / pick.nutrition.kcal) : 1
        }
        return (pick, newPortion)
    }

    private static func bestRecipe(in pool: [Recipe], rng: inout SeededGenerator, score: (Recipe) -> Double) -> Recipe {
        var best = pool[0]
        var bestScore = -Double.infinity
        for recipe in pool {
            let s = score(recipe) + Double.random(in: 0..<1, using: &rng)
            if s > bestScore {
                best = recipe
                bestScore = s
            }
        }
        return best
    }
}

// MARK: - Boodschappenlijst

struct ShoppingLine: Equatable {
    var ingredientID: String
    var name: String
    var grams: Double
    var category: ShoppingCategory
    var amountText: String
    var note: String
}

enum ShoppingListService {
    /// Telt alle ingrediënten op: hoeveelheid per portie × portiefactor × aantal personen.
    static func aggregate(meals: [(recipeID: String, portion: Double)], persons: Int) -> [String: Double] {
        var totals: [String: Double] = [:]
        let people = Double(max(persons, 1))
        for meal in meals {
            guard let recipe = RecipeDatabase.recipe(id: meal.recipeID) else { continue }
            for item in recipe.ingredients {
                totals[item.ingredientID, default: 0] += item.grams * meal.portion * people
            }
        }
        return totals
    }

    /// Bouwt de lijst op, rekening houdend met voorraad.
    /// - Parameter pantry: ingredientID → hoeveelheid in huis (nil = aanwezig, hoeveelheid onbekend).
    static func buildList(totals: [String: Double], pantry: [String: Double?]) -> [ShoppingLine] {
        var lines: [ShoppingLine] = []
        for (id, total) in totals {
            guard let ingredient = IngredientDatabase.ingredient(id: id), total > 0 else { continue }
            var needed = total
            var note = ""
            if let entry = pantry[id] {
                if let inStock = entry {
                    needed = max(0, total - inStock)
                    if needed <= 0 { continue }
                    note = "Rekening gehouden met \(Int(inStock)) \(ingredient.unit) in huis."
                } else {
                    note = "Staat in je voorraad (hoeveelheid onbekend): controleer of je genoeg hebt."
                }
            } else if ingredient.isStaple {
                note = "Voorraadkast: controleer of je dit nog hebt."
            }
            lines.append(ShoppingLine(ingredientID: id, name: ingredient.name, grams: needed,
                                      category: ingredient.category, amountText: amountText(for: ingredient, grams: needed),
                                      note: note))
        }
        func order(_ c: ShoppingCategory) -> Int { ShoppingCategory.allCases.firstIndex(of: c) ?? 0 }
        return lines.sorted { (order($0.category), $0.name) < (order($1.category), $1.name) }
    }

    static func roundedAmount(_ grams: Double) -> Int {
        let step: Double = grams > 500 ? 50 : (grams > 50 ? 10 : 5)
        return Int((grams / step).rounded(.up) * step)
    }

    static func amountText(for ingredient: Ingredient, grams: Double) -> String {
        let unit = ingredient.unit
        let amount = roundedAmount(grams)
        if let piece = ingredient.pieceGrams, let name = ingredient.pieceName {
            let count = max(1, Int((grams / piece).rounded(.up)))
            return "\(count) × \(name) (≈ \(amount) \(unit))"
        }
        if let pack = ingredient.packageGrams {
            let packs = max(1, Int((grams / pack).rounded(.up)))
            return "\(amount) \(unit) · \(packs) × verpakking van \(Int(pack)) \(unit)"
        }
        return "\(amount) \(unit)"
    }

    /// Tekst voor delen via de iOS Share Sheet.
    static func shareText(items: [(name: String, amount: String, category: ShoppingCategory, checked: Bool)]) -> String {
        var text = "Boodschappenlijst – iedere dag beter\n"
        for category in ShoppingCategory.allCases {
            let inCategory = items.filter { $0.category == category && !$0.checked }
            guard !inCategory.isEmpty else { continue }
            text += "\n\(category.label.uppercased())\n"
            for item in inCategory { text += "☐ \(item.name) – \(item.amount)\n" }
        }
        return text
    }
}
