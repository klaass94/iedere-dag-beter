import SwiftUI

/// Zondag: voorbereidingsdag. Evaluatie van de afgelopen week, nieuw weekmenu, boodschappen en doel.
struct WeekPrepView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        let _ = store.revision
        let lastWeek = store.previousDayStats(days: 7)
        let activeDays = lastWeek.filter(\.isActive).count
        let waterDays = lastWeek.filter(\.waterGoalReached).count
        let movement = lastWeek.reduce(0) { $0 + $1.movementMinutes }
        let planned = lastWeek.reduce(0) { $0 + $1.plannedActivities }
        let completed = lastWeek.reduce(0) { $0 + $1.completedActivities }
        let weekly = ProgressAnalyzer.weeklyAverages(store.weightEntries().map { ($0.date, $0.kg) })
        let nextKey = store.nextWeekKey
        let nextMenu = store.menu(weekKey: nextKey)
        let phase = PhaseService.phase(store.profile?.phase ?? 1)
        let focus = HabitService.habits(forPhase: phase.id).first ?? .maaltijden

        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                step(1, "Terugblik op je week") {
                    if lastWeek.isEmpty {
                        Text("Dit is je eerste week. Volgende week zie je hier je terugblik.").foregroundStyle(Theme.secondaryText)
                    } else {
                        row("Actieve dagen", "\(activeDays) van \(lastWeek.count)")
                        row("Planning gevolgd", planned == 0 ? "–" : "\(Int(Double(completed) / Double(planned) * 100))%")
                        row("Drinkdoel gehaald", "\(waterDays) dagen")
                        row("Bewogen", "\(movement) minuten")
                        if let last = weekly.last {
                            row("Gemiddeld gewicht deze week", DutchFormat.kg(last.average))
                        }
                        Text(evaluationText(activeDays: activeDays, total: lastWeek.count))
                            .font(.subheadline.italic()).padding(.top, 4)
                    }
                }

                step(2, "Je weekmenu voor volgende week") {
                    if let nextMenu {
                        let meals = store.meals(weekKey: nextKey)
                        Text("\(meals.filter { $0.slot != .tussendoor }.count) maaltijden en \(meals.filter { $0.slot == .tussendoor }.count) tussendoortjes staan klaar.")
                        NavigationLink { WeekMenuView(weekKey: nextKey) } label: {
                            Label("Bekijk weekmenu", systemImage: "calendar")
                        }
                        if nextMenu.approved {
                            Label("Goedgekeurd", systemImage: "checkmark.seal.fill").foregroundStyle(Theme.primary)
                        } else {
                            Button("Weekmenu goedkeuren") { store.approveMenu(weekKey: nextKey) }
                                .buttonStyle(PrimaryButtonStyle())
                        }
                    } else {
                        Button("Maak het weekmenu voor volgende week") {
                            if let start = DayKey.date(from: nextKey) { store.generateMenu(weekStart: start, approved: false) }
                        }
                        .buttonStyle(PrimaryButtonStyle())
                    }
                }

                step(3, "Boodschappenlijst") {
                    if nextMenu?.approved == true {
                        NavigationLink { ShoppingListView() } label: {
                            Label("Bekijk je Albert Heijn-boodschappenlijst", systemImage: "cart")
                        }
                        NavigationLink { PantryView() } label: {
                            Label("Eerst je voorraad bijwerken", systemImage: "cabinet")
                        }
                    } else {
                        Text("Na goedkeuring van het menu staat je lijst hier klaar.").foregroundStyle(Theme.secondaryText)
                    }
                }

                step(4, "Je doel voor de nieuwe week") {
                    Text("Fase \(phase.id): \(phase.name)").font(.headline)
                    Text("Extra aandacht voor: \(focus.title.lowercased()).")
                    Text(phase.description).font(.subheadline).foregroundStyle(Theme.secondaryText)
                }
            }
            .padding()
        }
        .screenBackground()
        .navigationTitle("Weekvoorbereiding")
    }

    private func evaluationText(activeDays: Int, total: Int) -> String {
        if activeDays >= max(5, total - 1) { return "Wat een consistente week. Je bouwt echt aan nieuwe gewoontes." }
        if activeDays >= 3 { return "Je was meerdere dagen bezig met je gezonde routines. Mooi, ga zo door." }
        return "Deze week liep anders dan gepland. Dat hoort erbij: volgende week is een nieuwe kans."
    }

    private func step<Content: View>(_ number: Int, _ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Text("\(number)")
                    .font(.headline)
                    .frame(width: 30, height: 30)
                    .foregroundStyle(.white)
                    .background(Theme.primary, in: Circle())
                Text(title).font(.headline)
            }
            content()
        }
        .card()
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).foregroundStyle(Theme.secondaryText)
            Spacer()
            Text(value).fontWeight(.semibold)
        }
        .font(.subheadline)
    }
}
