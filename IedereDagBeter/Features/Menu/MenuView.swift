import SwiftUI

struct MenuView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        let _ = store.revision
        let todayMeals = store.meals(dayKey: store.todayKey)
        let currentMenu = store.menu(weekKey: store.currentWeekKey)
        let nextMenu = store.menu(weekKey: store.nextWeekKey)

        NavigationStack {
            List {
                Section("Vandaag eten") {
                    if todayMeals.isEmpty {
                        Text("Er staat vandaag geen maaltijd gepland.").foregroundStyle(Theme.secondaryText)
                    }
                    ForEach(todayMeals) { meal in
                        NavigationLink { MealDetailView(meal: meal) } label: { MealRow(meal: meal) }
                    }
                }

                Section("Weekmenu") {
                    NavigationLink { WeekMenuView(weekKey: store.currentWeekKey) } label: {
                        LabeledContent {
                            if currentMenu?.approved == false { Pill(text: "Goedkeuren", color: Theme.accent) }
                        } label: {
                            Label("Deze week", systemImage: "calendar")
                        }
                    }
                    if nextMenu != nil {
                        NavigationLink { WeekMenuView(weekKey: store.nextWeekKey) } label: {
                            LabeledContent {
                                if nextMenu?.approved == false { Pill(text: "Concept", color: Theme.accent) }
                            } label: {
                                Label("Volgende week", systemImage: "calendar.badge.plus")
                            }
                        }
                    }
                    NavigationLink { WeekPrepView() } label: { Label("Weekvoorbereiding", systemImage: "calendar.badge.checkmark") }
                }

                Section("Boodschappen") {
                    NavigationLink { ShoppingListView() } label: { Label("Boodschappenlijst", systemImage: "cart") }
                    NavigationLink { PantryView() } label: { Label("Wat heb ik nog in huis?", systemImage: "cabinet") }
                }

                Section("Recepten") {
                    NavigationLink { RecipeLibraryView() } label: { Label("Alle recepten (\(RecipeDatabase.all.count))", systemImage: "book") }
                }
            }
            .scrollContentBackground(.hidden)
            .screenBackground()
            .navigationTitle("Mijn Menu")
        }
    }
}

struct MealRow: View {
    let meal: PlannedMeal

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: meal.slot.systemImage).foregroundStyle(Theme.primary).frame(width: 26)
            VStack(alignment: .leading, spacing: 2) {
                Text(meal.slot.label).font(.caption).foregroundStyle(Theme.secondaryText)
                Text(meal.recipe?.name ?? "Onbekend recept").font(.body)
                if meal.portion != 1 {
                    Text(PortionFormat.text(meal.portion)).font(.caption2).foregroundStyle(Theme.secondaryText)
                }
            }
            Spacer()
            if meal.completed {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.primary).accessibilityLabel("Afgerond")
            }
        }
    }
}

struct DayMeals: Identifiable {
    let key: String
    let value: [PlannedMeal]
    var id: String { key }
}

enum PortionFormat {
    static func text(_ portion: Double) -> String {
        let quarters = Int((portion * 4).rounded())
        let whole = quarters / 4
        let fraction = ["", "¼", "½", "¾"][quarters % 4]
        let number = whole == 0 ? fraction : "\(whole)\(fraction)"
        return "\(number) portie"
    }
}

struct WeekMenuView: View {
    @Environment(AppStore.self) private var store
    let weekKey: String
    @State private var confirmRegenerate = false

    var body: some View {
        let _ = store.revision
        let menu = store.menu(weekKey: weekKey)
        let meals = store.meals(weekKey: weekKey)
        let days = Dictionary(grouping: meals, by: \.dayKey)
            .map { DayMeals(key: $0.key, value: $0.value) }
            .sorted { $0.key < $1.key }

        List {
            if let menu {
                if !menu.approved {
                    Section {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Dit weekmenu is een voorstel. Na goedkeuring blijft het stabiel en maakt de app je boodschappenlijst.")
                                .font(.subheadline)
                            Button("Weekmenu goedkeuren") { store.approveMenu(weekKey: weekKey) }
                                .buttonStyle(PrimaryButtonStyle())
                        }
                        .padding(.vertical, 4)
                    }
                }
                if !menu.warnings.isEmpty {
                    Section {
                        ForEach(menu.warnings, id: \.self) { Label($0, systemImage: "exclamationmark.triangle").font(.footnote) }
                    }
                }
            } else {
                Section { Text("Er is nog geen weekmenu voor deze week.").foregroundStyle(Theme.secondaryText) }
            }

            ForEach(days, id: \.key) { day in
                Section {
                    ForEach(day.value) { meal in
                        NavigationLink { MealDetailView(meal: meal) } label: { MealRow(meal: meal) }
                    }
                    let nutrition = day.value.compactMap { m in m.recipe.map { $0.nutrition * m.portion } }.reduce(Nutrients.zero, +)
                    Text("Geschat: \(Int(nutrition.kcal)) kcal · \(Int(nutrition.protein)) g eiwit · \(Int(nutrition.fiber)) g vezels")
                        .font(.caption).foregroundStyle(Theme.secondaryText)
                } header: {
                    Text(DayKey.date(from: day.key).map { DutchFormat.dayTitle($0).capitalized } ?? day.key)
                }
            }

            Section {
                Button("Weekmenu vernieuwen") { confirmRegenerate = true }
            } footer: {
                Text("Vernieuwen maakt een nieuw voorstel voor de komende dagen. Afgeronde maaltijden en dagen in het verleden blijven staan.")
            }
        }
        .navigationTitle(weekKey == store.currentWeekKey ? "Deze week" : "Volgende week")
        .confirmationDialog("Weekmenu vernieuwen?", isPresented: $confirmRegenerate, titleVisibility: .visible) {
            Button("Vernieuwen") {
                if let start = DayKey.date(from: weekKey) { store.generateMenu(weekStart: start, approved: false) }
            }
            Button("Annuleer", role: .cancel) {}
        } message: {
            Text("Je huidige weekmenu wordt vervangen door een nieuw voorstel dat je opnieuw goedkeurt. Je boodschappenlijst wordt daarna bijgewerkt.")
        }
    }
}

struct MealDetailView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let meal: PlannedMeal
    @State private var info: String?
    @State private var confirmDislike = false

    var body: some View {
        let _ = store.revision
        if let recipe = meal.recipe {
            RecipeDetailView(recipe: recipe, portion: meal.portion, persons: store.profile?.persons ?? 1) {
                VStack(spacing: 10) {
                    if let info {
                        Text(info).font(.footnote).foregroundStyle(Theme.primary).frame(maxWidth: .infinity, alignment: .leading)
                    }
                    Button(meal.completed ? "Markeer als niet gegeten" : "Maaltijd afgerond") {
                        store.setMealCompleted(meal, !meal.completed)
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    if !meal.completed {
                        HStack(spacing: 10) {
                            Button("Andere maaltijd") { replace(dislike: false) }
                                .buttonStyle(SecondaryButtonStyle())
                            Button("Dit lust ik niet") { confirmDislike = true }
                                .buttonStyle(SecondaryButtonStyle())
                        }
                    }
                }
            }
            .confirmationDialog("Dit recept niet meer voorstellen?", isPresented: $confirmDislike, titleVisibility: .visible) {
                Button("Ja, vervang en onthoud") { replace(dislike: true) }
                Button("Annuleer", role: .cancel) {}
            } message: {
                Text("De app vervangt dit recept in je komende maaltijden en stelt het niet meer voor. Je boodschappenlijst en herinneringen worden bijgewerkt.")
            }
        } else {
            EmptyStateView(systemImage: "questionmark.circle", title: "Recept niet gevonden",
                           message: "Dit recept bestaat niet meer. Kies 'Andere maaltijd' via het weekmenu of vernieuw je weekmenu.")
        }
    }

    private func replace(dislike: Bool) {
        do {
            let name = try store.replaceMeal(meal, dislike: dislike)
            withAnimation { info = "Vervangen door: \(name)." }
        } catch {
            store.errorMessage = error.localizedDescription
        }
    }
}
