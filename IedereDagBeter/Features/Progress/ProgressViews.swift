import Charts
import SwiftUI

struct ProgressOverviewView: View {
    @Environment(AppStore.self) private var store
    @State private var showWeight = false

    var body: some View {
        let _ = store.revision
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    WeightCard { showWeight = true }
                    WaterWeekChart()
                    MovementWeekChart()
                    HabitWeekCard()
                    NavigationLink { SleepView() } label: {
                        Banner(icon: "bed.double", text: "Slaap en avondroutine", color: Theme.sage)
                    }
                    .buttonStyle(.plain)
                    MilestonesCard()
                }
                .padding()
            }
            .screenBackground()
            .navigationTitle("Voortgang")
            .sheet(isPresented: $showWeight) { WeightEntrySheet() }
        }
    }
}

struct WeightCard: View {
    @Environment(AppStore.self) private var store
    let onAdd: () -> Void
    @State private var confirmSuggestion: AdjustmentSuggestion?

    var body: some View {
        let entries = store.weightEntries()
        let weekly = ProgressAnalyzer.weeklyAverages(entries.map { ($0.date, $0.kg) })
        let trend = ProgressAnalyzer.trend(weekly)
        let profile = store.profile
        let start = profile?.startWeightKg ?? entries.first?.kg ?? 0
        let target = profile?.targetWeightKg ?? start
        let latestAverage = weekly.last?.average ?? start
        let progress = start > target ? (start - latestAverage) / (start - target) : 0

        VStack(alignment: .leading, spacing: 12) {
            HStack {
                SectionTitle(title: "Gewicht", systemImage: "scalemass")
                Button("Invoeren", action: onAdd).font(.subheadline.weight(.semibold))
            }
            if entries.isEmpty {
                Text("Nog geen metingen.").foregroundStyle(Theme.secondaryText)
            } else {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading) {
                        Text("Weekgemiddelde").font(.caption).foregroundStyle(Theme.secondaryText)
                        Text(DutchFormat.kg(latestAverage)).font(.title2.bold())
                    }
                    Spacer()
                    VStack(alignment: .trailing) {
                        Text("Streefgewicht").font(.caption).foregroundStyle(Theme.secondaryText)
                        Text(DutchFormat.kg(target)).font(.title3)
                    }
                }
                if start > target {
                    ProgressView(value: min(max(progress, 0), 1)) {
                        Text("Op weg naar je doel: \(Int(min(max(progress, 0), 1) * 100))%").font(.caption)
                    }
                    .tint(Theme.primary)
                }
                Chart {
                    ForEach(entries) { entry in
                        PointMark(x: .value("Datum", entry.date), y: .value("Gewicht", entry.kg))
                            .foregroundStyle(Theme.sage.opacity(0.5))
                            .symbolSize(25)
                    }
                    ForEach(weekly) { week in
                        LineMark(x: .value("Week", week.weekStart), y: .value("Weekgemiddelde", week.average))
                            .foregroundStyle(Theme.primary)
                            .interpolationMethod(.catmullRom)
                            .lineStyle(StrokeStyle(lineWidth: 3))
                    }
                    if target > 0 {
                        RuleMark(y: .value("Streefgewicht", target))
                            .foregroundStyle(Theme.accent)
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [4]))
                    }
                }
                .chartYScale(domain: .automatic(includesZero: false))
                .frame(height: 190)
                .accessibilityLabel("Gewichtsgrafiek met weekgemiddelden")
            }
            Text(ProgressAnalyzer.message(for: trend)).font(.subheadline).foregroundStyle(Theme.text)

            if let plan = store.currentPlan(), let profile,
               let suggestion = ProgressAnalyzer.adjustmentSuggestion(weekly: weekly, currentTarget: profile.calorieTarget,
                                                                     floor: max(plan.bmr, EnergyService.minimumIntake(for: profile.sex)),
                                                                     mode: plan.mode) {
                VStack(alignment: .leading, spacing: 8) {
                    Label("Voorstel", systemImage: "lightbulb").font(.subheadline.bold()).foregroundStyle(Theme.accent)
                    Text(suggestion.reason).font(.subheadline)
                    Button("Bekijk voorstel (\(suggestion.newCalorieTarget) kcal)") { confirmSuggestion = suggestion }
                        .buttonStyle(SecondaryButtonStyle())
                }
                .padding(12)
                .background(Theme.accent.opacity(0.08), in: RoundedRectangle(cornerRadius: 14))
            }

            NavigationLink { WeightHistoryView() } label: { Text("Alle metingen").font(.subheadline) }
        }
        .card()
        .confirmationDialog("Dagrichtlijn aanpassen?", isPresented: Binding(get: { confirmSuggestion != nil }, set: { if !$0 { confirmSuggestion = nil } }), titleVisibility: .visible) {
            Button("Ja, pas aan") {
                if let suggestion = confirmSuggestion, let profile = store.profile {
                    profile.calorieTarget = suggestion.newCalorieTarget
                    store.save()
                    store.rescalePortions(weekKey: store.currentWeekKey)
                    if store.menu(weekKey: store.nextWeekKey) != nil { store.rescalePortions(weekKey: store.nextWeekKey) }
                }
                confirmSuggestion = nil
            }
            Button("Nee, laat zo", role: .cancel) { confirmSuggestion = nil }
        } message: {
            Text("Alleen de portiegroottes in je weekmenu worden aangepast; de recepten blijven hetzelfde.")
        }
    }
}

struct WeightEntrySheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var kg: Double = 0
    @State private var date = Date()
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    NumberField(title: "Gewicht", value: $kg, unit: "kg")
                    DatePicker("Datum", selection: $date, in: ...Date())
                } footer: {
                    Text("Tip: weeg op een vaste dag, na het opstaan en toiletbezoek, vóór het ontbijt en in dezelfde kleding.")
                }
                if let error { Text(error).foregroundStyle(Theme.accent) }
            }
            .navigationTitle("Gewicht invoeren")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuleer") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Opslaan") {
                        do {
                            try store.addWeight(kg: kg, date: date)
                            dismiss()
                        } catch {
                            self.error = error.localizedDescription
                        }
                    }
                }
            }
            .onAppear {
                if kg == 0 { kg = store.currentWeight() ?? store.profile?.startWeightKg ?? 80 }
            }
        }
        .presentationDetents([.medium])
    }
}

struct WeightHistoryView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        let _ = store.revision
        let entries = store.weightEntries().reversed()
        let weekly = ProgressAnalyzer.weeklyAverages(store.weightEntries().map { ($0.date, $0.kg) }).reversed()
        List {
            Section("Weekgemiddelden") {
                ForEach(Array(weekly)) { week in
                    LabeledContent("Week van \(DutchFormat.shortDay(week.weekStart))", value: "\(DutchFormat.kg(week.average)) (\(week.count)×)")
                }
            }
            Section("Metingen") {
                ForEach(Array(entries)) { entry in
                    LabeledContent(DutchFormat.date(entry.date), value: DutchFormat.kg(entry.kg))
                        .swipeActions {
                            Button(role: .destructive) { store.deleteWeight(entry) } label: { Label("Verwijder", systemImage: "trash") }
                        }
                }
            }
        }
        .navigationTitle("Gewichtsgeschiedenis")
    }
}

struct MovementWeekChart: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        let data = (0..<7).reversed().map { offset -> DailyValue in
            let date = Calendar.app.addingDays(-offset, to: store.now)
            return DailyValue(date: date, value: Double(store.movementTotal(dayKey: DayKey.key(for: date))))
        }
        let total = Int(data.reduce(0) { $0 + $1.value })
        NavigationLink { MovementView() } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    SectionTitle(title: "Beweging", systemImage: "figure.walk")
                    Image(systemName: "chevron.right").foregroundStyle(Theme.secondaryText)
                }
                Chart(data) { item in
                    BarMark(x: .value("Dag", item.date, unit: .day), y: .value("Minuten", item.value))
                        .foregroundStyle(Theme.sage)
                        .cornerRadius(6)
                }
                .chartXAxis {
                    AxisMarks(values: .stride(by: .day)) { _ in AxisValueLabel(format: .dateTime.weekday(.abbreviated)) }
                }
                .frame(height: 140)
                Text("\(total) minuten deze 7 dagen · richtlijn 150 minuten per week")
                    .font(.footnote).foregroundStyle(Theme.secondaryText)
            }
            .card()
        }
        .buttonStyle(.plain)
    }
}

struct HabitWeekCard: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        let days = (0..<7).reversed().map { Calendar.app.addingDays(-$0, to: store.now) }
        let stats = days.map { store.dayStats(dayKey: DayKey.key(for: $0)) }
        let habits = HabitService.habits(forPhase: store.profile?.phase ?? 1)
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: "Gezonde gewoontes deze week", systemImage: "checkmark.seal")
            Grid(alignment: .leading, horizontalSpacing: 6, verticalSpacing: 8) {
                GridRow {
                    Text("")
                    ForEach(days, id: \.self) { day in
                        Text(String(DutchFormat.weekdayName(Calendar.app.component(.weekday, from: day)).prefix(2)))
                            .font(.caption2).foregroundStyle(Theme.secondaryText).frame(maxWidth: .infinity)
                    }
                }
                ForEach(habits) { habit in
                    GridRow {
                        Image(systemName: habit.systemImage).foregroundStyle(Theme.primary).accessibilityLabel(habit.title)
                        ForEach(Array(stats.enumerated()), id: \.offset) { _, day in
                            Circle()
                                .fill(habit.isDone(day) ? Theme.primary : Theme.subtle)
                                .frame(width: 16, height: 16)
                                .frame(maxWidth: .infinity)
                        }
                    }
                }
            }
            ForEach(habits) { habit in
                let count = stats.filter { habit.isDone($0) }.count
                Text("\(habit.title): \(count) van 7 dagen").font(.caption).foregroundStyle(Theme.secondaryText)
            }
            Text("Gewicht is niet de enige maatstaf. Elke gezonde gewoonte telt.").font(.footnote.italic())
        }
        .card()
    }
}

struct MilestonesCard: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        let achieved = Dictionary(store.milestones().map { ($0.key, $0.achievedAt) }, uniquingKeysWith: { a, _ in a })
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: "Mijlpalen", systemImage: "rosette")
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 96))], spacing: 12) {
                ForEach(MilestoneKind.allCases) { kind in
                    let date = achieved[kind.rawValue]
                    VStack(spacing: 6) {
                        Image(systemName: kind.systemImage)
                            .font(.title)
                            .foregroundStyle(date != nil ? Theme.accent : Theme.secondaryText.opacity(0.35))
                        Text(kind.title).font(.caption2).multilineTextAlignment(.center)
                            .foregroundStyle(date != nil ? Theme.text : Theme.secondaryText)
                        if let date { Text(DutchFormat.shortDay(date)).font(.caption2).foregroundStyle(Theme.secondaryText) }
                    }
                    .frame(maxWidth: .infinity, minHeight: 90)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(date != nil ? "\(kind.title), behaald" : "\(kind.title), nog niet behaald")
                }
            }
        }
        .card()
    }
}

struct MovementView: View {
    @Environment(AppStore.self) private var store
    @State private var minutes = 20
    @State private var type: MovementType = .wandelen
    @State private var steps: Int?
    @State private var healthError: String?

    var body: some View {
        let _ = store.revision
        let dayKey = store.todayKey
        let total = store.movementTotal(dayKey: dayKey)
        let target = store.movementTarget(on: store.now)
        let entries = store.movementEntries(dayKey: dayKey)

        List {
            Section {
                HStack(spacing: 16) {
                    ZStack {
                        ProgressRing(progress: Double(total) / Double(max(target, 1)), color: Theme.sage)
                        Text("\(total)").font(.title2.bold())
                    }
                    .frame(width: 72, height: 72)
                    VStack(alignment: .leading) {
                        Text("\(total) van \(target) minuten vandaag").font(.headline)
                        Text("Je doel bouwt geleidelijk op naar \(store.profile?.movementGoalMinutes ?? 30) minuten per dag.")
                            .font(.footnote).foregroundStyle(Theme.secondaryText)
                    }
                }
                if let steps { LabeledContent("Stappen vandaag (Apple Gezondheid)", value: "\(steps)") }
                if let healthError { Text(healthError).font(.footnote).foregroundStyle(Theme.accent) }
            }
            Section("Beweging toevoegen") {
                Picker("Soort", selection: $type) {
                    ForEach(MovementType.allCases) { Label($0.label, systemImage: $0.systemImage).tag($0) }
                }
                Stepper("\(minutes) minuten", value: $minutes, in: 5...240, step: 5)
                Button("Toevoegen") { store.addMovement(minutes: minutes, type: type) }
            }
            Section("Vandaag") {
                if entries.isEmpty { Text("Nog geen beweging geregistreerd.").foregroundStyle(Theme.secondaryText) }
                ForEach(entries) { entry in
                    Label("\(entry.type.label) · \(entry.minutes) min · \(DutchFormat.time(entry.date))", systemImage: entry.type.systemImage)
                        .swipeActions {
                            Button(role: .destructive) { store.deleteMovement(entry) } label: { Label("Verwijder", systemImage: "trash") }
                        }
                }
            }
        }
        .navigationTitle("Beweging")
        .task {
            guard store.profile?.healthKitEnabled == true else { return }
            do { steps = try await HealthService.shared.stepsToday() } catch { healthError = error.localizedDescription }
        }
    }
}

struct SleepView: View {
    @Environment(AppStore.self) private var store
    @State private var bedTime = Calendar.app.date(on: Calendar.app.addingDays(-1, to: Date()), minutes: 23 * 60)
    @State private var wakeTime = Calendar.app.date(on: Date(), minutes: 7 * 60)
    @State private var message: String?

    var body: some View {
        let _ = store.revision
        let entries = store.sleepEntries().suffix(14)
        let lastWeek = entries.filter { $0.wakeTime >= Calendar.app.addingDays(-7, to: store.now) }
        let average = lastWeek.isEmpty ? 0 : lastWeek.reduce(0) { $0 + $1.durationMinutes } / lastWeek.count
        let profile = store.profile

        List {
            Section {
                DatePicker("Naar bed", selection: $bedTime)
                DatePicker("Opgestaan", selection: $wakeTime)
                Button("Slaap registreren") {
                    do {
                        try store.saveSleep(bedTime: bedTime, wakeTime: wakeTime)
                        message = "Opgeslagen: \(DutchFormat.duration(minutes: Int(wakeTime.timeIntervalSince(bedTime) / 60)))."
                    } catch {
                        message = error.localizedDescription
                    }
                }
                if let message { Text(message).font(.footnote).foregroundStyle(Theme.primary) }
            } header: {
                Text("Hoe heb je geslapen?")
            }

            if !lastWeek.isEmpty {
                Section("Afgelopen week") {
                    Chart(Array(lastWeek), id: \.dayKey) { entry in
                        BarMark(x: .value("Dag", entry.wakeTime, unit: .day), y: .value("Uren", Double(entry.durationMinutes) / 60))
                            .foregroundStyle(Theme.primary.opacity(0.8))
                            .cornerRadius(6)
                    }
                    .chartXAxis {
                        AxisMarks(values: .stride(by: .day)) { _ in AxisValueLabel(format: .dateTime.weekday(.abbreviated)) }
                    }
                    .frame(height: 150)
                    LabeledContent("Gemiddeld", value: DutchFormat.duration(minutes: average))
                }
            }

            if let profile {
                Section {
                    LabeledContent("Rustiger aan doen", value: DutchFormat.time(minutes: profile.bedMinutes - 60))
                    LabeledContent("Avondreflectie", value: DutchFormat.time(minutes: profile.bedMinutes - 90))
                    LabeledContent("Naar bed", value: DutchFormat.time(minutes: profile.bedMinutes))
                    LabeledContent("Opstaan", value: DutchFormat.time(minutes: profile.wakeMinutes))
                } header: {
                    Text("Je avondroutine (werkdagen)")
                } footer: {
                    Text("Na \(DutchFormat.time(minutes: profile.bedMinutes - 30)) stuurt de app geen meldingen meer, tot je wektijd. Pas tijden aan bij Meer › Dagritme.")
                }
            }
        }
        .navigationTitle("Slaap")
        .onAppear {
            if let profile {
                let today = Date()
                wakeTime = Calendar.app.date(on: today, minutes: profile.wakeMinutes(on: today))
                let yesterday = Calendar.app.addingDays(-1, to: today)
                bedTime = Calendar.app.date(on: yesterday, minutes: profile.bedMinutes(on: yesterday))
            }
        }
    }
}
