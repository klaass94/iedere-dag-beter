import SwiftUI

struct RecipeDetailView<Actions: View>: View {
    let recipe: Recipe
    let portion: Double
    let persons: Int
    @ViewBuilder var actions: () -> Actions
    @State private var showNutrition = false

    var body: some View {
        let factor = portion * Double(max(persons, 1))
        let nutrition = recipe.nutrition * portion
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(recipe.slot.label.uppercased()).font(.caption.weight(.bold)).foregroundStyle(Theme.primary)
                    Text(recipe.name).font(.title.bold())
                    HStack(spacing: 8) {
                        Pill(text: "\(recipe.prepMinutes) min", color: Theme.primary)
                        Pill(text: persons == 1 ? PortionFormat.text(portion) : "\(persons) personen × \(PortionFormat.text(portion))")
                        ForEach(recipe.dietLabels, id: \.self) { Pill(text: $0, color: Theme.sage) }
                    }
                }

                actions()

                VStack(alignment: .leading, spacing: 10) {
                    SectionTitle(title: "Ingrediënten", systemImage: "basket")
                    ForEach(recipe.ingredients, id: \.ingredientID) { item in
                        if let ingredient = item.ingredient {
                            HStack(alignment: .firstTextBaseline) {
                                Text(ingredient.name)
                                Spacer()
                                Text(IngredientAmount.text(ingredient: ingredient, grams: item.grams * factor))
                                    .foregroundStyle(Theme.secondaryText)
                                    .multilineTextAlignment(.trailing)
                            }
                            .font(.subheadline)
                        }
                    }
                }
                .card()

                VStack(alignment: .leading, spacing: 12) {
                    SectionTitle(title: "Bereiding", systemImage: "frying.pan")
                    ForEach(Array(recipe.steps.enumerated()), id: \.offset) { index, step in
                        HStack(alignment: .top, spacing: 12) {
                            Text("\(index + 1)")
                                .font(.subheadline.bold())
                                .frame(width: 26, height: 26)
                                .foregroundStyle(.white)
                                .background(Theme.primary, in: Circle())
                            Text(step).font(.subheadline)
                        }
                    }
                    Text("Breng op smaak met peper en kruiden naar wens; voeg liefst geen extra zout toe.")
                        .font(.footnote).foregroundStyle(Theme.secondaryText)
                }
                .card()

                if !recipe.allergens.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionTitle(title: "Bevat allergenen", systemImage: "exclamationmark.shield")
                        Text(recipe.allergens.map(\.label).sorted().joined(separator: ", ")).font(.subheadline)
                        Text("Op basis van de gebruikte productsoorten. Controleer bij een allergie altijd het etiket.")
                            .font(.footnote).foregroundStyle(Theme.secondaryText)
                    }
                    .card()
                }

                DisclosureGroup("Voedingswaarde per portie (schatting)", isExpanded: $showNutrition) {
                    VStack(alignment: .leading, spacing: 6) {
                        nutrientRow("Energie", "\(Int(nutrition.kcal.rounded())) kcal")
                        nutrientRow("Eiwit", "\(DutchFormat.decimal(nutrition.protein)) g")
                        nutrientRow("Koolhydraten", "\(DutchFormat.decimal(nutrition.carbs)) g")
                        nutrientRow("Vetten", "\(DutchFormat.decimal(nutrition.fat)) g")
                        nutrientRow("Vezels", "\(DutchFormat.decimal(nutrition.fiber)) g")
                        nutrientRow("Groente", "\(Int(recipe.vegetableGrams * portion)) g")
                        Text(IngredientDatabase.sourceNote).font(.caption).foregroundStyle(Theme.secondaryText).padding(.top, 4)
                        Text("Berekening: per ingrediënt (hoeveelheid ÷ 100) × waarde per 100 g, opgeteld en vermenigvuldigd met de portiegrootte.")
                            .font(.caption).foregroundStyle(Theme.secondaryText)
                    }
                    .padding(.top, 8)
                }
                .card()
            }
            .padding()
        }
        .screenBackground()
        .navigationBarTitleDisplayMode(.inline)
    }

    private func nutrientRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value).monospacedDigit()
        }
        .font(.subheadline)
    }
}

extension RecipeDetailView where Actions == EmptyView {
    init(recipe: Recipe, portion: Double = 1, persons: Int = 1) {
        self.init(recipe: recipe, portion: portion, persons: persons, actions: { EmptyView() })
    }
}

enum IngredientAmount {
    static func text(ingredient: Ingredient, grams: Double) -> String {
        let rounded = grams < 20 ? (grams * 2).rounded() / 2 : (grams / 5).rounded() * 5
        let amount = rounded == rounded.rounded() ? "\(Int(rounded))" : DutchFormat.decimal(rounded)
        let base = "\(amount) \(ingredient.unit)"
        if let piece = ingredient.pieceGrams, let name = ingredient.pieceName, piece >= 10 {
            let count = grams / piece
            let half = (count * 2).rounded() / 2
            if half >= 0.5 {
                let countText = half == half.rounded() ? "\(Int(half))" : DutchFormat.decimal(half)
                return "\(countText) \(name) (\(base))"
            }
        }
        if ingredient.id == "olijfolie" { return "\(base) (± \(DutchFormat.decimal(grams / 10)) el)" }
        if ingredient.id == "knoflook" { return "\(max(1, Int((grams / 4).rounded()))) teentje(s)" }
        return base
    }
}

struct RecipeLibraryView: View {
    @Environment(AppStore.self) private var store
    @State private var search = ""
    @State private var slot: MealSlot?
    @State private var onlySuitable = true

    var body: some View {
        let prefs = store.preferences()
        let recipes = RecipeDatabase.all.filter { recipe in
            (slot == nil || recipe.slot == slot)
                && (search.isEmpty || recipe.name.localizedCaseInsensitiveContains(search))
                && (!onlySuitable || RecipeService.isAllowed(recipe, preferences: prefs))
        }
        List {
            Section {
                Picker("Moment", selection: $slot) {
                    Text("Alles").tag(MealSlot?.none)
                    ForEach(MealSlot.allCases) { Text($0.label).tag(MealSlot?.some($0)) }
                }
                Toggle("Alleen passend bij mijn voorkeuren", isOn: $onlySuitable)
            }
            Section("\(recipes.count) recepten") {
                ForEach(recipes) { recipe in
                    NavigationLink {
                        RecipeDetailView(recipe: recipe, portion: 1, persons: store.profile?.persons ?? 1)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(recipe.name)
                            Text("\(recipe.slot.label) · \(recipe.prepMinutes) min\(recipe.dietLabels.isEmpty ? "" : " · " + recipe.dietLabels.joined(separator: ", "))")
                                .font(.caption).foregroundStyle(Theme.secondaryText)
                        }
                    }
                }
            }
        }
        .searchable(text: $search, prompt: "Zoek een recept")
        .navigationTitle("Recepten")
    }
}
